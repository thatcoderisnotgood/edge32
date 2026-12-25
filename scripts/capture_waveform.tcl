# Source in an elaborated tb_rv32im_top XSim session before running.
open_vcd rv32im_smoke.vcd
foreach signal {
    /tb_rv32im_top/clk
    /tb_rv32im_top/rst_n
    /tb_rv32im_top/pc_out
    /tb_rv32im_top/instr_out
    /tb_rv32im_top/muldiv_busy
    /tb_rv32im_top/dut/md_start
    /tb_rv32im_top/dut/md_done
    /tb_rv32im_top/dut/md_wb_valid
    /tb_rv32im_top/dut/u_muldiv/state
} {
    log_vcd [get_objects $signal]
}
run all
close_vcd
