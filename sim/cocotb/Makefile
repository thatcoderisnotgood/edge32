SIM ?= verilator
TOPLEVEL_LANG ?= verilog

RTL_DIR := $(CURDIR)/../../EdgeRV32_SoC.srcs/sources_1/new

VERILOG_SOURCES := \
	$(RTL_DIR)/rv32i_pipe_pkg.sv \
	$(RTL_DIR)/rv32im_pkg.sv \
	$(RTL_DIR)/alu.v \
	$(RTL_DIR)/imm_gen.v \
	$(RTL_DIR)/regfile.v \
	$(RTL_DIR)/branch_unit.sv \
	$(RTL_DIR)/control_unit.sv \
	$(RTL_DIR)/hazard_unit.sv \
	$(RTL_DIR)/pc_unit.sv \
	$(RTL_DIR)/instr_mem.sv \
	$(RTL_DIR)/lsu_data_mem.sv \
	$(RTL_DIR)/muldiv_unit.sv \
	$(RTL_DIR)/rv32i_pipeline.sv \
	$(RTL_DIR)/rv32im_top.sv

TOPLEVEL := rv32im_top
MODULE   := test_rv32im

EXTRA_ARGS += -Wall --Wno-fatal -I$(RTL_DIR)

include $(shell cocotb-config --makefiles)/Makefile.sim
