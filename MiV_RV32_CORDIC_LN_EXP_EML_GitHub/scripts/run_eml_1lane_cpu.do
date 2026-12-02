# NOTE: requires vendor Mi-V CPU RTL/packages already compiled into presynth.
catch {quit -sim}
set root [file normalize [file join [file dirname [info script]] ..]]
catch {vlib cordicemlseriallib}
vmap cordicemlseriallib cordicemlseriallib
vlog -sv -work cordicemlseriallib "$root/rtl/eml_serial/cordic_ln_single.sv" "$root/rtl/eml_serial/cordic_exp_single.sv" "$root/rtl/eml_serial/cordic_eml_serial_10in.sv" "$root/rtl/eml_serial/cordic_eml_serial_10in_mmio.sv"
vlog -sv -work presynth "$root/sim/eml_cpu/tb_miv_cpu_eml1_perf.sv"
vsim -L presynth -L cordicemlseriallib presynth.tb_miv_cpu_eml1_perf
run 100 us
