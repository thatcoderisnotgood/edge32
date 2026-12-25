# Run from any directory with Vivado in batch mode.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root build vivado]
if {[file exists [file join $out EdgeRV32_SoC.xpr]]} {
    error "Project already exists at $out. Open it or choose a fresh build directory."
}
create_project EdgeRV32_SoC $out -part xc7a12ticsg325-1L
set rtl [file join $root EdgeRV32_SoC.srcs sources_1 new]
set sim [file join $root EdgeRV32_SoC.srcs sim_1 new]
add_files -norecurse [glob -directory $rtl *.v *.sv]
set hex [file join $sim rv32im_smoke.hex]
add_files -norecurse $hex
set_property file_type {Memory Initialization Files} [get_files $hex]
add_files -fileset constrs_1 -norecurse [file join $root EdgeRV32_SoC.srcs constrs_1 new rv32im_top.xdc]
add_files -fileset sim_1 -norecurse [glob -directory $sim tb_*]
set_property top rv32im_top [get_filesets sources_1]
set_property top tb_rv32im_top [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
close_project
