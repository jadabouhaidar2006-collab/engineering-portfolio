// Schematic helper - branch / jump target (EX stage).
//   beq..bgeu, jal : target = PC of this instruction + immediate
//   jalr           : target = (rs1 + imm) from the ALU, with bit 0 cleared (RISC-V spec)
module pc_target (
  input  logic [31:0] pc,          // pcE
  input  logic [31:0] imm,         // imm_extE
  input  logic [31:0] alu_result,  // alu_resultE = rs1 + imm for jalr
  input  logic        jalr,        // jalrE
  output logic [31:0] target       // pc_targetE
);
  assign target = jalr ? {alu_result[31:1], 1'b0} : (pc + imm);
endmodule
