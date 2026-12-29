# ModelSim script. From the ModelSim prompt, inside the sim folder:
#   do run.do                       (runs full_test)
#   do run.do p2_memory_loaduse     (runs another program from ../programs)
if {$argc >= 1} { set prog $1 } else { set prog full_test }

vlib work
vlog -sv ../rtl/riscv_pkg.sv ../rtl/alu.sv ../rtl/imm_gen.sv ../rtl/reg_file.sv \
         ../rtl/instr_mem.sv ../rtl/data_mem.sv ../rtl/control_unit.sv \
         ../rtl/branch_unit.sv ../rtl/forwarding_unit.sv ../rtl/hazard_unit.sv \
         ../rtl/if_id_reg.sv ../rtl/id_ex_reg.sv ../rtl/ex_mem_reg.sv ../rtl/mem_wb_reg.sv \
         ../rtl/riscv_pipeline.sv tb_riscv_pipeline.sv

vsim -voptargs=+acc -GPROG=$prog work.tb_riscv_pipeline

# Waveform for the report: clock, PC per stage, hazard signals, write-back
add wave -divider "Clock / reset"
add wave sim:/tb_riscv_pipeline/dut/clk sim:/tb_riscv_pipeline/dut/reset
add wave -divider "Pipeline"
add wave -hex sim:/tb_riscv_pipeline/dut/pcF sim:/tb_riscv_pipeline/dut/instrD sim:/tb_riscv_pipeline/dut/pcE
add wave -hex sim:/tb_riscv_pipeline/dut/alu_resultE sim:/tb_riscv_pipeline/dut/alu_resultM
add wave -divider "Hazards"
add wave sim:/tb_riscv_pipeline/dut/stallF sim:/tb_riscv_pipeline/dut/flushD sim:/tb_riscv_pipeline/dut/flushE
add wave sim:/tb_riscv_pipeline/dut/forwardAE sim:/tb_riscv_pipeline/dut/forwardBE sim:/tb_riscv_pipeline/dut/pc_srcE
add wave -divider "Write back"
add wave sim:/tb_riscv_pipeline/dut/reg_writeW -unsigned sim:/tb_riscv_pipeline/dut/rdW -hex sim:/tb_riscv_pipeline/dut/resultW
add wave -divider "Data memory"
add wave sim:/tb_riscv_pipeline/dut/mem_writeM -hex sim:/tb_riscv_pipeline/dut/data_addrM sim:/tb_riscv_pipeline/dut/write_dataM
run -all
wave zoom full
