// Decide branches, selects and values from what each value can be.
//
// The entry has no loops by now (unroll ended every back edge), so one walk
// over the blocks in order sees every path. Each block keeps a few cases,
// one per path that is still told apart, and in each case every value has a
// range: an integer interval (ConstantRange, which wraps like llvmbmc's bit
// vectors) or a float interval with "may be NaN". A branch narrows its
// condition on each side and that flows back to the operands and on to
// their users. A side no case can take is removed with everything behind it,
// so a check whose failure cannot happen is gone before llvmbmc sees it.
//
// Every range holds every value the program can have there, so this only
// removes what cannot happen in the real program.

#include "passes.h"

#include "llvm/ADT/APSInt.h"
#include "llvm/ADT/Hashing.h"
#include "llvm/ADT/PostOrderIterator.h"
#include "llvm/IR/CFG.h"
#include "llvm/IR/ConstantRange.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/GetElementPtrTypeIterator.h"
#include "llvm/IR/Operator.h"
#include "llvm/Analysis/ConstantFolding.h"
#include "llvm/IR/Instructions.h"
#include "llvm/Transforms/Utils/Local.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <iostream>
#include <map>
#include <memory>
#include <optional>
#include <set>

namespace {

using llvm::APFloat;
using llvm::APInt;
using llvm::ConstantRange;
using llvm::Instruction;
const auto near = APFloat::rmNearestTiesToEven;

// Every number from lo to hi (none: no number at all), and NaN if nan. A
// zero at either end stands for both -0 and +0.
struct frange {
  APFloat lo, hi;
  bool none, nan;
};

bool lt(const APFloat &a, const APFloat &b) {
  return a.compare(b) == APFloat::cmpLessThan;
}

frange fall(const llvm::fltSemantics &s) {
  return {APFloat::getInf(s, true), APFloat::getInf(s, false), false, true};
}

frange fnone(const llvm::fltSemantics &s, bool nan) {
  frange r = fall(s);
  r.none = true;
  r.nan = nan;
  return r;
}

frange fspan(APFloat lo, APFloat hi, bool nan) {
  if (lo.isZero())
    lo = APFloat::getZero(lo.getSemantics(), true);
  if (hi.isZero())
    hi = APFloat::getZero(hi.getSemantics(), false);
  if (lt(hi, lo))
    return fnone(lo.getSemantics(), nan);
  return {lo, hi, false, nan};
}

frange fjoin(const frange &a, const frange &b) {
  if (a.none || b.none) {
    frange r = a.none ? b : a;
    r.nan = a.nan || b.nan;
    return r;
  }
  return fspan(lt(b.lo, a.lo) ? b.lo : a.lo, lt(a.hi, b.hi) ? b.hi : a.hi,
               a.nan || b.nan);
}

frange fmeet(const frange &a, const frange &b) {
  if (a.none || b.none)
    return fnone(a.lo.getSemantics(), a.nan && b.nan);
  return fspan(lt(a.lo, b.lo) ? b.lo : a.lo, lt(b.hi, a.hi) ? b.hi : a.hi,
               a.nan && b.nan);
}

bool has_inf(const frange &a) {
  return !a.none && (a.lo.isInfinity() || a.hi.isInfinity());
}

bool has_zero(const frange &a) {
  APFloat z = APFloat::getZero(a.lo.getSemantics());
  return !a.none && !lt(z, a.lo) && !lt(a.hi, z);
}

frange fneg(const frange &a) {
  if (a.none)
    return a;
  APFloat lo = a.hi, hi = a.lo;
  lo.changeSign();
  hi.changeSign();
  return fspan(lo, hi, a.nan);
}

// IEEE rounding is monotone, so rounding the exact ends gives the ends of
// the rounded results
frange farith(unsigned op, const frange &a, const frange &b, bool square) {
  auto &s = a.lo.getSemantics();
  bool nan = a.nan || b.nan;
  if (a.none || b.none)
    return fnone(s, nan);
  auto pinf = [](const APFloat &x) { return x.isInfinity() && !x.isNegative(); };
  auto minf = [](const APFloat &x) { return x.isInfinity() && x.isNegative(); };
  std::vector<std::pair<APFloat, APFloat>> ends;
  switch (op) {
  case Instruction::FAdd:
    ends = {{a.lo, b.lo}, {a.hi, b.hi}};
    nan |= (pinf(a.hi) && minf(b.lo)) || (minf(a.lo) && pinf(b.hi));
    break;
  case Instruction::FSub:
    ends = {{a.lo, b.hi}, {a.hi, b.lo}};
    nan |= (pinf(a.hi) && pinf(b.hi)) || (minf(a.lo) && minf(b.lo));
    break;
  case Instruction::FMul:
    if (square)
      ends = {{a.lo, a.lo}, {a.hi, a.hi}};
    else
      ends = {{a.lo, b.lo}, {a.lo, b.hi}, {a.hi, b.lo}, {a.hi, b.hi}};
    nan |= !square && ((has_zero(a) && has_inf(b)) || (has_zero(b) && has_inf(a)));
    break;
  case Instruction::FDiv:
    // x / 0 is an infinity unless x is 0 or NaN
    if (has_zero(b))
      return fspan(APFloat::getInf(s, true), APFloat::getInf(s, false),
                   nan || has_zero(a) || (has_inf(a) && has_inf(b)));
    ends = {{a.lo, b.lo}, {a.lo, b.hi}, {a.hi, b.lo}, {a.hi, b.hi}};
    nan |= has_inf(a) && has_inf(b);
    break;
  default:
    return fall(s);
  }
  std::optional<APFloat> lo, hi;
  for (auto &e : ends) {
    APFloat x = e.first;
    if (op == Instruction::FAdd)
      x.add(e.second, near);
    else if (op == Instruction::FSub)
      x.subtract(e.second, near);
    else if (op == Instruction::FMul)
      x.multiply(e.second, near);
    else
      x.divide(e.second, near);
    if (x.isNaN())
      return fall(s);
    if (!lo || lt(x, *lo))
      lo = x;
    if (!hi || lt(*hi, x))
      hi = x;
  }
  if (square && has_zero(a))
    lo = APFloat::getZero(s);
  return fspan(*lo, *hi, nan);
}

frange fconvert(const frange &a, const llvm::fltSemantics &s) {
  if (a.none)
    return fnone(s, a.nan);
  APFloat lo = a.lo, hi = a.hi;
  bool loses;
  lo.convert(s, near, &loses);
  hi.convert(s, near, &loses);
  return fspan(lo, hi, a.nan);
}

// Which of less (4), greater (2), equal (1) and unordered (8) a compare of a
// with b can give: the same bits as llvm's fcmp predicates.
unsigned outcomes(const frange &a, const frange &b) {
  unsigned o = a.nan || b.nan ? 8 : 0;
  if (!a.none && !b.none) {
    if (lt(a.lo, b.hi))
      o |= 4;
    if (lt(b.lo, a.hi))
      o |= 2;
    if (!lt(a.hi, b.lo) && !lt(b.hi, a.lo))
      o |= 1;
  }
  return o;
}

unsigned swap_outcomes(unsigned s) {
  return (s & 9) | ((s & 4) >> 1) | ((s & 2) << 1);
}

// what a can be when comparing it with b gives one of the outcomes in s
frange fnarrow(const frange &a, const frange &b, unsigned s) {
  auto &sem = a.lo.getSemantics();
  frange r = fnone(sem, a.nan && (s & 8));
  if (a.none)
    return r;
  frange num{a.lo, a.hi, false, false};
  if ((s & 8) && b.nan)
    return fjoin(r, num);
  if (b.none)
    return r;
  APFloat ninf = APFloat::getInf(sem, true), pinf = APFloat::getInf(sem, false);
  if ((s & 4) && lt(a.lo, b.hi)) {
    APFloat h = b.hi;
    h.next(true);
    r = fjoin(r, fmeet(num, fspan(ninf, h, false)));
  }
  if (s & 1)
    r = fjoin(r, fmeet(num, fspan(b.lo, b.hi, false)));
  if ((s & 2) && lt(b.lo, a.hi)) {
    APFloat l = b.lo;
    l.next(false);
    r = fjoin(r, fmeet(num, fspan(l, pinf, false)));
  }
  return r;
}

frange host_sqrt(const frange &a) {
  auto &s = a.lo.getSemantics();
  APFloat z = APFloat::getZero(s);
  bool nan = a.nan || (!a.none && lt(a.lo, z));
  if (a.none || lt(a.hi, z))
    return fnone(s, nan);
  // sqrt is correctly rounded (IEEE 754), as is the host's
  auto root = [&](const APFloat &x) {
    if (&s == &APFloat::IEEEsingle())
      return APFloat(std::sqrt(x.convertToFloat()));
    return APFloat(std::sqrt(x.convertToDouble()));
  };
  return fspan(root(lt(a.lo, z) ? z : a.lo), root(a.hi), nan);
}

// What sinf and cosf give, from the facts checked on every float with this
// libm (notes/trig_facts.md): for finite x, |sin x| <= min(1, |x|) and
// |cos x| <= 1; NaN for an infinite or NaN x.
frange trig(const frange &a, bool is_sin) {
  auto &s = a.lo.getSemantics();
  bool nan = a.nan || has_inf(a);
  if (a.none)
    return fnone(s, nan);
  APFloat one(s, 1);
  APFloat m = one;
  if (is_sin) {
    APFloat l = abs(a.lo), h = abs(a.hi);
    APFloat big = lt(l, h) ? h : l;
    if (lt(big, one))
      m = big;
  }
  return fspan(-m, m, nan);
}

// What atanf gives, from facts checked on every float with this libm
// (checks/atan_facts.c): NaN only for a NaN x, otherwise between 0 and x
// and no further from 0 than P, the float nearest pi/2.
frange atan_of(const frange &a) {
  auto &s = a.lo.getSemantics();
  if (a.none)
    return a;
  APFloat z = APFloat::getZero(s), p(0x1.921fb6p+0f);
  APFloat lo = z, hi = z;
  if (lt(a.lo, z))
    lo = lt(a.lo, -p) ? -p : a.lo;
  if (lt(z, a.hi))
    hi = lt(p, a.hi) ? p : a.hi;
  return fspan(lo, hi, a.nan);
}

frange fabs_of(const frange &a) {
  if (a.none)
    return a;
  APFloat z = APFloat::getZero(a.lo.getSemantics());
  if (!lt(a.lo, z))
    return a;
  if (lt(a.hi, z) || a.hi.isZero())
    return fneg(a);
  APFloat l = abs(a.lo);
  return fspan(z, lt(l, a.hi) ? a.hi : l, a.nan);
}

// |x| with the sign of y; a zero or NaN y can give either sign
frange copy_sign_of(const frange &x, const frange &y) {
  frange m = fabs_of(x), r = fnone(x.lo.getSemantics(), false);
  APFloat z = APFloat::getZero(x.lo.getSemantics());
  if (y.nan || (!y.none && !lt(y.hi, z)))
    r = fjoin(r, m);
  if (y.nan || (!y.none && !lt(z, y.lo)))
    r = fjoin(r, fneg(m));
  return r;
}

// a value's range: one of the two, or neither for anything else
struct range {
  std::optional<ConstantRange> i;
  std::optional<frange> f;
};

range of_int(const ConstantRange &c) { return {c, {}}; }
range of_float(const frange &f) { return {{}, f}; }

range top_of(llvm::Type *t) {
  if (t->isIntegerTy())
    return of_int(ConstantRange::getFull(t->getIntegerBitWidth()));
  if (t->isFloatingPointTy())
    return of_float(fall(t->getFltSemantics()));
  return {};
}

range empty_of(llvm::Type *t) {
  if (t->isIntegerTy())
    return of_int(ConstantRange::getEmpty(t->getIntegerBitWidth()));
  if (t->isFloatingPointTy())
    return of_float(fnone(t->getFltSemantics(), false));
  return {};
}

bool empty(const range &r) {
  return (r.i && r.i->isEmptySet()) || (r.f && r.f->none && !r.f->nan);
}

bool same(const range &a, const range &b) {
  if (a.i.has_value() != b.i.has_value() || a.f.has_value() != b.f.has_value())
    return false;
  if (a.i && *a.i != *b.i)
    return false;
  if (a.f) {
    auto &x = *a.f, &y = *b.f;
    if (x.none != y.none || x.nan != y.nan)
      return false;
    if (!x.none && (!x.lo.bitwiseIsEqual(y.lo) || !x.hi.bitwiseIsEqual(y.hi)))
      return false;
  }
  return true;
}

range join(const range &a, const range &b) {
  range r;
  if (a.i && b.i)
    r.i = a.i->unionWith(*b.i);
  if (a.f && b.f)
    r.f = fjoin(*a.f, *b.f);
  return r;
}

range meet(const range &a, const range &b) {
  range r = a;
  if (a.i && b.i)
    r.i = a.i->intersectWith(*b.i);
  if (a.f && b.f)
    r.f = fmeet(*a.f, *b.f);
  return r;
}

range truth(bool can_true, bool can_false) {
  if (can_true && can_false)
    return of_int(ConstantRange::getFull(1));
  if (!can_true && !can_false)
    return of_int(ConstantRange::getEmpty(1));
  return of_int(ConstantRange(APInt(1, can_true)));
}

std::optional<bool> known_bool(const range &r) {
  if (r.i && r.i->getBitWidth() == 1 && r.i->isSingleElement())
    return !r.i->getSingleElement()->isZero();
  return {};
}

ConstantRange iarith(unsigned op, const ConstantRange &a, const ConstantRange &b) {
  unsigned w = a.getBitWidth();
  auto full = ConstantRange::getFull(w);
  switch (op) {
  case Instruction::UDiv:
  case Instruction::SDiv:
  case Instruction::URem:
  case Instruction::SRem:
    // llvm leaves these undefined, llvmbmc gives them a value
    if (b.contains(APInt::getZero(w)))
      return full;
    if ((op == Instruction::SDiv || op == Instruction::SRem) &&
        a.contains(APInt::getSignedMinValue(w)) &&
        b.contains(APInt::getAllOnes(w)))
      return full;
    break;
  case Instruction::Shl:
  case Instruction::LShr:
  case Instruction::AShr:
    if (b.getUnsignedMax().uge(w))
      return full;
    break;
  }
  return a.binaryOp((Instruction::BinaryOps)op, b);
}

frange from_int(const ConstantRange &a, bool sign, const llvm::fltSemantics &s) {
  if (a.isEmptySet())
    return fnone(s, false);
  APFloat lo(s), hi(s);
  lo.convertFromAPInt(sign ? a.getSignedMin() : a.getUnsignedMin(), sign, near);
  hi.convertFromAPInt(sign ? a.getSignedMax() : a.getUnsignedMax(), sign, near);
  return fspan(lo, hi, false);
}

ConstantRange to_int(const frange &a, bool sign, unsigned w) {
  if (a.none)
    return a.nan ? ConstantRange::getFull(w) : ConstantRange::getEmpty(w);
  if (a.nan || has_inf(a))
    return ConstantRange::getFull(w);
  llvm::APSInt lo(w, !sign), hi(w, !sign);
  bool exact;
  if ((a.lo.convertToInteger(lo, APFloat::rmTowardZero, &exact) |
       a.hi.convertToInteger(hi, APFloat::rmTowardZero, &exact)) &
      APFloat::opInvalidOp)
    return ConstantRange::getFull(w);
  return ConstantRange::getNonEmpty(lo, hi + 1);
}

bool ends_path(llvm::StringRef n) {
  return n == "system__assertions__raise_assert_failure" ||
         n == "__gnat_raise_exception" || n.starts_with("__gnat_rcheck_") ||
         n == "__assert_fail" || n == "abort" || n == "exit" || n == "_exit";
}

bool is_assume(llvm::StringRef n) {
  return n == "assume" || n == "_Z6assumeb" || n.starts_with("__VERIFIER_assume");
}

// The function called, even when the call's type is not the one it was
// declared with: gnat gives each unit its own type for the message of an
// assertion, so a call from another unit does not match.
llvm::StringRef callee_name(const llvm::CallInst *c) {
  auto *f = llvm::dyn_cast<llvm::Function>(c->getCalledOperand()->stripPointerCasts());
  return f ? f->getName() : "";
}

// one path through the program, or several that were merged
// The ranges a case knows, by value number. A copy shares its chunks with
// the original until one of them writes to one, so splitting a case is
// cheap, and merging two skips the chunks they still share.
class value_map {
  static const unsigned width = 64;
  struct chunk {
    std::array<range, width> r;
    uint64_t has = 0;
  };
  std::vector<std::shared_ptr<chunk>> chunks;

