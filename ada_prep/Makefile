# the Arch path where it is there, else the llvm-config on PATH (a conda env)
LLVM_CONFIG ?= $(firstword $(wildcard /usr/lib/llvm20/bin/llvm-config) llvm-config)
CXXFLAGS = $(shell $(LLVM_CONFIG) --cxxflags) -O1 -g -Wall
LDLIBS = $(shell $(LLVM_CONFIG) --ldflags --libs)

SRCS = ada_prep.cpp passes.cpp ranges.cpp

ada_prep: $(SRCS) passes.h
	$(CXX) $(CXXFLAGS) $(SRCS) -o $@ $(LDLIBS)

clean:
	rm -f ada_prep

.PHONY: clean
