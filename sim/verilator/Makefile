TOP      := rv32im_top
RTL_DIR  := ../../EdgeRV32_SoC.srcs/sources_1/new
TB_CPP   := sim_main.cpp
OBJ_DIR  := obj_dir
WAVE     := waveform.vcd

SRCS := \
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

.PHONY: all lint sim wave clean

all: sim

lint:
	verilator --lint-only -Wall --Wno-fatal --timing -I$(RTL_DIR) $(SRCS)

sim:
	verilator --cc --exe --build -j 0 --trace -Wall --Wno-fatal \
		-I$(RTL_DIR) --top-module $(TOP) $(SRCS) $(TB_CPP)
	./$(OBJ_DIR)/V$(TOP)

wave:
	gtkwave $(WAVE) &

clean:
	rm -rf $(OBJ_DIR) $(WAVE)