  chunk &own(unsigned n) {
    if (n >= chunks.size())
      chunks.resize(n + 1);
    auto &p = chunks[n];
    if (!p)
      p = std::make_shared<chunk>();
    else if (p.use_count() > 1)
      p = std::make_shared<chunk>(*p);
    return *p;
  }

public:
  const range *find(int k) const {
    if (k < 0 || unsigned(k) / width >= chunks.size() || !chunks[k / width])
      return nullptr;
    auto &ch = *chunks[k / width];
    return ch.has >> (k % width) & 1 ? &ch.r[k % width] : nullptr;
  }
  void set(int k, const range &v) {
    if (k < 0)
      return;
    chunk &ch = own(k / width);
    ch.r[k % width] = v;
    ch.has |= uint64_t(1) << (k % width);
  }
  // keep what both have, joined; what only one has is not known on the
  // other's paths
  void join_from(const value_map &o) {
    if (chunks.size() > o.chunks.size())
      chunks.resize(o.chunks.size());
    for (unsigned n = 0; n < chunks.size(); n++) {
      if (!chunks[n] || chunks[n] == o.chunks[n])
        continue;
      if (!o.chunks[n]) {
        chunks[n] = nullptr;
        continue;
      }
      chunk &mine = own(n);
      const chunk &theirs = *o.chunks[n];
      mine.has &= theirs.has;
      for (unsigned j = 0; j < width; j++)
        if (mine.has >> j & 1)
          mine.r[j] = join(mine.r[j], theirs.r[j]);
    }
  }
};

struct path_case {
  value_map r;
  // the blocks a phi's value may have come from
  std::map<const llvm::PHINode *, std::set<const llvm::BasicBlock *>> from;
};

class analysis {
public:
  explicit analysis(llvm::Function &f) : f(f) {
    int n = 0;
    for (auto &a : f.args())
      ids[&a] = n++;
    for (auto &bb : f)
      for (auto &i : bb)
        ids[&i] = n++;
  }
  bool run();
  void apply(unsigned &branches, unsigned &values);

private:
  llvm::Function &f;
  llvm::DenseMap<const llvm::Value *, int> ids;
  std::map<const llvm::BasicBlock *, unsigned> order;
  std::map<const llvm::BasicBlock *, std::vector<const llvm::Value *>> live_at;
  std::map<const llvm::Value *, std::pair<unsigned, unsigned>> life;
  std::map<const llvm::BasicBlock *, std::vector<path_case>> waiting;
  std::map<const Instruction *, range> seen;
  std::map<llvm::BranchInst *, unsigned> taken;
  std::vector<const llvm::SelectInst *> splits;
  std::map<const llvm::GlobalVariable *, std::vector<const llvm::StoreInst *>> cells;
  llvm::DenseMap<const Instruction *, unsigned> seq;
  static const unsigned most_cases = 1024;

