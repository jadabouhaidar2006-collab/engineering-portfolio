// Part II - ID/EX pipeline register
// Carries the decoded control signals plus the data the EX stage needs.
// clr = 1 turns this stage into a bubble: every control signal 0, so nothing is written.
module id_ex_reg (
  input  logic        clk, reset, clr,
  // control
  input  logic        reg_writeD, mem_writeD, jumpD, branchD, jalrD, alu_srcD,
  input  logic [1:0]  result_srcD,
  input  logic [3:0]  alu_ctrlD,
  input  logic [2:0]  funct3D,
  // data
  input  logic [31:0] rd1D, rd2D, pcD, imm_extD, pc_plus4D,
  input  logic [4:0]  rs1D, rs2D, rdD,
  // outputs
  output logic        reg_writeE, mem_writeE, jumpE, branchE, jalrE, alu_srcE,
  output logic [1:0]  result_srcE,
  output logic [3:0]  alu_ctrlE,
  output logic [2:0]  funct3E,
  output logic [31:0] rd1E, rd2E, pcE, imm_extE, pc_plus4E,
  output logic [4:0]  rs1E, rs2E, rdE
);
  always_ff @(posedge clk) begin
    if (reset || clr) begin
      reg_writeE <= 1'b0;  mem_writeE <= 1'b0;  jumpE <= 1'b0;
      branchE    <= 1'b0;  jalrE      <= 1'b0;  alu_srcE <= 1'b0;
      result_srcE <= 2'b0; alu_ctrlE  <= 4'b0;  funct3E <= 3'b0;
      rd1E <= 32'b0; rd2E <= 32'b0; pcE <= 32'b0; imm_extE <= 32'b0; pc_plus4E <= 32'b0;
      rs1E <= 5'b0;  rs2E <= 5'b0;  rdE <= 5'b0;
    end else begin
      reg_writeE <= reg_writeD;  mem_writeE <= mem_writeD;  jumpE <= jumpD;
      branchE    <= branchD;     jalrE      <= jalrD;       alu_srcE <= alu_srcD;
      result_srcE <= result_srcD; alu_ctrlE <= alu_ctrlD;   funct3E <= funct3D;
      rd1E <= rd1D; rd2E <= rd2D; pcE <= pcD; imm_extE <= imm_extD; pc_plus4E <= pc_plus4D;
      rs1E <= rs1D; rs2E <= rs2D; rdE <= rdD;
    end
  end
endmodule
