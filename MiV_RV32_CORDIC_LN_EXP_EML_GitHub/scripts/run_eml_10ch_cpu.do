# NOTE: requires vendor Mi-V CPU RTL/packages already compiled into presynth.
catch {quit -sim}
set root [file normalize [file join [file dirname [info script]] ..]]
catch {vlib cordicemllib}
vmap cordicemllib cordicemllib
vlog -sv -work cordicemllib "$root/rtl/ln/cordic_ln_parallel_10ch.sv" "$root/rtl/exp/cordic_exp_parallel_10ch.sv" "$root/rtl/eml/cordic_eml_parallel_10ch.sv" "$root/rtl/eml/cordic_eml_parallel_10ch_mmio.sv"
vlog -sv -work presynth "$root/sim/eml_cpu/tb_miv_cpu_eml10_mmio.sv"
vsim -L presynth -L cordicemllib presynth.tb_miv_cpu_eml10_mmio
run 100 us
