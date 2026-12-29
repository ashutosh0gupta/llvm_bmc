#ifndef ADA_PREP_PASSES_H
#define ADA_PREP_PASSES_H

#include "llvm/IR/Module.h"

#include <string>
#include <vector>

struct pass_settings {
  // the program is checked with llvmbmc -n, so a read outside an array has
  // to stay a failure
  bool bounds_check = false;
  // the same as llvmbmc's -u, --unroll-budget and --unwind-assertions
  unsigned unroll_count = 1;
  uint64_t unroll_budget = 30000;
  bool unwind_assertions = true;
};

pass_settings &settings();

std::vector<std::string> pass_names();
bool is_pass_name(const std::string &name);
void run_pass(const std::string &name, llvm::Module &m,
              const std::string &entry);

// ranges.cpp
void decide_by_ranges(llvm::Module &m, const std::string &entry);

#endif
