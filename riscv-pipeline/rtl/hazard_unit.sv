// Part III - Hazard detection unit
// Handles the two hazards forwarding cannot fix:
//  1. Load-use: lw gets its data only at the end of MEM, too late for the very next
//     instruction's EX. Freeze IF and ID for one cycle and send a bubble into EX.
//  2. Control: branches/jumps are decided in EX. By then the two following
//     instructions (in IF and ID) were fetched assuming "not taken"; flush them.
module hazard_unit (
  input  logic [4:0] rs1D, rs2D,      // sources of the instruction in ID
  input  logic [4:0] rdE,             // destination of the instruction in EX
  input  logic [1:0] result_srcE,     // RES_MEM means the instruction in EX is lw
  input  logic       pc_srcE,         // branch taken or jump in EX
  output logic       stallF,          // hold the PC
  output logic       stallD,          // hold the IF/ID register
  output logic       flushD,          // clear IF/ID (wrong-path instruction)
  output logic       flushE           // clear ID/EX (insert a bubble)
);
  import riscv_pkg::*;

  logic lw_stall;

  // rs1D/rs2D are taken straight from the instruction bits, so for formats without
  // rs1/rs2 (lui, jal) this may stall one extra cycle. That costs time, never correctness.
  assign lw_stall = (result_srcE == RES_MEM) && (rdE != 5'd0) &&
                    ((rs1D == rdE) || (rs2D == rdE));

  assign stallF = lw_stall;
  assign stallD = lw_stall;
  assign flushD = pc_srcE;
  assign flushE = lw_stall | pc_srcE;
endmodule
