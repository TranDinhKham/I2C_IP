# ============================================================================
# I2C master IP - simulation / lint / synthesis entry points
#   make lint                      Verilator -Wall on rtl/
#   make unit                      unit tests of every module (Icarus)
#   make sim TEST=<name> [SIM=verilator|icarus] [PLUSARGS="+SEED=3 +VCD"]
#   make regress [SIM=verilator|icarus]   T01..T19 (default: both simulators)
#   make cov                       merged Verilator coverage -> out/coverage_report.txt
#   make syn                       Yosys synthesis (../syn/run_syn.sh)
#   make gate                      post-synthesis netlist regression (Icarus)
#   make clean
# Tools: OSS CAD Suite in ../../tools/oss-cad-suite (override with OSS=...),
#        MSYS2 g++/make for Verilator builds (override with MSYS=...).
# Run from Git Bash / MSYS2 shell:  make -C sim regress
# ============================================================================
SHELL := bash
SIM   ?= verilator
TEST  ?= t03_write_1byte
JOBS  ?= 6
export PLUSARGS

.PHONY: all lint unit sim regress regress_verilator regress_icarus cov syn gate clean

all: lint unit regress cov

lint:
	./run_lint.sh

unit:
	./run_unit.sh

sim:
ifeq ($(SIM),icarus)
	./run_icarus.sh -j 1 $(TEST)
else
	./run_verilator.sh -j 1 $(TEST)
endif

regress: regress_verilator regress_icarus

regress_verilator:
	./run_verilator.sh -j $(JOBS)

regress_icarus:
	./run_icarus.sh -j $(JOBS)

cov:
	python cov_report.py out/verilator/coverage_merged.dat out/coverage_report.txt
	@cat out/coverage_report.txt | head -60

syn:
	../syn/run_syn.sh

gate: syn
	./run_icarus.sh -g -j $(JOBS)

clean:
	rm -rf out
