// ada_prep: compile an Ada program with gnat-llvm, link it into one module
// the way llvmbmc's ada2ir does, run the passes asked for and write one .ll
// that llvmbmc can take instead of the .adb.

#include "llvm/IR/LLVMContext.h"
#include "llvm/IR/Module.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/Verifier.h"
#include "llvm/IRReader/IRReader.h"
#include "llvm/Linker/Linker.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/Path.h"
#include "llvm/Support/SourceMgr.h"
#include "llvm/Support/raw_ostream.h"

#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <memory>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include "passes.h"

static std::string gnat_bin =
    "/home/dohil/iitb/mtp/part1/gnat-llvm/llvm-interface/bin";

struct prep_options {
  std::vector<std::string> inputs;
  std::vector<std::string> dirs;
  std::vector<std::string> passes;
  std::string out;
  std::string work;
  std::string entry;
  bool runtime_checks = false;
};

[[noreturn]] static void fail(const std::string &msg) {
  std::cerr << "ada_prep: " << msg << "\n";
  exit(1);
}

static std::string gnat_tool(const char *name) {
  const char *b = getenv("GNAT_LLVM_BIN");
  return std::string(b ? b : gnat_bin.c_str()) + "/" + name;
}

static std::string stem(const std::string &p) {
  return llvm::sys::path::stem(p).str();
}

static std::string compile(const prep_options &o, const std::string &src,
                           bool runtime_unit) {
  std::string out = o.work + "/" + stem(src) + ".ll";
  std::ostringstream cmd;
  cmd << gnat_tool("llvm-gcc") << " -S -emit-llvm -gnata -c";
  if (!o.runtime_checks)
    cmd << " -gnatp";
  if (runtime_unit)
    cmd << " -gnatg";
  for (auto &d : o.dirs)
    cmd << " -I" << d;
  cmd << " " << src << " -o " << out;
  if (system(cmd.str().c_str()) != 0)
    fail("gnat-llvm failed on " + src);
  return out;
}

static std::vector<std::pair<std::string, std::string>>
ali_dependencies(const std::string &ali) {
  std::vector<std::pair<std::string, std::string>> deps;
  std::ifstream f(ali);
  std::string line;
  while (std::getline(f, line)) {
    if (line.compare(0, 2, "W ") != 0 && line.compare(0, 2, "Z ") != 0)
      continue;
    std::istringstream ls(line.substr(2));
    std::string unit, src, ali_name;
    if (!(ls >> unit >> src >> ali_name))
      continue;
    deps.emplace_back(unit, src);
  }
  return deps;
}

static std::string unit_symbol_prefix(std::string unit) {
  auto pc = unit.find('%');
  if (pc != std::string::npos)
    unit.resize(pc);
  std::string out;
  for (char c : unit) {
    if (c == '.')
      out += "__";
    else
      out += (char)std::tolower((unsigned char)c);
  }
  return out + "__";
}

static std::vector<std::string> rts_source_dirs() {
  std::vector<std::string> dirs;
  std::string cmd = gnat_tool("llvm-gnatls") + " -v 2>/dev/null";
  FILE *p = popen(cmd.c_str(), "r");
  if (p == nullptr)
    return dirs;
  char buf[1024];
  bool in_sources = false;
  while (fgets(buf, sizeof buf, p) != nullptr) {
    std::string l(buf);
    while (!l.empty() && (l.back() == '\n' || l.back() == '\r'))
      l.pop_back();
    if (l.find("Source Search Path") != std::string::npos) {
      in_sources = true;
      continue;
    }
    if (!in_sources)
      continue;
    if (l.find("Search Path") != std::string::npos)
      break;
    auto a = l.find_first_not_of(" \t");
    if (a == std::string::npos)
      continue;
    std::string d = l.substr(a);
    if (d != "<Current_Directory>")
      dirs.push_back(d);
  }
  pclose(p);
  return dirs;
}

static bool find_source(const std::string &name,
                        const std::vector<std::string> &dirs,
                        std::string &path) {
  for (auto &d : dirs) {
    std::string p = d + "/" + name;
    if (llvm::sys::fs::exists(p)) {
      path = p;
      return true;
    }
  }
  return false;
}

