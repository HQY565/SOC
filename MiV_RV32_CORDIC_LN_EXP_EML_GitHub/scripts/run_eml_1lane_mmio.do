# From ModelSim: do scripts/run_eml_1lane_mmio.do
catch {quit -sim}
set root [file normalize [file join [file dirname [info script]] ..]]
catch {vlib cordicemlseriallib}
vmap cordicemlseriallib cordicemlseriallib
vlog -sv -work cordicemlseriallib "$root/rtl/eml_serial/cordic_ln_single.sv" "$root/rtl/eml_serial/cordic_exp_single.sv" "$root/rtl/eml_serial/cordic_eml_serial_10in.sv" "$root/rtl/eml_serial/cordic_eml_serial_10in_mmio.sv" "$root/sim/eml/tb_cordic_eml_serial_10in_mmio.sv"
vsim cordicemlseriallib.tb_cordic_eml_serial_10in_mmio
run 20 us
