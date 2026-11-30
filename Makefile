# -------------------------
# User-configurable section
# -------------------------

DESIGN      ?= packetlink_soc_top
TB_TOP      ?= tb_$(DESIGN)
EXEC        ?= $(DESIGN)_sim

SRC_DIR     ?= src
TB_DIR      ?= verify
RUN_DIR     ?= runs
RUN_TAG     ?= final_run

SRC         ?= $(wildcard $(SRC_DIR)/*.v) \
               $(wildcard ../serdes/src/*.v) \
               $(wildcard ../uart/src/*.v)
TB          ?= $(TB_DIR)/$(TB_TOP).v

# Gate-level netlist path
NL          ?= $(RUN_DIR)/$(RUN_TAG)/final/pnl/$(DESIGN).pnl.v
MACRO_PNL   ?= ../serdes/runs/serdes_final_run/final/pnl/serdes_top.pnl.v \
               ../uart/runs/area_2_holdfixes/final/pnl/uart_top.pnl.v

# Waveform file
VCD         ?= $(TB_DIR)/$(TB_TOP).vcd

# Sky130 library paths
PDK_ROOT    ?= /home/joshi469/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A
STD_CELL    ?= sky130_fd_sc_hd

SKY130_LIB_V  ?= $(PDK_ROOT)/libs.ref/$(STD_CELL)/verilog/$(STD_CELL).v
SKY130_PRIM_V ?= $(PDK_ROOT)/libs.ref/$(STD_CELL)/verilog/primitives.v

IVERILOG_FLAGS  ?= -g2012 -Wall
VERILATOR_FLAGS ?= --binary -j 0 -Wall --trace --timing --timescale 1ns/1ps

# Gate-level simulation defines
GL_DEFINES ?= -DUNIT_DELAY=\#1 -DUSE_POWER_PINS -DFUNCTIONAL -DGATE_LEVEL_SIM

# -------------------------
# Targets
# -------------------------

.PHONY: help sim netsim pnlsim verisim waves clean print

help:
	@echo "Available commands:"
	@echo "  make sim        - RTL simulation using Icarus Verilog"
	@echo "  make netsim     - Powered netlist simulation using Icarus Verilog"
	@echo "  make pnlsim     - Alias for make netsim"
	@echo "  make verisim    - RTL simulation using Verilator"
	@echo "  make waves      - Open waveform using GTKWave"
	@echo "  make clean      - Remove simulation outputs"
	@echo "  make print      - Print current Makefile variables"
	@echo ""
	@echo "Common overrides:"
	@echo "  make sim DESIGN=mydesign_top TB_TOP=tb_mydesign_top"
	@echo "  make sim SRC='src/mydesign_a.v src/mydesign_b.v' TB=verify/my_tb.v"
	@echo "  make netsim NL=runs/run_tag/final/pnl/my_design.pnl.v"
	@echo "  make pnlsim RUN_TAG=final_run"

sim: $(SRC) $(TB)
	iverilog $(IVERILOG_FLAGS) -o sim.out $(TB) $(SRC)
	vvp sim.out

netsim: $(NL) $(MACRO_PNL) $(TB) $(SKY130_LIB_V) $(SKY130_PRIM_V)
	iverilog $(IVERILOG_FLAGS) -o netsim.out $(GL_DEFINES) $(SKY130_PRIM_V) $(SKY130_LIB_V) $(TB) $(NL) $(MACRO_PNL)
	vvp netsim.out

pnlsim: netsim

verisim: $(SRC) $(TB)
	verilator $(VERILATOR_FLAGS) -o $(EXEC) --top-module $(TB_TOP) $(TB) $(SRC)
	./obj_dir/$(EXEC)

waves:
	gtkwave $(VCD) &

print:
	@echo "DESIGN        = $(DESIGN)"
	@echo "TB_TOP        = $(TB_TOP)"
	@echo "SRC           = $(SRC)"
	@echo "TB            = $(TB)"
	@echo "NL            = $(NL)"
	@echo "MACRO_PNL     = $(MACRO_PNL)"
	@echo "VCD           = $(VCD)"
	@echo "PDK_ROOT      = $(PDK_ROOT)"
	@echo "STD_CELL      = $(STD_CELL)"
	@echo "SKY130_LIB_V  = $(SKY130_LIB_V)"
	@echo "SKY130_PRIM_V = $(SKY130_PRIM_V)"

clean:
	rm -rf sim.out netsim.out obj_dir/ *.vcd $(VCD)
