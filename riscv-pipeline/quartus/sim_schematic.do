# Run by Quartus: Tools > Run Simulation Tool > RTL Simulation
# (it is set as EDA_NATIVELINK_SIMULATION_SETUP_SCRIPT in riscv_pipeline.qsf).
# ModelSim starts inside quartus/simulation/modelsim, so the project is two levels up.
#
# ModelSim cannot read a .bdf schematic. Step 1 therefore converts the schematic to
# Verilog, exactly like File > Create/Update > Create HDL Design File from Current File.
# Doing it here means the simulation always tests the schematic as it is right now.
set here [pwd]
set qbin C:/intelFPGA_lite/18.1/quartus/bin64
if {[info exists env(QUARTUS_ROOTDIR)]} { set qbin [file join $env(QUARTUS_ROOTDIR) bin64] }
cd ../..
if {[catch {exec $qbin/quartus_map.exe riscv_pipeline --convert_bdf_to_verilog=riscv_pipeline.bdf} msg]} {
  echo "Schematic conversion message: $msg"
}
cd $here

# Step 2: compile every block, the converted schematic, and the testbench.
# +define+SCHEMATIC tells the testbench the block names carry Quartus's b2v_ prefix.
vlib rtl_work
vmap work rtl_work
set rtl ../../../rtl
vlog -sv -work work $rtl/riscv_pkg.sv $rtl/alu.sv $rtl/imm_gen.sv $rtl/reg_file.sv \
     $rtl/instr_mem.sv $rtl/data_mem.sv $rtl/control_unit.sv $rtl/branch_unit.sv \
     $rtl/forwarding_unit.sv $rtl/hazard_unit.sv $rtl/if_id_reg.sv $rtl/id_ex_reg.sv \
     $rtl/ex_mem_reg.sv $rtl/mem_wb_reg.sv $rtl/pc_reg.sv $rtl/pc_plus4.sv $rtl/mux2.sv \
     $rtl/mux3.sv $rtl/pc_target.sv ../../riscv_pipeline.v
vlog -sv -work work +define+SCHEMATIC ../../../rtl/exicute_tb.sv

# Step 3: simulate and show the main pipeline signals.
vsim -voptargs=+acc work.tb_ex
add wave -divider "Clock / reset"
add wave sim:/tb_ex/dut/clk sim:/tb_ex/dut/reset
add wave -divider "Pipeline"
add wave -hex sim:/tb_ex/dut/pcF sim:/tb_ex/dut/instrD sim:/tb_ex/dut/pcE
add wave -hex sim:/tb_ex/dut/alu_resultE sim:/tb_ex/dut/alu_resultM
add wave -divider "Hazards"
add wave sim:/tb_ex/dut/stallF sim:/tb_ex/dut/flushD sim:/tb_ex/dut/flushE
add wave sim:/tb_ex/dut/forwardAE sim:/tb_ex/dut/forwardBE sim:/tb_ex/dut/pc_srcE
add wave -divider "Write back"
add wave sim:/tb_ex/dut/reg_writeW -unsigned sim:/tb_ex/dut/rdW -hex sim:/tb_ex/dut/resultW
add wave -divider "Data memory"
add wave sim:/tb_ex/dut/mem_writeM -hex sim:/tb_ex/dut/data_addrM sim:/tb_ex/dut/write_dataM
run -all
wave zoom full
