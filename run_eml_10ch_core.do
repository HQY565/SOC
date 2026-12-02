# From ModelSim: do scripts/run_eml_10ch_core.do
catch {quit -sim}
set root [file normalize [file join [file dirname [info script]] ..]]
catch {vlib cordicemllib}
vmap cordicemllib cordicemllib
vlog -sv -work cordicemllib "$root/rtl/ln/cordic_ln_parallel_10ch.sv" "$root/rtl/exp/cordic_exp_parallel_10ch.sv" "$root/rtl/eml/cordic_eml_parallel_10ch.sv" "$root/sim/eml/tb_cordic_eml_parallel_10ch.sv"
vsim cordicemllib.tb_cordic_eml_parallel_10ch
run 2000 ns