// the calls llvmbmc translates by name, so their bodies are not needed
static bool is_modelled_call(llvm::StringRef n) {
  static const char *libm[] = {"sin",  "cos",  "tan",  "asin", "acos", "exp",
                               "log",  "sinh", "cosh", "tanh", "pow"};
  if (n == "fabs" || n == "fabsf" || n == "fabsl")
    return true;
  if (n == "copysign" || n == "copysignf" || n == "copysignl" ||
      n == "system__fat_flt__attr_float__copy_sign" ||
      n == "system__fat_lflt__attr_long_float__copy_sign" ||
      n == "system__fat_llf__attr_long_long_float__copy_sign")
    return true;
  if (n == "sqrt" || n == "sqrtf" || n == "sqrtl" ||
      (n.starts_with("ada__numerics__") && n.ends_with("__sqrt")))
    return true;
  if (n == "atan" || n == "atanf" || n == "atanl" ||
      n == "ada__numerics__aux_short_float__atan" ||
      n == "ada__numerics__aux_float__atan" ||
      n == "ada__numerics__aux_long_float__atan" ||
      n == "ada__numerics__aux_long_long_float__atan")
    return true;
  if (n.starts_with("__gnat") || n == "system__assertions__raise_assert_failure")
    return true;
  llvm::StringRef b = n;
  if (b.ends_with("f") || b.ends_with("l"))
    b = b.drop_back();
  for (auto m : libm)
    if (b == m)
      return true;
  return false;
}

// llvmbmc takes a float parameter of an Ada entry to be finite, a value of
// its subtype, but only when it reads the .adb. The .ll written here has to
// say so itself or the two would check different programs.
static void assume_finite_float_params(llvm::Function &f) {
  llvm::IRBuilder<> b(&*f.getEntryBlock().getFirstInsertionPt());
  auto *m = f.getParent();
  for (auto &a : f.args()) {
    auto *ty = a.getType();
    if (!ty->isFloatingPointTy())
      continue;
    auto big = llvm::APFloat::getLargest(ty->getFltSemantics());
    auto *lo = llvm::ConstantFP::get(ty, -big);
    auto *hi = llvm::ConstantFP::get(ty, big);
    auto *ok = b.CreateAnd(b.CreateFCmpOGE(&a, lo), b.CreateFCmpOLE(&a, hi));
    auto assume = m->getOrInsertFunction("__VERIFIER_assume", b.getVoidTy(),
                                         b.getInt32Ty());
    b.CreateCall(assume, {b.CreateZExt(ok, b.getInt32Ty())});
  }
}

static bool is_elab(llvm::StringRef name) {
  return name.ends_with("___elabs") || name.ends_with("___elabb");
}

static bool elab_only_registers_exceptions(const llvm::Function &f) {
  for (auto &bb : f)
    for (auto &i : bb) {
      if (llvm::isa<llvm::ReturnInst>(&i))
        continue;
      auto call = llvm::dyn_cast<llvm::CallInst>(&i);
      auto callee = call ? call->getCalledFunction() : nullptr;
      if (callee == nullptr ||
          callee->getName() != "system__exception_table__register_exception")
        return false;
    }
  return true;
}

static std::unique_ptr<llvm::Module> link_program(const prep_options &o,
                                                  llvm::LLVMContext &ctx) {
  std::unique_ptr<llvm::Module> module;
  std::set<std::string> linked;
  std::vector<std::pair<std::string, std::string>> deps;
  std::vector<std::string> dirs = o.dirs;

  auto compile_and_link = [&](const std::string &src, bool runtime_unit) {
    std::string ll = compile(o, src, runtime_unit);
    linked.insert(llvm::sys::path::filename(src).str());
    llvm::SMDiagnostic err;
    auto unit = llvm::parseIRFile(ll, err, ctx);
    if (unit == nullptr) {
      err.print("ada_prep", llvm::errs());
      fail("cannot read " + ll);
    }
    if (module == nullptr)
      module = std::move(unit);
    else if (llvm::Linker::linkModules(*module, std::move(unit)))
      fail("failed to link " + src + " with the units before it");
    for (auto &d : ali_dependencies(o.work + "/" + stem(src) + ".ali"))
      deps.push_back(d);
  };

  for (auto &src : o.inputs)
    compile_and_link(src, false);

  std::vector<std::string> rts;
  bool asked_rts = false;
  for (bool progress = true; progress;) {
    progress = false;
    std::vector<std::string> missing;
    for (auto &f : *module) {
      if (!f.isDeclaration() || f.isIntrinsic() || is_modelled_call(f.getName()))
        continue;
      for (auto u : f.users()) {
        auto use = llvm::dyn_cast<llvm::Instruction>(u);
        if (use == nullptr || is_elab(use->getFunction()->getName()))
          continue;
        missing.push_back(f.getName().str());
        break;
      }
    }

    unsigned take = deps.size();
    for (auto &m : missing) {
      unsigned best = deps.size();
      size_t best_len = 0;
      for (unsigned i = 0; i < deps.size(); i++) {
        if (deps[i].second.empty())
          continue;
        std::string prefix = unit_symbol_prefix(deps[i].first);
        if (m.compare(0, prefix.size(), prefix) != 0)
          continue;
        if (prefix.size() > best_len) {
          best = i;
          best_len = prefix.size();
        }
      }
      if (best != deps.size() && !linked.count(deps[best].second)) {
        take = best;
        break;
      }
    }
    if (take == deps.size())
      break;

    std::string path;
    bool runtime_unit = false;
    if (!find_source(deps[take].second, dirs, path)) {
      if (!asked_rts) {
        rts = rts_source_dirs();
        asked_rts = true;
      }
      if (!find_source(deps[take].second, rts, path)) {
        linked.insert(deps[take].second);
        progress = true;
        continue;
      }
      runtime_unit = true;
    }
    std::cerr << "ada_prep: taking " << deps[take].first << " from " << path
              << "\n";
    compile_and_link(path, runtime_unit);
    progress = true;
  }

  for (auto &f : *module) {
    if (f.isDeclaration() || !is_elab(f.getName()) ||
        elab_only_registers_exceptions(f))
      continue;
    fail(f.getName().str() +
         " sets up package level state before the main unit runs, and "
         "nothing here calls it");
  }
  return module;
}

