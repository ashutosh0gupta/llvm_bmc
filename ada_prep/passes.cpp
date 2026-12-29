#include "passes.h"

#include "llvm/Analysis/CGSCCPassManager.h"
#include "llvm/Analysis/ConstantFolding.h"
#include "llvm/Analysis/ValueTracking.h"
#include "llvm/ADT/MapVector.h"
#include "llvm/Analysis/AssumptionCache.h"
#include "llvm/Analysis/CFG.h"
#include "llvm/Analysis/LoopAnalysisManager.h"
#include "llvm/Analysis/LoopInfo.h"
#include "llvm/Analysis/OptimizationRemarkEmitter.h"
#include "llvm/Analysis/ScalarEvolution.h"
#include "llvm/Analysis/TargetLibraryInfo.h"
#include "llvm/Analysis/TargetTransformInfo.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/DIBuilder.h"
#include "llvm/IR/Dominators.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/IntrinsicInst.h"
#include "llvm/IR/PassManager.h"
#include "llvm/IR/ReplaceConstant.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Transforms/IPO/AlwaysInliner.h"
#include "llvm/Transforms/Scalar/DCE.h"
#include "llvm/Transforms/Scalar/InstSimplifyPass.h"
#include "llvm/Transforms/Scalar/SROA.h"
#include "llvm/Transforms/Scalar/SimplifyCFG.h"
#include "llvm/Transforms/Utils/LCSSA.h"
#include "llvm/Transforms/Utils/LoopSimplify.h"
#include "llvm/Transforms/Utils/Mem2Reg.h"
#include "llvm/Transforms/Utils/UnrollLoop.h"

#include <functional>
#include <iostream>
#include <map>
#include <optional>
#include <regex>
#include <set>