  int id(const llvm::Value *v) const {
    auto it = ids.find(v);
    return it == ids.end() ? -1 : it->second;
  }
  range get(const path_case &c, const llvm::Value *v) const;
  range known(const path_case &c, const llvm::Value *v) const;
  void find_cells();
  const llvm::GlobalVariable *cell_of(const path_case &c, const llvm::Value *p,
                                      ConstantRange &off) const;
  range load_of(const path_case &c, const llvm::LoadInst *ld) const;
  range eval(const path_case &c, const Instruction *i) const;
  bool narrow(path_case &c, const llvm::Value *v, const range &r,
              std::vector<const llvm::Value *> &work, bool *changed = nullptr);
  bool revise(path_case &c, const Instruction *i, const range &r,
              std::vector<const llvm::Value *> &work);
  bool settle(path_case &c, std::vector<const llvm::Value *> &work);
  void constrain(path_case c, const llvm::Value *v, const range &r,
                 unsigned depth, std::vector<path_case> &out);
  void enter(const llvm::BasicBlock *from, const llvm::BasicBlock *to,
             path_case c);
  void walk(const llvm::BasicBlock *bb, llvm::BasicBlock::const_iterator from,
            path_case c);
  const llvm::Value *few_values(const path_case &c, const Instruction &i) const;
  std::vector<path_case> merge(const llvm::BasicBlock *bb,
                               std::vector<path_case> in);
};

range analysis::get(const path_case &c, const llvm::Value *v) const {
  if (v->getType()->isIntegerTy())
    if (auto *k = llvm::dyn_cast<llvm::ConstantInt>(v))
      return of_int(ConstantRange(k->getValue()));
  if (auto *k = llvm::dyn_cast<llvm::ConstantFP>(v)) {
    if (k->getValueAPF().isNaN())
      return of_float(fnone(k->getValueAPF().getSemantics(), true));
    return of_float(fspan(k->getValueAPF(), k->getValueAPF(), false));
  }
  if (auto *r = c.r.find(id(v)))
    return *r;
  return top_of(v->getType());
}

// what the case says, or else what any path said when it got there
range analysis::known(const path_case &c, const llvm::Value *v) const {
  if (llvm::isa<llvm::Constant>(v) || c.r.find(id(v)))
    return get(c, v);
  if (auto *i = llvm::dyn_cast<Instruction>(v)) {
    auto it = seen.find(i);
    if (it != seen.end())
      return it->second;
  }
  return top_of(v->getType());
}

static bool made_of(llvm::Type *x, llvm::Type *t) {
  if (x == t)
    return true;
  auto *a = llvm::dyn_cast<llvm::ArrayType>(x);
  return a && made_of(a->getElementType(), t);
}

// A global that only the entry uses, by plain loads and stores of one type T
// through array indexing, holds T values at whole steps of T. A load sees
// its initial value or what a store before it wrote; with no loops left, a
// store that can come before is earlier in block order.
void analysis::find_cells() {
  for (auto &g : f.getParent()->globals()) {
    if (g.isConstant() || !g.hasLocalLinkage() || !g.hasUniqueInitializer())
      continue;
    std::vector<const llvm::Value *> work{&g}, geps;
    std::vector<const Instruction *> uses;
    bool ok = true;
    while (ok && !work.empty()) {
      const llvm::Value *v = work.back();
      work.pop_back();
      for (auto *u : v->users()) {
        auto *gep = llvm::dyn_cast<llvm::GEPOperator>(u);
        auto *ld = llvm::dyn_cast<llvm::LoadInst>(u);
        auto *st = llvm::dyn_cast<llvm::StoreInst>(u);
        if (gep && gep->getPointerOperand() == v) {
          geps.push_back(gep);
          work.push_back(gep);
        } else if ((ld && ld->isSimple()) ||
                   (st && st->isSimple() && st->getValueOperand() != v)) {
          ok = llvm::cast<Instruction>(u)->getFunction() == &f;
          uses.push_back(llvm::cast<Instruction>(u));
        } else {
          ok = false;
        }
      }
    }
    if (!ok || uses.empty())
      continue;
    auto type = [](const Instruction *i) {
      auto *st = llvm::dyn_cast<llvm::StoreInst>(i);
      return st ? st->getValueOperand()->getType() : i->getType();
    };
    llvm::Type *t = type(uses[0]);
    ok = made_of(g.getValueType(), t);
    for (auto *i : uses)
      ok &= type(i) == t;
    for (auto *v : geps)
      ok &= made_of(llvm::cast<llvm::GEPOperator>(v)->getSourceElementType(), t);
    if (!ok)
      continue;
    auto &st = cells[&g];
    for (auto *i : uses)
      if (auto *s = llvm::dyn_cast<llvm::StoreInst>(i))
        st.push_back(s);
  }
}

// the byte offsets into a cell global that p can point at
const llvm::GlobalVariable *analysis::cell_of(const path_case &c,
                                              const llvm::Value *p,
                                              ConstantRange &off) const {
  if (auto *g = llvm::dyn_cast<llvm::GlobalVariable>(p)) {
    off = ConstantRange(APInt(64, 0));
    return cells.count(g) ? g : nullptr;
  }
  auto *gep = llvm::dyn_cast<llvm::GEPOperator>(p);
  if (gep == nullptr)
    return nullptr;
  auto *g = cell_of(c, gep->getPointerOperand(), off);
  if (g == nullptr)
    return nullptr;
  const auto &dl = f.getParent()->getDataLayout();
  for (auto it = llvm::gep_type_begin(gep); it != llvm::gep_type_end(gep); ++it) {
    range r = known(c, it.getOperand());
    if (!r.i)
      return nullptr;
    APInt step(64, it.getSequentialElementStride(dl).getFixedValue());
    off = off.add(r.i->sextOrTrunc(64).multiply(ConstantRange(step)));
  }
  return g;
}

range analysis::load_of(const path_case &c, const llvm::LoadInst *ld) const {
  range none = top_of(ld->getType());
  ConstantRange at(64, true);
  auto *g = cell_of(c, ld->getPointerOperand(), at);
  if (g == nullptr)
    return none;
  const auto &dl = f.getParent()->getDataLayout();
  uint64_t size = dl.getTypeAllocSize(g->getValueType());
  uint64_t w = dl.getTypeAllocSize(ld->getType());
  if (w == 0 || size < w ||
      !ConstantRange(APInt(64, 0), APInt(64, size - w + 1)).contains(at))
    return none;
  uint64_t lo = at.getUnsignedMin().getZExtValue();
  uint64_t hi = at.getUnsignedMax().getZExtValue();
  range r = empty_of(ld->getType());
  if (g->getInitializer()->isNullValue()) {
    r = get(c, llvm::Constant::getNullValue(ld->getType()));
  } else {
    if ((hi - lo) / w > 4096)
      return none;
    for (uint64_t o = lo; o <= hi; o += w) {
      auto *k = llvm::ConstantFoldLoadFromConst(const_cast<llvm::Constant *>(g->getInitializer()),
                                                ld->getType(), APInt(64, o), dl);
      if (k == nullptr)
        return none;
      r = join(r, get(c, k));
    }
  }
  unsigned now = seq.lookup(ld);
  for (auto *s : cells.at(g)) {
    if (seq.count(s) && seq.lookup(s) >= now)
      continue;
    ConstantRange there(64, true);
    if (!cell_of(c, s->getPointerOperand(), there))
      return none;
    if (!there.intersectWith(at).isEmptySet())
      r = join(r, known(c, s->getValueOperand()));
  }
  return r;
}

range analysis::eval(const path_case &c, const Instruction *i) const {
  llvm::Type *t = i->getType();
  range none = top_of(t);
  if (!none.i && !none.f)
    return none;
  if (auto *ld = llvm::dyn_cast<llvm::LoadInst>(i))
    return load_of(c, ld);
  auto op = [&](unsigned k) { return get(c, i->getOperand(k)); };

  if (auto *phi = llvm::dyn_cast<llvm::PHINode>(i)) {
    auto it = c.from.find(phi);
    if (it == c.from.end())
      return none;
    range r = empty_of(t);
    for (auto *bb : it->second)
      r = join(r, get(c, phi->getIncomingValueForBlock(bb)));
    return r;
  }
  for (auto &u : i->operands())
    if (empty(get(c, u)))
      return empty_of(t);

  if (auto *bo = llvm::dyn_cast<llvm::BinaryOperator>(i)) {
    range a = op(0), b = op(1);
    // x - x is 0, or NaN when x is infinite or NaN
    if (a.f && bo->getOpcode() == Instruction::FSub &&
        i->getOperand(0) == i->getOperand(1)) {
      auto &s = a.f->lo.getSemantics();
      frange z = fspan(APFloat::getZero(s), APFloat::getZero(s), false);
      return of_float(a.f->none ? fnone(s, a.f->nan)
                                : frange{z.lo, z.hi, false,
                                         a.f->nan || has_inf(*a.f)});
    }
    if (a.i && b.i)
      return of_int(iarith(bo->getOpcode(), *a.i, *b.i));
    if (a.f && b.f)
      return of_float(farith(bo->getOpcode(), *a.f, *b.f,
                             i->getOperand(0) == i->getOperand(1)));
    return none;
  }
  if (i->getOpcode() == Instruction::FNeg) {
    range a = op(0);
    return a.f ? of_float(fneg(*a.f)) : none;
  }
  if (auto *cmp = llvm::dyn_cast<llvm::ICmpInst>(i)) {
    range a = op(0), b = op(1);
    if (!a.i || !b.i)
      return none;
    auto p = cmp->getPredicate();
    return truth(!a.i->icmp(llvm::CmpInst::getInversePredicate(p), *b.i),
                 !a.i->icmp(p, *b.i));
  }
  if (auto *cmp = llvm::dyn_cast<llvm::FCmpInst>(i)) {
    range a = op(0), b = op(1);
    if (!a.f || !b.f)
      return none;
    unsigned o = outcomes(*a.f, *b.f), p = cmp->getPredicate();
    // a value compared with itself is equal unless it is NaN
    if (i->getOperand(0) == i->getOperand(1))
      o = (a.f->nan ? 8 : 0) | (a.f->none ? 0 : 1);
    return truth(o & p, o & ~p & 15);
  }
  if (auto *sel = llvm::dyn_cast<llvm::SelectInst>(i)) {
    auto b = known_bool(get(c, sel->getCondition()));
    if (b)
      return get(c, *b ? sel->getTrueValue() : sel->getFalseValue());
    return join(get(c, sel->getTrueValue()), get(c, sel->getFalseValue()));
  }
  if (auto *ci = llvm::dyn_cast<llvm::CastInst>(i)) {
    range a = op(0);
    switch (ci->getOpcode()) {
    case Instruction::Trunc:
    case Instruction::ZExt:
    case Instruction::SExt:
      if (a.i)
        return of_int(a.i->castOp(ci->getOpcode(), t->getIntegerBitWidth()));
      break;
    case Instruction::FPTrunc:
    case Instruction::FPExt:
      if (a.f)
        return of_float(fconvert(*a.f, t->getFltSemantics()));
      break;
    case Instruction::SIToFP:
    case Instruction::UIToFP:
      if (a.i)
        return of_float(from_int(*a.i, ci->getOpcode() == Instruction::SIToFP,
                                 t->getFltSemantics()));
      break;
    case Instruction::FPToSI:
    case Instruction::FPToUI:
      if (a.f)
        return of_int(to_int(*a.f, ci->getOpcode() == Instruction::FPToSI,
                             t->getIntegerBitWidth()));
      break;
    default:
      break;
    }
    return none;
  }
  if (auto *fr = llvm::dyn_cast<llvm::FreezeInst>(i))
    return get(c, fr->getOperand(0));
  if (auto *call = llvm::dyn_cast<llvm::CallInst>(i)) {
    // the math below goes by the declared types
    auto n = call->getCalledFunction() ? callee_name(call) : "";
    if (call->arg_size() == 2 && none.f &&
        (n == "copysignf" || n == "copysign" || n.starts_with("llvm.copysign.") ||
         n == "system__fat_flt__attr_float__copy_sign" ||
         n == "system__fat_lflt__attr_long_float__copy_sign")) {
      range x = op(0), y = op(1);
      if (x.f && y.f)
        return of_float(copy_sign_of(*x.f, *y.f));
      return none;
    }
    if (call->arg_size() != 1 || !none.f)
      return none;
    range a = op(0);
    if (!a.f)
      return none;
    bool single = &a.f->lo.getSemantics() == &APFloat::IEEEsingle();
    if (n == "sqrtf" || n == "sqrt" || n.starts_with("llvm.sqrt."))
      return of_float(host_sqrt(*a.f));
    if (n == "fabsf" || n == "fabs" || n.starts_with("llvm.fabs."))
      return of_float(fabs_of(*a.f));
    if (single && (n == "sinf" || n == "llvm.sin.f32"))
      return of_float(trig(*a.f, true));
    if (single && (n == "cosf" || n == "llvm.cos.f32"))
      return of_float(trig(*a.f, false));
    if (single && (n == "atanf" || n == "llvm.atan.f32"))
      return of_float(atan_of(*a.f));
  }
  return none;
}

// narrow v to r in c; false when that leaves v nothing
bool analysis::narrow(path_case &c, const llvm::Value *v, const range &r,
                      std::vector<const llvm::Value *> &work, bool *changed) {
  if (changed)
    *changed = false;
  range cur = get(c, v);
  range n = meet(cur, r);
  if (empty(n))
    return false;
  if (llvm::isa<llvm::Constant>(v) || same(n, cur))
    return true;
  c.r.set(id(v), n);
  work.push_back(v);
  if (changed)
    *changed = true;
  return true;
}

// what i being in r says about its operands
bool analysis::revise(path_case &c, const Instruction *i, const range &r,
                      std::vector<const llvm::Value *> &work) {
  auto a = i->getNumOperands() > 0 ? i->getOperand(0) : nullptr;
  auto b = i->getNumOperands() > 1 ? i->getOperand(1) : nullptr;
  auto bit = [](bool x) { return of_int(ConstantRange(APInt(1, x))); };
  auto res = known_bool(r);

  if (auto *cmp = llvm::dyn_cast<llvm::ICmpInst>(i)) {
    range x = get(c, a), y = get(c, b);
    if (!res || !x.i || !y.i)
      return true;
    auto p = *res ? cmp->getPredicate() : cmp->getInversePredicate();
    return narrow(c, a, of_int(ConstantRange::makeAllowedICmpRegion(p, *y.i)), work) &&
           narrow(c, b, of_int(ConstantRange::makeAllowedICmpRegion(
                            llvm::CmpInst::getSwappedPredicate(p), *x.i)), work);
  }
  if (auto *cmp = llvm::dyn_cast<llvm::FCmpInst>(i)) {
    range x = get(c, a), y = get(c, b);
    if (!res || !x.f || !y.f)
      return true;
    unsigned s = *res ? cmp->getPredicate() : ~cmp->getPredicate() & 15;
    return narrow(c, a, of_float(fnarrow(*x.f, *y.f, s)), work) &&
           narrow(c, b, of_float(fnarrow(*y.f, *x.f, swap_outcomes(s))), work);
  }
  if (i->getType()->isIntegerTy(1) && res &&
      (i->getOpcode() == Instruction::And || i->getOpcode() == Instruction::Or ||
       i->getOpcode() == Instruction::Xor)) {
    auto x = known_bool(get(c, a)), y = known_bool(get(c, b));
    switch (i->getOpcode()) {
    case Instruction::And:
      if (*res)
        return narrow(c, a, bit(true), work) && narrow(c, b, bit(true), work);
      if (x && *x)
        return narrow(c, b, bit(false), work);
      if (y && *y)
        return narrow(c, a, bit(false), work);
      return true;
    case Instruction::Or:
      if (!*res)
        return narrow(c, a, bit(false), work) && narrow(c, b, bit(false), work);
      if (x && !*x)
        return narrow(c, b, bit(true), work);
      if (y && !*y)
        return narrow(c, a, bit(true), work);
      return true;
    default:
      if (y)
        return narrow(c, a, bit(*res != *y), work);
      if (x)
        return narrow(c, b, bit(*res != *x), work);
      return true;
    }
  }
  if (llvm::isa<llvm::ZExtInst>(i) || llvm::isa<llvm::SExtInst>(i)) {
    if (!r.i)
      return true;
    unsigned w = a->getType()->getIntegerBitWidth(), wide = r.i->getBitWidth();
    auto fits = llvm::isa<llvm::ZExtInst>(i)
                    ? ConstantRange::getNonEmpty(APInt::getZero(wide),
                                                 APInt::getOneBitSet(wide, w))
                    : ConstantRange::getNonEmpty(
                          APInt::getSignedMinValue(w).sext(wide),
                          APInt::getSignedMaxValue(w).sext(wide) + 1);
    return narrow(c, a, of_int(r.i->intersectWith(fits).truncate(w)), work);
  }
  // integer + and - wrap, so they run backwards exactly
  if ((i->getOpcode() == Instruction::Add || i->getOpcode() == Instruction::Sub) &&
      r.i) {
    range x = get(c, a), y = get(c, b);
    if (!x.i || !y.i)
      return true;
    if (i->getOpcode() == Instruction::Add)
      return narrow(c, a, of_int(r.i->sub(*y.i)), work) &&
             narrow(c, b, of_int(r.i->sub(*x.i)), work);
    return narrow(c, a, of_int(r.i->add(*y.i)), work) &&
           narrow(c, b, of_int(x.i->sub(*r.i)), work);
  }
  // Rounding is monotone and the neighbours of a float are floats, so a
  // float sum or difference that rounds into [lo, hi] was exactly between
  // the float below lo and the float above hi. From there it runs
  // backwards, rounding outwards.
  if ((i->getOpcode() == Instruction::FAdd || i->getOpcode() == Instruction::FSub) &&
      r.f && !r.f->none && !has_inf(*r.f)) {
    range x = get(c, a), y = get(c, b);
    if (!x.f || !y.f || x.f->none || y.f->none)
      return true;
    APFloat lo = r.f->lo, hi = r.f->hi;
    lo.next(true);
    hi.next(false);
    auto end = [](APFloat p, const APFloat &q, bool add, bool up) {
      auto rm = up ? APFloat::rmTowardPositive : APFloat::rmTowardNegative;
      if (add)
        p.add(q, rm);
      else
        p.subtract(q, rm);
      if (p.isNaN())
        p = APFloat::getInf(p.getSemantics(), !up);
      return p;
    };
    bool nan = r.f->nan;
    if (i->getOpcode() == Instruction::FAdd)
      return narrow(c, a, of_float(fspan(end(lo, y.f->hi, false, false),
                                         end(hi, y.f->lo, false, true), nan)), work) &&
             narrow(c, b, of_float(fspan(end(lo, x.f->hi, false, false),
                                         end(hi, x.f->lo, false, true), nan)), work);
    return narrow(c, a, of_float(fspan(end(lo, y.f->lo, true, false),
                                       end(hi, y.f->hi, true, true), nan)), work) &&
           narrow(c, b, of_float(fspan(end(x.f->lo, hi, false, false),
                                       end(x.f->hi, lo, false, true), nan)), work);
  }
  if (i->getOpcode() == Instruction::FNeg && r.f)
    return narrow(c, a, of_float(fneg(*r.f)), work);
  if (auto *sel = llvm::dyn_cast<llvm::SelectInst>(i)) {
    auto *cond = sel->getCondition();
    auto k = known_bool(get(c, cond));
    if (k)
      return narrow(c, *k ? sel->getTrueValue() : sel->getFalseValue(), r, work);
    bool t = !empty(meet(get(c, sel->getTrueValue()), r));
    bool e = !empty(meet(get(c, sel->getFalseValue()), r));
    if (!t && !e)
      return false;
    if (!t)
      return narrow(c, cond, bit(false), work);
    if (!e)
      return narrow(c, cond, bit(true), work);
    // either side can give it: try both as two cases
    if (cond->getType()->isIntegerTy(1) &&
        std::find(splits.begin(), splits.end(), sel) == splits.end())
      splits.push_back(sel);
    return true;
  }
  if (auto *phi = llvm::dyn_cast<llvm::PHINode>(i)) {
    auto it = c.from.find(phi);
    if (it == c.from.end())
      return true;
    auto &from = it->second;
    for (auto at = from.begin(); at != from.end();)
      if (empty(meet(get(c, phi->getIncomingValueForBlock(*at)), r)))
        at = from.erase(at);
      else
        ++at;
    if (from.empty())
      return false;
    if (from.size() == 1)
      return narrow(c, phi->getIncomingValueForBlock(*from.begin()), r, work);
  }
  return true;
}

// carry the narrowed values back to their operands and on to their users
bool analysis::settle(path_case &c, std::vector<const llvm::Value *> &work) {
  for (unsigned steps = 0; !work.empty(); steps++) {
    if (steps > 4000)
      return true; // stopping early only leaves ranges wider
    const llvm::Value *v = work.back();
    work.pop_back();
    if (auto *i = llvm::dyn_cast<Instruction>(v))
      if (!revise(c, i, get(c, v), work))
        return false;
    for (auto *u : v->users()) {
      auto *ui = llvm::dyn_cast<Instruction>(u);
      if (ui == nullptr || !c.r.find(id(ui)))
        continue;
      bool changed;
      range e = eval(c, ui);
      if (!narrow(c, ui, e, work, &changed))
        return false;
      // known to be narrower than its operands make it: it may narrow
      // them in turn
      if (!changed && !same(get(c, ui), e))
        work.push_back(ui);
    }
  }
  return true;
}

void analysis::constrain(path_case c, const llvm::Value *v, const range &r,
                         unsigned depth, std::vector<path_case> &out) {
  std::vector<const llvm::Value *> work;
  splits.clear();
  if (!narrow(c, v, r, work) || !settle(c, work))
    return;
  const llvm::SelectInst *split = nullptr;
  for (auto *s : splits)
    if (!known_bool(get(c, s->getCondition()))) {
      split = s;
      break;
    }
  if (split == nullptr || depth == 0) {
    out.push_back(std::move(c));
    return;
  }
  constrain(c, split->getCondition(), truth(true, false), depth - 1, out);
  constrain(std::move(c), split->getCondition(), truth(false, true), depth - 1,
            out);
}

void analysis::enter(const llvm::BasicBlock *from, const llvm::BasicBlock *to,
                     path_case c) {
  std::vector<std::pair<const llvm::PHINode *, range>> phis;
  for (auto &phi : to->phis()) {
    range r = get(c, phi.getIncomingValueForBlock(from));
    if (empty(r))
      return;
    phis.push_back({&phi, r});
  }
  for (auto &p : phis) {
    c.r.set(id(p.first), p.second);
    c.from[p.first] = {from};
    auto it = seen.find(p.first);
    if (it == seen.end())
      seen.emplace(p.first, p.second);
    else
      it->second = join(it->second, p.second);
  }
  waiting[to].push_back(std::move(c));
}

// An integer of only a few values that picks between values (a table row,
// say) is better followed one value at a time: what depends on it is then
// known exactly on each path.
const llvm::Value *analysis::few_values(const path_case &c,
                                        const Instruction &i) const {
  auto *cmp = llvm::dyn_cast<llvm::ICmpInst>(&i);
  if (cmp == nullptr || !cmp->isEquality() ||
      !llvm::isa<llvm::ConstantInt>(cmp->getOperand(1)) ||
      llvm::isa<llvm::Constant>(cmp->getOperand(0)))
    return nullptr;
  bool picks = false;
  for (auto *u : cmp->users())
    picks |= llvm::isa<llvm::SelectInst>(u);
  range r = get(c, cmp->getOperand(0));
  if (!picks || !r.i || r.i->isSingleElement() || r.i->isEmptySet() ||
      r.i->isSizeLargerThan(64))
    return nullptr;
  return cmp->getOperand(0);
}

void analysis::walk(const llvm::BasicBlock *bb,
                    llvm::BasicBlock::const_iterator from, path_case c) {
  for (auto at = from; at != bb->end(); ++at) {
    auto &i = *at;
    if (llvm::isa<llvm::PHINode>(i) || i.isTerminator())
      continue;
    if (auto *x = few_values(c, i)) {
      ConstantRange r = *get(c, x).i;
      APInt v = r.getLower();
      uint64_t n = (r.getUpper() - r.getLower()).getZExtValue();
      for (uint64_t k = 0; k < n; k++, ++v) {
        std::vector<path_case> out;
        constrain(c, x, of_int(ConstantRange(v)), 0, out);
        for (auto &o : out)
          walk(bb, at, std::move(o));
      }
      return;
    }
    if (auto *call = llvm::dyn_cast<llvm::CallInst>(&i)) {
      auto n = callee_name(call);
      if (ends_path(n))
        return;
      if (is_assume(n) && call->arg_size() == 1 &&
          call->getArgOperand(0)->getType()->isIntegerTy()) {
        // a branch whose other side cannot happen, split the same way
        unsigned w = call->getArgOperand(0)->getType()->getIntegerBitWidth();
        std::vector<path_case> out;
        constrain(std::move(c), call->getArgOperand(0),
                  of_int(ConstantRange(APInt(w, 1), APInt(w, 0))), 2, out);
        if (out.size() != 1) {
          for (auto &o : out)
            walk(bb, std::next(at), std::move(o));
          return;
        }
        c = std::move(out.front());
      }
    }
    if (i.getType()->isVoidTy())
      continue;
    range r = eval(c, &i);
    if (empty(r))
      return;
    if (!r.i && !r.f)
      continue;
    c.r.set(id(&i), r);
    auto it = seen.find(&i);
    if (it == seen.end())
      seen.emplace(&i, r);
    else
      it->second = join(it->second, r);
  }

  auto *t = const_cast<llvm::Instruction *>(bb->getTerminator());
  auto *br = llvm::dyn_cast<llvm::BranchInst>(t);
  if (br && br->isConditional()) {
    range cr = get(c, br->getCondition());
    for (unsigned side : {0u, 1u}) {
      bool val = side == 0;
      if (cr.i && !cr.i->contains(APInt(1, val)))
        continue;
      std::vector<path_case> out;
      constrain(c, br->getCondition(), truth(val, !val), 2, out);
      if (!out.empty())
        taken[br] |= 1u << side;
      for (auto &o : out)
        enter(bb, br->getSuccessor(side), std::move(o));
    }
    return;
  }
  std::set<const llvm::BasicBlock *> next(succ_begin(bb), succ_end(bb));
  for (auto *s : next)
    enter(bb, s, c);
}

// Cases that agree on every value still used from here on are one case.
// Past most_cases, cases that agree on the integers still used are merged,
// and then any, one into another.
std::vector<path_case> analysis::merge(const llvm::BasicBlock *bb,
                                       std::vector<path_case> in) {
  if (in.size() <= 1)
    return in;
  auto lit = live_at.find(bb);
  if (lit == live_at.end()) {
    unsigned at = order[bb];
    std::vector<const llvm::Value *> v;
    for (auto &l : life)
      if (l.second.first < at && l.second.second >= at)
        v.push_back(l.first);
    for (auto &phi : bb->phis())
      v.push_back(&phi);
    lit = live_at.emplace(bb, std::move(v)).first;
  }
  const auto &live = lit->second;

  auto key = [&](const path_case &c, bool ints) {
    llvm::hash_code h = 0;
    for (auto *v : live) {
      range r = get(c, v);
      if (r.i)
        h = llvm::hash_combine(h, r.i->getLower(), r.i->getUpper());
      if (r.f && !ints)
        h = llvm::hash_combine(h, r.f->none, r.f->nan,
                               r.f->lo.bitcastToAPInt(), r.f->hi.bitcastToAPInt());
    }
    return (size_t)h;
  };
  // A range only one side has must go: a later narrowing would check it
  // again on the other side's paths too, which never made that value.
  auto absorb = [&](path_case &x, const path_case &y) {
    x.r.join_from(y.r);
    for (auto &o : y.from)
      x.from[o.first].insert(o.second.begin(), o.second.end());
  };
  auto group = [&](std::vector<path_case> cs, bool ints, bool check) {
    std::map<size_t, std::vector<size_t>> slots;
    std::vector<path_case> out;
    for (auto &c : cs) {
      auto &slot = slots[key(c, ints)];
      bool done = false;
      for (size_t k : slot) {
        bool alike = true;
        for (auto *v : live)
          if (check && !(alike = same(get(out[k], v), get(c, v))))
            break;
        if (alike) {
          absorb(out[k], c);
          done = true;
          break;
        }
      }
      if (!done) {
        slot.push_back(out.size());
        out.push_back(std::move(c));
      }
    }
    return out;
  };

  auto out = group(std::move(in), false, true);
  if (out.size() > most_cases)
    out = group(std::move(out), true, false);
  while (out.size() > most_cases) {
    absorb(out[out.size() - 1 - most_cases], out.back());
    out.pop_back();
  }
  return out;
}

bool analysis::run() {
  llvm::ReversePostOrderTraversal<llvm::Function *> rpo(&f);
  unsigned k = 0;
  for (auto *bb : rpo)
    order[bb] = k++;
  for (auto *bb : rpo)
    for (auto *s : successors(bb))
      if (order.at(s) <= order.at(bb))
        return false; // a loop is left: the walk would miss its paths
  for (auto *bb : rpo)
    for (auto &i : *bb)
      seq[&i] = seq.size() + 1;
  find_cells();

  auto note_uses = [&](const llvm::Value *v, unsigned def) {
    unsigned last = def;
    for (auto &u : v->uses()) {
      auto *ui = llvm::cast<Instruction>(u.getUser());
      const llvm::BasicBlock *at = ui->getParent();
      if (auto *phi = llvm::dyn_cast<llvm::PHINode>(ui))
        at = phi->getIncomingBlock(u);
      auto o = order.find(at);
      if (o != order.end())
        last = std::max(last, o->second);
    }
    life[v] = {def, last};
  };
  for (auto &a : f.args())
    note_uses(&a, 0);
  for (auto *bb : rpo)
    for (auto &i : *bb)
      if (!i.getType()->isVoidTy())
        note_uses(&i, order[bb]);

  waiting[&f.getEntryBlock()].push_back(path_case{});
  for (auto *bb : rpo) {
    auto in = std::move(waiting[bb]);
    waiting.erase(bb);
    for (auto &c : merge(bb, std::move(in)))
      walk(bb, bb->begin(), std::move(c));
  }
  return true;
}

void analysis::apply(unsigned &branches, unsigned &values) {
  for (auto &s : seen) {
    auto *i = const_cast<Instruction *>(s.first);
    auto &r = s.second;
    if (i->use_empty())
      continue;
    llvm::Constant *k = nullptr;
    if (r.i && r.i->isSingleElement())
      k = llvm::ConstantInt::get(i->getType(), *r.i->getSingleElement());
    // a zero could be either sign, so only other numbers
    else if (r.f && !r.f->none && !r.f->nan && r.f->lo.bitwiseIsEqual(r.f->hi) &&
             !r.f->lo.isZero())
      k = llvm::ConstantFP::get(i->getType(), r.f->lo);
    if (k != nullptr) {
      i->replaceAllUsesWith(k);
      values++;
    }
  }
  for (auto &t : taken) {
    if (t.second == 3)
      continue;
    auto *br = t.first;
    if (!llvm::isa<llvm::Constant>(br->getCondition()))
      br->setCondition(llvm::ConstantInt::getBool(f.getContext(), t.second == 1));
    llvm::ConstantFoldTerminator(br->getParent());
    branches++;
  }
  llvm::removeUnreachableBlocks(f);
  for (auto &bb : f)
    llvm::SimplifyInstructionsInBlock(&bb);
}

unsigned checks_in(llvm::Function &f) {
  unsigned n = 0;
  for (auto &bb : f)
    for (auto &i : bb)
      if (auto *c = llvm::dyn_cast<llvm::CallInst>(&i))
        n += ends_path(callee_name(c)) && callee_name(c) != "abort" &&
             callee_name(c) != "exit" && callee_name(c) != "_exit";
  return n;
}

} // namespace

void decide_by_ranges(llvm::Module &m, const std::string &entry_name) {
  llvm::Function *f = m.getFunction(entry_name);
  if (f == nullptr || f->isDeclaration())
    return;
  unsigned before = checks_in(*f), branches = 0, values = 0;
  analysis a(*f);
  if (!a.run()) {
    std::cerr << "ada_prep: ranges: the entry still has a loop, run unroll "
                 "first; nothing changed\n";
    return;
  }
  a.apply(branches, values);
  std::cerr << "ada_prep: ranges: " << branches << " branches and " << values
            << " values decided, " << before - checks_in(*f) << " of " << before
            << " failure calls gone\n";
}