static void usage() {
  std::cerr
      << "usage: ada_prep [-I dir]... [-f entry] [-p pass]... [--work dir]\n"
         "                [--ada-runtime-checks] [--bounds-check] [-u n]\n"
         "                [--unroll-budget n] [--unwind-assertions true|false]\n"
         "                -o out.ll main.adb [more.adb]\n"
         "--bounds-check: the result is for llvmbmc -n, keep reads outside an\n"
         "array failing\n"
         "-u, --unroll-budget, --unwind-assertions: as for llvmbmc; give the\n"
         "same -u to both\n"
         "passes:\n";
  for (auto &p : pass_names())
    std::cerr << "  " << p << "\n";
  exit(2);
}

int main(int argc, char **argv) {
  prep_options o;
  for (int i = 1; i < argc; i++) {
    std::string a = argv[i];
    auto next = [&]() -> std::string {
      if (i + 1 >= argc)
        usage();
      return argv[++i];
    };
    if (a == "-I")
      o.dirs.push_back(next());
    else if (a.compare(0, 2, "-I") == 0 && a.size() > 2)
      o.dirs.push_back(a.substr(2));
    else if (a == "-o")
      o.out = next();
    else if (a == "-f")
      o.entry = next();
    else if (a == "-p")
      o.passes.push_back(next());
    else if (a == "--work")
      o.work = next();
    else if (a == "--bounds-check")
      settings().bounds_check = true;
    else if (a == "-u" || a == "--unwind")
      settings().unroll_count = std::stoul(next());
    else if (a == "--unroll-budget")
      settings().unroll_budget = std::stoull(next());
    else if (a == "--unwind-assertions")
      settings().unwind_assertions = next() != "false";
    else if (a == "--ada-runtime-checks")
      o.runtime_checks = true;
    else if (a == "-h" || a == "--help" || a[0] == '-')
      usage();
    else
      o.inputs.push_back(a);
  }
  if (o.inputs.empty() || o.out.empty())
    usage();
  for (auto &p : o.passes)
    if (!is_pass_name(p))
      fail("no pass called " + p);

  for (auto &src : o.inputs) {
    llvm::SmallString<256> abs(src);
    if (!llvm::sys::fs::exists(abs))
      fail("no such file " + src);
    if (llvm::sys::fs::make_absolute(abs))
      fail("cannot find the full path of " + src);
    src = abs.str().str();
    auto parent = llvm::sys::path::parent_path(src).str();
    o.dirs.push_back(parent.empty() ? "." : parent);
  }
  if (o.work.empty())
    o.work = o.out + ".units";
  if (llvm::sys::fs::create_directories(o.work))
    fail("cannot make " + o.work);
  if (o.entry.empty())
    o.entry = "_ada_" + llvm::StringRef(stem(o.inputs[0])).lower();

  llvm::LLVMContext ctx;
  auto module = link_program(o, ctx);
  auto *entry = module->getFunction(o.entry);
  if (entry == nullptr)
    fail("no function " + o.entry + " in the program");
  assume_finite_float_params(*entry);

  for (auto &p : o.passes)
    run_pass(p, *module, o.entry);

  if (llvm::verifyModule(*module, &llvm::errs()))
    fail("the module is broken after the passes");
  std::error_code ec;
  llvm::raw_fd_ostream os(o.out, ec);
  if (ec)
    fail("cannot write " + o.out + ": " + ec.message());
  module->print(os, nullptr);
  return 0;
}