namespace {

void run_function_passes(llvm::Module &m,
                         std::function<void(llvm::FunctionPassManager &)> add) {
  llvm::PassBuilder pb;
  llvm::LoopAnalysisManager lam;
  llvm::FunctionAnalysisManager fam;
  llvm::CGSCCAnalysisManager cgam;
  llvm::ModuleAnalysisManager mam;
  pb.registerModuleAnalyses(mam);
  pb.registerCGSCCAnalyses(cgam);
  pb.registerFunctionAnalyses(fam);
  pb.registerLoopAnalyses(lam);
  pb.crossRegisterProxies(lam, fam, cgam, mam);
  llvm::FunctionPassManager fpm;
  add(fpm);
  llvm::ModulePassManager mpm;
  mpm.addPass(llvm::createModuleToFunctionPassAdaptor(std::move(fpm)));
  mpm.run(m, mam);
}

// A function the entry cannot reach never runs, so what it does to globals
// does not matter; drop its body. A function only unreached ones call,
// itself among them, is unreached too.
static void drop_unreached_bodies(llvm::Module &m, const std::string &entry_name) {
  std::set<llvm::Value *> reached;
  std::vector<llvm::Value *> work{m.getFunction(entry_name)};
  while (!work.empty()) {
    llvm::Value *v = work.back();
    work.pop_back();
    if (v == nullptr || !reached.insert(v).second)
      continue;
    if (auto *f = llvm::dyn_cast<llvm::Function>(v)) {
      for (auto &bb : *f)
        for (auto &i : bb)
          for (auto &op : i.operands())
            if (llvm::isa<llvm::Constant>(op))
              work.push_back(op);
    } else if (auto *g = llvm::dyn_cast<llvm::GlobalVariable>(v)) {
      if (g->hasInitializer())
        work.push_back(g->getInitializer());
    } else if (auto *c = llvm::dyn_cast<llvm::Constant>(v)) {
      for (auto &op : c->operands())
        work.push_back(op);
    }
  }
  for (auto &f : m)
    if (!f.isDeclaration() && !reached.count(&f))
      f.deleteBody();
}

// the same forced inlining llvmbmc does, done here so the later passes see
// the whole program in the entry; what the entry no longer reaches goes
void inline_all(llvm::Module &m, const std::string &entry_name) {
  for (auto &f : m) {
    if (f.isDeclaration())
      continue;
    f.removeFnAttr(llvm::Attribute::NoInline);
    f.removeFnAttr(llvm::Attribute::OptimizeNone);
    f.addFnAttr(llvm::Attribute::AlwaysInline);
    bool eh = false;
    for (auto &bb : f)
      eh |= bb.isEHPad();
    if (!eh)
      f.setPersonalityFn(nullptr);
  }
  llvm::PassBuilder pb;
  llvm::LoopAnalysisManager lam;
  llvm::FunctionAnalysisManager fam;
  llvm::CGSCCAnalysisManager cgam;
  llvm::ModuleAnalysisManager mam;
  pb.registerModuleAnalyses(mam);
  pb.registerCGSCCAnalyses(cgam);
  pb.registerFunctionAnalyses(fam);
  pb.registerLoopAnalyses(lam);
  pb.crossRegisterProxies(lam, fam, cgam, mam);
  llvm::ModulePassManager mpm;
  mpm.addPass(llvm::AlwaysInlinerPass());
  mpm.run(m, mam);

  // the inliner keeps what noalias said as scope declarations; they are
  // only hints and llvmbmc does not take them
  std::vector<llvm::Instruction *> dead;
  for (auto &f : m)
    for (auto &bb : f)
      for (auto &i : bb) {
        i.setMetadata(llvm::LLVMContext::MD_alias_scope, nullptr);
        i.setMetadata(llvm::LLVMContext::MD_noalias, nullptr);
        if (auto *ii = llvm::dyn_cast<llvm::IntrinsicInst>(&i))
          if (ii->getIntrinsicID() ==
              llvm::Intrinsic::experimental_noalias_scope_decl)
            dead.push_back(&i);
      }
  for (auto *i : dead)
    i->eraseFromParent();
  drop_unreached_bodies(m, entry_name);
}

// With --bounds-check, write the index checks llvmbmc -n makes (each index
// into an array dimension inside 0 .. length - 1; the step over whole
// objects is not checked) as branches to a failure, before anything can
// simplify the program. LLVM takes an access outside its object as
// undefined and may fold it away (InstSimplify makes a read past a constant
// table poison), and the check with it; an explicit branch stays.
void bounds_checks(llvm::Module &m, const std::string &entry_name) {
  if (!settings().bounds_check)
    return;
  llvm::Function *entry = m.getFunction(entry_name);
  std::vector<llvm::Instruction *> acc;
  for (auto &bb : *entry)
    for (auto &i : bb)
      if (llvm::isa<llvm::LoadInst>(i) || llvm::isa<llvm::StoreInst>(i))
        acc.push_back(&i);
  unsigned added = 0;
  for (auto *i : acc) {
    auto *gep = llvm::dyn_cast<llvm::GEPOperator>(llvm::getLoadStorePointerOperand(i));
    if (gep == nullptr || gep->getNumIndices() < 2 ||
        !llvm::isa<llvm::AllocaInst, llvm::GlobalVariable>(
            gep->getPointerOperand()->stripPointerCasts()))
      continue;
    llvm::IRBuilder<> b(i);
    llvm::Value *ok = nullptr;
    llvm::Type *t = gep->getSourceElementType();
    for (auto it = gep->idx_begin() + 1; it != gep->idx_end(); ++it) {
      auto *at = llvm::dyn_cast<llvm::ArrayType>(t);
      if (at == nullptr) {
        auto *st = llvm::dyn_cast<llvm::StructType>(t);
        auto *k = llvm::dyn_cast<llvm::ConstantInt>(*it);
        if (st == nullptr || k == nullptr)
          break;
        t = st->getElementType(k->getZExtValue());
        continue;
      }
      uint64_t n = at->getNumElements();
      t = at->getElementType();
      if (auto *k = llvm::dyn_cast<llvm::ConstantInt>(*it))
        if (k->getValue().isNonNegative() && k->getValue().ult(n))
          continue;
      llvm::Value *x = b.CreateSExtOrTrunc(*it, b.getInt64Ty());
      llvm::Value *in = b.CreateAnd(b.CreateICmpSGE(x, b.getInt64(0)),
                                    b.CreateICmpSLT(x, b.getInt64(n)));
      ok = ok ? b.CreateAnd(ok, in) : in;
    }
    if (ok == nullptr)
      continue;
    llvm::BasicBlock *here = i->getParent();
    llvm::BasicBlock *rest = here->splitBasicBlock(i, here->getName() + ".in");
    llvm::BasicBlock *out = llvm::BasicBlock::Create(
        m.getContext(), here->getName() + ".outside", entry, rest);
    here->getTerminator()->eraseFromParent();
    llvm::IRBuilder<>(here).CreateCondBr(ok, rest, out);
    llvm::IRBuilder<> ob(out);
    auto *ptr = ob.getPtrTy();
    auto fail = m.getOrInsertFunction("__assert_fail", ob.getVoidTy(), ptr, ptr,
                                      ob.getInt32Ty(), ptr);
    auto *null = llvm::ConstantPointerNull::get(ptr);
    ob.CreateCall(fail, {null, null, ob.getInt32(0), null});
    ob.CreateUnreachable();
    added++;
  }
  std::cerr << "ada_prep: bounds-checks: " << added << " of " << acc.size()
            << " accesses given a check\n";
}

void sroa(llvm::Module &m, const std::string &) {
  run_function_passes(m, [](llvm::FunctionPassManager &fpm) {
    fpm.addPass(llvm::SROAPass(llvm::SROAOptions::ModifyCFG));
    fpm.addPass(llvm::PromotePass());
  });
}

// Why a global cannot be moved into a local, or "" if it can. Every access
// has to be at a constant offset that lies inside the variable: then SROA
// turns all of it into values, and the bounds checks llvmbmc would have
// made for these accesses could never fail, so losing them loses nothing.
std::string address_escapes(llvm::Value *p, llvm::Function *entry,
                            const llvm::DataLayout &dl, int64_t off,
                            uint64_t size) {
  auto inside = [&](uint64_t n) {
    return off >= 0 && (uint64_t)off + n <= size;
  };
  for (auto *u : p->users()) {
    if (auto *gep = llvm::dyn_cast<llvm::GEPOperator>(u)) {
      llvm::APInt d(dl.getIndexTypeSizeInBits(gep->getType()), 0);
      if (!gep->accumulateConstantOffset(dl, d))
        return "indexed by a value only known at run time";
      if (auto *i = llvm::dyn_cast<llvm::Instruction>(u))
        if (i->getFunction() != entry)
          return "used in " + i->getFunction()->getName().str();
      auto why = address_escapes(gep, entry, dl, off + d.getSExtValue(), size);
      if (!why.empty())
        return why;
      continue;
    }
    if (auto *ce = llvm::dyn_cast<llvm::ConstantExpr>(u)) {
      if (!ce->isCast())
        return "used by a constant expression";
      auto why = address_escapes(ce, entry, dl, off, size);
      if (!why.empty())
        return why;
      continue;
    }
    auto *i = llvm::dyn_cast<llvm::Instruction>(u);
    if (i == nullptr)
      return "used by a constant that is not an instruction";
    if (i->getFunction() != entry)
      return "used in " + i->getFunction()->getName().str() +
             ", which is not inlined into the entry";
    if (auto *ld = llvm::dyn_cast<llvm::LoadInst>(i)) {
      if (ld->isVolatile() || ld->isAtomic())
        return "a volatile or atomic load";
      if (!inside(dl.getTypeStoreSize(ld->getType())))
        return "a load outside the variable";
      continue;
    }
    if (auto *st = llvm::dyn_cast<llvm::StoreInst>(i)) {
      if (st->getValueOperand() == p)
        return "its address is stored";
      if (st->isVolatile() || st->isAtomic())
        return "a volatile or atomic store";
      if (!inside(dl.getTypeStoreSize(st->getValueOperand()->getType())))
        return "a store outside the variable";
      continue;
    }
    if (auto *mi = llvm::dyn_cast<llvm::MemIntrinsic>(i)) {
      if (mi->isVolatile())
        return "a volatile memory copy";
      auto *len = llvm::dyn_cast<llvm::ConstantInt>(mi->getLength());
      if (len == nullptr || !inside(len->getZExtValue()))
        return "a memory copy of unknown length or outside the variable";
      if (auto *mt = llvm::dyn_cast<llvm::MemTransferInst>(mi))
        if (mt->getSource() == p && mt->getDest() == p)
          return "copied onto itself";
      continue;
    }
    if (auto *ii = llvm::dyn_cast<llvm::IntrinsicInst>(i))
      if (ii->isLifetimeStartOrEnd())
        continue;
    return std::string("used by ") + i->getOpcodeName();
  }
  return "";
}

// llvmbmc cannot take an array or record through memory in one piece, so the
// initial value goes in element by element
void store_initial(llvm::IRBuilder<> &b, llvm::Constant *c, llvm::Type *root,
                   llvm::Value *base, std::vector<llvm::Value *> idx) {
  llvm::Type *t = c->getType();
  if (!t->isAggregateType()) {
    llvm::Value *p = idx.size() > 1 ? b.CreateInBoundsGEP(root, base, idx) : base;
    b.CreateStore(c, p);
    return;
  }
  unsigned n = llvm::isa<llvm::ArrayType>(t)
                   ? llvm::cast<llvm::ArrayType>(t)->getNumElements()
                   : llvm::cast<llvm::StructType>(t)->getNumElements();
  for (unsigned k = 0; k < n; k++) {
    auto *e = c->getAggregateElement(k);
    if (e == nullptr || llvm::isa<llvm::UndefValue>(e))
      continue;
    auto next = idx;
    next.push_back(b.getInt32(k));
    store_initial(b, e, root, base, next);
  }
}

// Every package variable the entry touches becomes a local of the entry,
// set to the variable's initial value when the entry starts. llvmbmc starts
// a global at the same initial value, and nothing runs after the entry, so
// the checks see the same values; they are just no longer in memory.
void promote_globals(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *entry = m.getFunction(entry_name);
  for (auto &f : m)
    if (&f != entry && !f.isDeclaration() && !f.use_empty())
      for (auto *u : f.users())
        if (auto *c = llvm::dyn_cast<llvm::CallBase>(u))
          if (c->getFunction() == entry) {
            std::cerr << "ada_prep: promote-globals: " << f.getName().str()
                      << " is still called from the entry, run inline first\n";
            return;
          }

  llvm::IRBuilder<> b(&*entry->getEntryBlock().getFirstInsertionPt());
  unsigned moved = 0, kept = 0;
  std::vector<llvm::GlobalVariable *> gs;
  for (auto &g : m.globals())
    gs.push_back(&g);
  for (auto *g : gs) {
    if (g->isConstant() || g->use_empty())
      continue;
    llvm::Type *t = g->getValueType();
    if (!t->isSingleValueType() && !t->isAggregateType())
      continue;
    bool used_in_entry = false;
    for (auto *u : g->users()) {
      if (auto *i = llvm::dyn_cast<llvm::Instruction>(u))
        used_in_entry |= i->getFunction() == entry;
      else
        used_in_entry = true;
    }
    if (!used_in_entry)
      continue;
    const auto &dl = m.getDataLayout();
    std::string why = g->hasUniqueInitializer()
                          ? address_escapes(g, entry, dl, 0,
                                            dl.getTypeAllocSize(t))
                          : "it has no initial value";
    if (!why.empty()) {
      std::cerr << "ada_prep: promote-globals: keeping " << g->getName().str()
                << " in memory, " << why << "\n";
      kept++;
      continue;
    }
    llvm::convertUsersOfConstantsToInstructions({g});
    auto *a = b.CreateAlloca(t, nullptr, g->getName() + ".local");
    a->setAlignment(g->getAlign().valueOrOne());
    store_initial(b, g->getInitializer(), t, a, {b.getInt32(0)});
    g->replaceUsesWithIf(a, [&](llvm::Use &u) {
      auto *i = llvm::dyn_cast<llvm::Instruction>(u.getUser());
      return i != nullptr && i->getFunction() == entry;
    });
    if (g->use_empty())
      g->eraseFromParent();
    moved++;
  }
  std::cerr << "ada_prep: promote-globals: " << moved << " moved to locals, "
            << kept << " kept in memory\n";
}

// A load from a constant global at a constant offset inside it is just that
// constant. gnat builds initial values of records and arrays this way.
void fold_constant_loads(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *entry = m.getFunction(entry_name);
  const auto &dl = m.getDataLayout();
  unsigned folded = 0;
  std::vector<llvm::LoadInst *> loads;
  for (auto &bb : *entry)
    for (auto &i : bb)
      if (auto *ld = llvm::dyn_cast<llvm::LoadInst>(&i))
        if (!ld->isVolatile() && !ld->isAtomic())
          loads.push_back(ld);
  for (auto *ld : loads) {
    llvm::APInt off(dl.getIndexTypeSizeInBits(ld->getPointerOperandType()), 0);
    auto *base = ld->getPointerOperand()->stripAndAccumulateConstantOffsets(
        dl, off, /*AllowNonInbounds=*/true);
    auto *g = llvm::dyn_cast<llvm::GlobalVariable>(base);
    if (g == nullptr || !g->isConstant() || !g->hasDefinitiveInitializer())
      continue;
    uint64_t n = dl.getTypeStoreSize(ld->getType());
    if (off.isNegative() ||
        off.getZExtValue() + n > dl.getTypeAllocSize(g->getValueType()))
      continue;
    auto *c = llvm::ConstantFoldLoadFromConst(g->getInitializer(), ld->getType(),
                                              off, dl);
    if (c == nullptr || llvm::isa<llvm::UndefValue>(c))
      continue;
    ld->replaceAllUsesWith(c);
    ld->eraseFromParent();
    folded++;
  }
  std::cerr << "ada_prep: fold-constant-loads: " << folded << " loads folded\n";
}

// every scalar inside a constant, with its byte offset
void leaves(const llvm::DataLayout &dl, llvm::Constant *c, uint64_t at,
            std::vector<std::pair<uint64_t, llvm::Constant *>> &out) {
  llvm::Type *t = c->getType();
  if (auto *at_ = llvm::dyn_cast<llvm::ArrayType>(t)) {
    uint64_t step = dl.getTypeAllocSize(at_->getElementType());
    for (unsigned k = 0; k < at_->getNumElements(); k++)
      leaves(dl, c->getAggregateElement(k), at + k * step, out);
  } else if (auto *st = llvm::dyn_cast<llvm::StructType>(t)) {
    auto *sl = dl.getStructLayout(st);
    for (unsigned k = 0; k < st->getNumElements(); k++)
      leaves(dl, c->getAggregateElement(k), at + sl->getElementOffset(k), out);
  } else {
    out.push_back({at, c});
  }
}

// the byte offset a chain of GEPs adds to its base, built as instructions
llvm::Value *offset_of(llvm::IRBuilder<> &b, const llvm::DataLayout &dl,
                       llvm::Value *p, llvm::Value *base, unsigned bits) {
  llvm::Value *sum = b.getIntN(bits, 0);
  while (p != base) {
    auto *gep = llvm::cast<llvm::GEPOperator>(p);
    llvm::SmallMapVector<llvm::Value *, llvm::APInt, 4> vars;
    llvm::APInt k(bits, 0);
    if (!gep->collectOffset(dl, bits, vars, k))
      return nullptr;
    sum = b.CreateAdd(sum, b.getInt(k));
    for (auto &v : vars) {
      llvm::Value *x = b.CreateSExtOrTrunc(v.first, b.getIntNTy(bits));
      sum = b.CreateAdd(sum, b.CreateMul(x, b.getInt(v.second)));
    }
    p = gep->getPointerOperand();
  }
  return sum;
}

llvm::FunctionCallee nondet_for(llvm::Module &m, llvm::Type *t) {
  const char *name = nullptr;
  if (t->isFloatTy())
    name = "__VERIFIER_nondet_float";
  else if (t->isDoubleTy())
    name = "__VERIFIER_nondet_double";
  else if (t->isIntegerTy(8))
    name = "__VERIFIER_nondet_char";
  else if (t->isIntegerTy(16))
    name = "__VERIFIER_nondet_short";
  else if (t->isIntegerTy(32))
    name = "__VERIFIER_nondet_int";
  else if (t->isIntegerTy(64))
    name = "__VERIFIER_nondet_long";
  if (name == nullptr)
    return {};
  return m.getOrInsertFunction(name, t);
}

// A read of a constant table at a place only known at run time becomes a
// choice between the table's values, so the table no longer has to be in
// llvmbmc's memory. A read outside the table fails like llvmbmc -n would
// fail it (with --bounds-check), or else gives any value, which covers
// whatever llvmbmc would have read there.
void tables_to_choices(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *entry = m.getFunction(entry_name);
  const auto &dl = m.getDataLayout();
  std::vector<llvm::LoadInst *> loads;
  for (auto &bb : *entry)
    for (auto &i : bb)
      if (auto *ld = llvm::dyn_cast<llvm::LoadInst>(&i))
        if (!ld->isVolatile() && !ld->isAtomic())
          loads.push_back(ld);

  unsigned done = 0;
  for (auto *ld : loads) {
    auto *base = llvm::getUnderlyingObject(ld->getPointerOperand(), 0);
    auto *g = llvm::dyn_cast<llvm::GlobalVariable>(base);
    if (g == nullptr || !g->isConstant() || !g->hasDefinitiveInitializer() ||
        !g->getValueType()->isAggregateType())
      continue;
    // only plain GEP chains down to the table
    bool plain = true;
    for (llvm::Value *p = ld->getPointerOperand(); p != g;) {
      auto *gep = llvm::dyn_cast<llvm::GEPOperator>(p);
      if (gep == nullptr) {
        plain = false;
        break;
      }
      p = gep->getPointerOperand();
    }
    if (!plain)
      continue;
    llvm::Type *t = ld->getType();
    std::vector<std::pair<uint64_t, llvm::Constant *>> all, cells;
    leaves(dl, g->getInitializer(), 0, all);
    for (auto &c : all)
      if (c.second->getType() == t)
        cells.push_back(c);
    if (cells.empty())
      continue;
    auto nd = nondet_for(m, t);
    if (!settings().bounds_check && !nd)
      continue;

    unsigned bits = dl.getIndexTypeSizeInBits(ld->getPointerOperandType());
    llvm::IRBuilder<> b(ld);

    // With one index only known at run time, offset = base + scale * index,
    // so compare the index itself and build no arithmetic (llvmbmc -l would
    // put overflow checks on it).
    llvm::Value *var = nullptr;
    llvm::APInt scale(bits, 0), konst(bits, 0);
    bool single = true;
    for (llvm::Value *p = ld->getPointerOperand(); p != g && single;) {
      auto *gep = llvm::cast<llvm::GEPOperator>(p);
      llvm::SmallMapVector<llvm::Value *, llvm::APInt, 4> vars;
      llvm::APInt k(bits, 0);
      if (!gep->collectOffset(dl, bits, vars, k)) {
        single = false;
        break;
      }
      konst += k;
      for (auto &v : vars) {
        if (var != nullptr) {
          single = false;
          break;
        }
        var = v.first;
        scale = v.second;
      }
      p = gep->getPointerOperand();
    }
    single = single && var != nullptr && !scale.isZero();

    llvm::Value *off = nullptr, *idx = nullptr;
    if (single)
      idx = b.CreateSExtOrTrunc(var, b.getIntNTy(bits));
    else
      off = offset_of(b, dl, ld->getPointerOperand(), g, bits);
    if (!single && off == nullptr)
      continue;
    std::vector<std::pair<llvm::APInt, llvm::Constant *>> rows;
    for (auto &c : cells) {
      if (single) {
        llvm::APInt d = llvm::APInt(bits, c.first) - konst;
        if (d.srem(scale).isZero())
          rows.push_back({d.sdiv(scale), c.second});
      } else {
        rows.push_back({llvm::APInt(bits, c.first), c.second});
      }
    }
    if (rows.empty())
      continue;

    // which rows the index can really reach is left to ranges; rows one
    // after another are inside by two compares, which ranges can decide
    bool run = single;
    for (size_t k = 1; run && k < rows.size(); k++)
      run = rows[k].first == rows[k - 1].first + 1;
    llvm::Value *v = cells.front().second;
    llvm::Value *in = b.getFalse();
    if (run)
      in = b.CreateAnd(b.CreateICmpSGE(idx, b.getInt(rows.front().first)),
                       b.CreateICmpSLE(idx, b.getInt(rows.back().first)));
    for (auto it = rows.rbegin(); it != rows.rend(); ++it) {
      llvm::Value *eq = b.CreateICmpEQ(single ? idx : off, b.getInt(it->first));
      v = b.CreateSelect(eq, it->second, v);
      if (!run)
        in = b.CreateOr(in, eq);
    }

    llvm::BasicBlock *here = ld->getParent();
    llvm::BasicBlock *rest = here->splitBasicBlock(ld, here->getName() + ".rest");
    llvm::BasicBlock *out = llvm::BasicBlock::Create(
        m.getContext(), here->getName() + ".outside", entry, rest);
    here->getTerminator()->eraseFromParent();
    llvm::IRBuilder<>(here).CreateCondBr(in, rest, out);
    llvm::IRBuilder<> ob(out);
    llvm::Value *odd = nullptr;
    if (settings().bounds_check) {
      auto *ptr = ob.getPtrTy();
      auto fail = m.getOrInsertFunction("__assert_fail", ob.getVoidTy(), ptr,
                                        ptr, ob.getInt32Ty(), ptr);
      auto *null = llvm::ConstantPointerNull::get(ptr);
      ob.CreateCall(fail, {null, null, ob.getInt32(0), null});
      odd = cells.front().second;
    } else {
      odd = ob.CreateCall(nd);
    }
    ob.CreateBr(rest);
    llvm::IRBuilder<> rb(&*rest->begin());
    auto *phi = rb.CreatePHI(t, 2);
    phi->addIncoming(v, here);
    phi->addIncoming(odd, out);
    ld->replaceAllUsesWith(phi);
    ld->eraseFromParent();
    done++;
  }
  std::cerr << "ada_prep: tables-to-choices: " << done << " table reads\n";
}

// Unroll the way llvmbmc does (bounded_unroll_pass in llvm_utils.cpp: the
// whole trip count when it is known and small enough, else -u copies), then
// end every path that would go round again the way llvmbmc ends it: a check
// that it cannot happen (a failed assert), or with --unwind-assertions false,
// no path at all.
// After this the program has no loops and each copy's values can be seen.
void unroll(llvm::Module &m, const std::string &) {
  auto &o = settings();
  llvm::TargetLibraryInfoImpl tlii(llvm::Triple(m.getTargetTriple()));
  llvm::TargetTransformInfo tti(m.getDataLayout());
  unsigned loops_done = 0, cut = 0;
  for (auto &f : m) {
    if (f.isDeclaration())
      continue;
    {
      llvm::PassBuilder pb;
      llvm::LoopAnalysisManager lam;
      llvm::FunctionAnalysisManager fam;
      llvm::CGSCCAnalysisManager cgam;
      llvm::ModuleAnalysisManager mam;
      pb.registerModuleAnalyses(mam);
      pb.registerCGSCCAnalyses(cgam);
      pb.registerFunctionAnalyses(fam);
      pb.registerLoopAnalyses(lam);
      pb.crossRegisterProxies(lam, fam, cgam, mam);
      llvm::FunctionPassManager fpm;
      fpm.addPass(llvm::LoopSimplifyPass());
      fpm.addPass(llvm::LCSSAPass());
      fpm.run(f, fam);
    }
    llvm::DominatorTree dt(f);
    llvm::LoopInfo li(dt);
    llvm::AssumptionCache ac(f);
    llvm::TargetLibraryInfo tli(tlii);
    llvm::ScalarEvolution se(f, tli, ac, dt, li);
    llvm::OptimizationRemarkEmitter ore(&f);
    auto loops = li.getLoopsInPreorder();
    for (auto it = loops.rbegin(); it != loops.rend(); ++it) {
      llvm::Loop *l = *it;
      unsigned tc = se.getSmallConstantTripCount(l);
      uint64_t size = 0;
      for (auto *b : l->blocks())
        size += b->size();
      bool exact = tc != 0 && (uint64_t)tc * size <= o.unroll_budget;
      unsigned count = exact ? tc : o.unroll_count;
      if (!exact && count < 2)
        continue;
      llvm::UnrollLoopOptions ulo;
      ulo.Count = count;
      ulo.Force = true;
      ulo.Runtime = false;
      ulo.AllowExpensiveTripCount = true;
      ulo.UnrollRemainder = false;
      ulo.ForgetAllSCEV = true;
      ulo.SCEVExpansionBudget = 0;
      if (llvm::UnrollLoop(l, ulo, &li, &se, &dt, &ac, &tti, &ore, true) !=
          llvm::LoopUnrollResult::Unmodified)
        loops_done++;
    }

    llvm::SmallVector<std::pair<const llvm::BasicBlock *, const llvm::BasicBlock *>>
        back;
    llvm::FindFunctionBackedges(f, back);
    for (auto &e : back) {
      auto *from = const_cast<llvm::BasicBlock *>(e.first);
      auto *to = const_cast<llvm::BasicBlock *>(e.second);
      auto *end = llvm::BasicBlock::Create(m.getContext(),
                                           to->getName() + ".unwound", &f);
      // a call, not a bare unreachable: LLVM may take a block that only
      // holds unreachable as never reached and remove it with the paths to
      // it, and then the check would be gone
      llvm::IRBuilder<> b(end);
      auto *ptr = b.getPtrTy();
      if (o.unwind_assertions) {
        auto fail = m.getOrInsertFunction("__assert_fail", b.getVoidTy(), ptr,
                                          ptr, b.getInt32Ty(), ptr);
        auto *null = llvm::ConstantPointerNull::get(ptr);
        b.CreateCall(fail, {null, null, b.getInt32(0), null});
      } else {
        auto stop = m.getOrInsertFunction("__VERIFIER_assume", b.getVoidTy(),
                                          b.getInt32Ty());
        b.CreateCall(stop, {b.getInt32(0)});
      }
      b.CreateUnreachable();
      to->removePredecessor(from);
      from->getTerminator()->replaceSuccessorWith(to, end);
      cut++;
    }
  }
  std::cerr << "ada_prep: unroll: " << loops_done << " loops unrolled, " << cut
            << " back edges ended\n";
}

// gnat takes X'Address as ptrtoint then inttoptr; with an integer as wide
// as a pointer that is the same pointer, and the casts stop SROA
void fold_address_casts(llvm::Module &m, const std::string &) {
  const auto &dl = m.getDataLayout();
  unsigned folded = 0;
  for (auto &f : m)
    for (auto &bb : f)
      for (auto it = bb.begin(); it != bb.end();) {
        auto *i2p = llvm::dyn_cast<llvm::IntToPtrInst>(&*it++);
        if (i2p == nullptr)
          continue;
        auto *p2i = llvm::dyn_cast<llvm::PtrToIntInst>(i2p->getOperand(0));
        if (p2i == nullptr)
          continue;
        auto *src = p2i->getPointerOperand();
        unsigned w = p2i->getType()->getIntegerBitWidth();
        if (src->getType() != i2p->getType() ||
            w != dl.getPointerSizeInBits(i2p->getAddressSpace()))
          continue;
        i2p->replaceAllUsesWith(src);
        i2p->eraseFromParent();
        if (p2i->use_empty())
          p2i->eraseFromParent();
        folded++;
      }
  std::cerr << "ada_prep: fold-address-casts: " << folded << " folded\n";
}

llvm::Value *load_parts(llvm::IRBuilder<> &b, llvm::Type *t, llvm::Value *p,
                        llvm::Align a) {
  if (!t->isAggregateType())
    return b.CreateAlignedLoad(t, p, a);
  const auto &dl = b.GetInsertBlock()->getModule()->getDataLayout();
  llvm::Value *v = llvm::PoisonValue::get(t);
  unsigned n = t->isArrayTy() ? t->getArrayNumElements()
                              : t->getStructNumElements();
  for (unsigned k = 0; k < n; k++) {
    auto *q = b.CreateConstInBoundsGEP2_32(t, p, 0, k);
    uint64_t off = dl.getIndexedOffsetInType(t, {b.getInt32(0), b.getInt32(k)});
    llvm::Type *et = t->isArrayTy() ? t->getArrayElementType()
                                    : t->getStructElementType(k);
    v = b.CreateInsertValue(v, load_parts(b, et, q, llvm::commonAlignment(a, off)), k);
  }
  return v;
}

void store_parts(llvm::IRBuilder<> &b, llvm::Value *v, llvm::Value *p,
                 llvm::Align a) {
  llvm::Type *t = v->getType();
  if (!t->isAggregateType()) {
    b.CreateAlignedStore(v, p, a);
    return;
  }
  const auto &dl = b.GetInsertBlock()->getModule()->getDataLayout();
  unsigned n = t->isArrayTy() ? t->getArrayNumElements()
                              : t->getStructNumElements();
  for (unsigned k = 0; k < n; k++) {
    auto *q = b.CreateConstInBoundsGEP2_32(t, p, 0, k);
    uint64_t off = dl.getIndexedOffsetInType(t, {b.getInt32(0), b.getInt32(k)});
    store_parts(b, b.CreateExtractValue(v, k), q, llvm::commonAlignment(a, off));
  }
}

// SROA leaves a copy between a local and a variable still in memory as one
// load or store of the whole array, which llvmbmc cannot read from memory;
// do it one element at a time, then fold the extract of an insert away
void split_aggregates(llvm::Module &m, const std::string &) {
  unsigned split = 0;
  for (auto &f : m) {
    std::vector<llvm::Instruction *> todo;
    for (auto &bb : f)
      for (auto &i : bb) {
        if (auto *l = llvm::dyn_cast<llvm::LoadInst>(&i)) {
          if (l->isSimple() && l->getType()->isAggregateType())
            todo.push_back(l);
        } else if (auto *s = llvm::dyn_cast<llvm::StoreInst>(&i)) {
          if (s->isSimple() && s->getValueOperand()->getType()->isAggregateType())
            todo.push_back(s);
        }
      }
    for (auto *i : todo) {
      llvm::IRBuilder<> b(i);
      if (auto *l = llvm::dyn_cast<llvm::LoadInst>(i))
        l->replaceAllUsesWith(load_parts(b, l->getType(), l->getPointerOperand(),
                                         l->getAlign()));
      else {
        auto *s = llvm::cast<llvm::StoreInst>(i);
        store_parts(b, s->getValueOperand(), s->getPointerOperand(), s->getAlign());
      }
      i->eraseFromParent();
      split++;
    }
  }
  // InstSimplify only looks at the insertvalue right below an extractvalue
  for (auto &f : m)
    for (auto &bb : f)
      for (auto &i : bb) {
        auto *ev = llvm::dyn_cast<llvm::ExtractValueInst>(&i);
        if (ev == nullptr || ev->getNumIndices() != 1)
          continue;
        unsigned k = ev->getIndices()[0];
        llvm::Value *agg = ev->getAggregateOperand();
        llvm::Value *found = nullptr;
        while (found == nullptr) {
          if (auto *iv = llvm::dyn_cast<llvm::InsertValueInst>(agg)) {
            if (iv->getNumIndices() != 1)
              break;
            if (iv->getIndices()[0] == k)
              found = iv->getInsertedValueOperand();
            else
              agg = iv->getAggregateOperand();
          } else {
            if (auto *c = llvm::dyn_cast<llvm::Constant>(agg))
              found = c->getAggregateElement(k);
            break;
          }
        }
        if (found != nullptr && !llvm::isa<llvm::PoisonValue>(found))
          ev->replaceAllUsesWith(found);
      }
  run_function_passes(m, [](llvm::FunctionPassManager &fpm) {
    fpm.addPass(llvm::InstSimplifyPass());
    fpm.addPass(llvm::DCEPass());
  });
  unsigned left = 0;
  for (auto &f : m)
    for (auto &bb : f)
      for (auto &i : bb)
        left += llvm::isa<llvm::InsertValueInst>(i);
  std::cerr << "ada_prep: split-aggregates: " << split << " split, " << left
            << " insertvalue left\n";
}

// the text of a message string somewhere inside a constant argument
std::string message_in(llvm::Value *v, int depth = 0) {
  if (depth > 6)
    return "";
  if (auto *g = llvm::dyn_cast<llvm::GlobalVariable>(v))
    return g->hasInitializer() ? message_in(g->getInitializer(), depth + 1) : "";
  if (auto *cda = llvm::dyn_cast<llvm::ConstantDataSequential>(v))
    return cda->isString() ? cda->getAsString().str() : "";
  if (auto *c = llvm::dyn_cast<llvm::Constant>(v))
    for (auto &op : c->operands()) {
      auto s = message_in(op, depth + 1);
      if (!s.empty())
        return s;
    }
  return "";
}

// llvmbmc turns a call to one of these into a check at the call and never
// reads its arguments, which are only the message for the user; without them
// the message strings need not be put into memory at the start. gnat-llvm's
// debug info does not load in LLVM 20, so the file and line in the message
// (the first one, e.g. a-ngelfu.ads:115) become the call's location, which
// llvmbmc prints for the check.
void drop_failure_messages(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *entry = m.getFunction(entry_name);
  llvm::DIBuilder dib(m);
  llvm::DISubprogram *sp = nullptr;
  std::map<std::string, llvm::DIScope *> files;
  if (entry != nullptr && entry->getSubprogram() == nullptr) {
    auto *file = dib.createFile(m.getSourceFileName(), "");
    dib.createCompileUnit(llvm::dwarf::DW_LANG_Ada95, file, "ada_prep", false,
                          "", 0, "", llvm::DICompileUnit::LineTablesOnly);
    sp = dib.createFunction(file, entry_name, entry_name, file, 0,
                            dib.createSubroutineType(dib.getOrCreateTypeArray({})),
                            0, llvm::DINode::FlagZero,
                            llvm::DISubprogram::SPFlagDefinition);
    entry->setSubprogram(sp);
    m.addModuleFlag(llvm::Module::Warning, "Debug Info Version",
                    llvm::DEBUG_METADATA_VERSION);
  }
  const std::regex where(R"(([A-Za-z0-9_.-]+\.ad[bs]):([0-9]+))");
  unsigned dropped = 0, placed = 0;
  for (auto &f : m) {
    auto n = f.getName();
    if (!f.isDeclaration() ||
        !(n == "system__assertions__raise_assert_failure" ||
          n == "__gnat_raise_exception" || n.starts_with("__gnat_rcheck_") ||
          n == "__assert_fail"))
      continue;
    for (auto *u : f.users()) {
      auto *c = llvm::dyn_cast<llvm::CallBase>(u);
      if (c == nullptr || c->getCalledOperand()->stripPointerCasts() != &f)
        continue;
      std::string text;
      for (auto &a : c->args())
        if (text.empty())
          text = message_in(a);
      std::smatch hit;
      if (sp != nullptr && c->getFunction() == entry && !c->getDebugLoc() &&
          std::regex_search(text, hit, where)) {
        std::string name = hit[1];
        auto &scope = files[name];
        if (scope == nullptr)
          scope = dib.createLexicalBlockFile(sp, dib.createFile(name, ""));
        c->setDebugLoc(llvm::DILocation::get(m.getContext(),
                                             std::stoul(hit[2]), 0, scope));
        placed++;
      }
      for (auto &a : c->args())
        if (!llvm::isa<llvm::ConstantData>(a)) {
          a.set(llvm::Constant::getNullValue(a->getType()));
          dropped++;
        }
    }
  }
  dib.finalize();
  std::cerr << "ada_prep: drop-failure-messages: " << dropped
            << " arguments, " << placed << " checks given their line\n";
}

// drop the variables and functions nothing uses any more, so llvmbmc does
// not put their initial values into the formula
void drop_unused(llvm::Module &m, const std::string &entry_name) {
  run_function_passes(m, [](llvm::FunctionPassManager &fpm) {
    fpm.addPass(llvm::DCEPass());
  });
  unsigned dropped = 0;
  drop_unreached_bodies(m, entry_name);
  for (bool again = true; again;) {
    again = false;
    for (auto it = m.global_begin(); it != m.global_end();) {
      auto &g = *it++;
      g.removeDeadConstantUsers();
      if (g.use_empty()) {
        g.eraseFromParent();
        dropped++;
        again = true;
      }
    }
    for (auto it = m.begin(); it != m.end();) {
      auto &f = *it++;
      if (f.getName() == entry_name)
        continue;
      f.removeDeadConstantUsers();
      if (f.use_empty()) {
        f.eraseFromParent();
        dropped++;
        again = true;
      }
    }
  }
  std::cerr << "ada_prep: drop-unused: " << dropped << " dropped\n";
}

// What ranges leaves behind: branches with nothing on either side any more,
// and math calls whose value nothing uses. llvmbmc only states facts about a
// math call's result, so such a call adds nothing but work. SimplifyCFG is
// told not to move code between paths or speculate it.
void tidy(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *entry = m.getFunction(entry_name);
  auto math = [](llvm::StringRef n) {
    if (n.ends_with("f") || n.ends_with("l"))
      n = n.drop_back();
    for (auto *x : {"sin", "cos", "tan", "asin", "acos", "atan", "atan2", "exp",
                    "log", "sinh", "cosh", "tanh", "pow", "sqrt", "fabs"})
      if (n == x)
        return true;
    return false;
  };
  unsigned calls = 0;
  for (bool again = true; again;) {
    again = false;
    run_function_passes(m, [](llvm::FunctionPassManager &fpm) {
      fpm.addPass(llvm::SimplifyCFGPass(llvm::SimplifyCFGOptions()
                                            .hoistCommonInsts(false)
                                            .sinkCommonInsts(false)
                                            .speculateBlocks(false)
                                            .convertSwitchToLookupTable(false)
                                            .bonusInstThreshold(0)));
      fpm.addPass(llvm::DCEPass());
    });
    std::vector<llvm::CallInst *> dead;
    for (auto &bb : *entry)
      for (auto &i : bb)
        if (auto *c = llvm::dyn_cast<llvm::CallInst>(&i))
          if (c->use_empty() && c->getCalledFunction() &&
              math(c->getCalledFunction()->getName()))
            dead.push_back(c);
    for (auto *c : dead)
      c->eraseFromParent();
    calls += dead.size();
    again = !dead.empty();
  }
  unsigned blocks = entry->size();
  std::cerr << "ada_prep: tidy: " << calls << " unused math calls removed, "
            << blocks << " blocks left\n";
}

struct pass_info {
  std::string help;
  std::function<void(llvm::Module &, const std::string &)> run;
};

std::map<std::string, pass_info> &registry() {
  static std::map<std::string, pass_info> r = {
      {"none", {"link only, change nothing",
                [](llvm::Module &, const std::string &) {}}},
      {"inline", {"inline every call into the entry, as llvmbmc does",
                  inline_all}},
      {"bounds-checks",
       {"with --bounds-check, write llvmbmc -n's index checks as branches",
        bounds_checks}},
      {"sroa", {"split local arrays and records into values (SROA, mem2reg)",
                sroa}},
      {"fold-constant-loads",
       {"replace a load from a constant at a fixed place by its value",
        fold_constant_loads}},
      {"fold-address-casts",
       {"undo a pointer to integer to pointer round trip", fold_address_casts}},
      {"unroll",
       {"unroll loops as llvmbmc -u does and end the paths past the last copy",
        unroll}},
      {"split-aggregates",
       {"load and store whole arrays and records one element at a time",
        split_aggregates}},
      {"drop-failure-messages",
       {"pass no message to the calls llvmbmc turns into checks",
        drop_failure_messages}},
      {"drop-unused",
       {"remove variables and functions nothing uses", drop_unused}},
      {"tidy",
       {"remove empty branches and math calls whose value nothing uses",
        tidy}},
      {"ranges",
       {"decide branches and values from the ranges values can have (after "
        "unroll)",
        decide_by_ranges}},
      {"all",
       {"inline, bounds-checks, sroa, unroll, fold-address-casts, "
        "promote-globals, sroa, "
        "split-aggregates, fold-constant-loads, tables-to-choices, ranges, "
        "tidy, drop-failure-messages, drop-unused",
        [](llvm::Module &m, const std::string &e) {
          for (auto *p : {"inline", "bounds-checks", "sroa", "unroll",
                          "fold-address-casts",
                          "promote-globals", "sroa", "split-aggregates",
                          "fold-constant-loads",
                          "tables-to-choices", "ranges", "tidy",
                          "drop-failure-messages",
                          "drop-unused"})
            run_pass(p, m, e);
        }}},
      {"tables-to-choices",
       {"read a constant table at a run time index without memory",
        tables_to_choices}},
      {"promote-globals",
       {"make the package variables the entry uses locals of the entry",
        promote_globals}},
  };
  return r;
}

} // namespace

pass_settings &settings() {
  static pass_settings s;
  return s;
}

std::vector<std::string> pass_names() {
  std::vector<std::string> names;
  for (auto &p : registry())
    names.push_back(p.first + "  " + p.second.help);
  return names;
}

bool is_pass_name(const std::string &name) { return registry().count(name); }

void run_pass(const std::string &name, llvm::Module &m,
              const std::string &entry) {
  registry().at(name).run(m, entry);
}
