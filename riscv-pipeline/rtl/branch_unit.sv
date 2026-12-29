// Part III - Branch decision (EX stage)
// The ALU already computed rs1-rs2 (beq/bne) or the slt/sltu result (others),
// so the whole decision reduces to reading the zero flag:
//   SUB  -> zero = 1 means rs1 == rs2
//   SLT  -> zero = 1 means NOT (rs1 < rs2), i.e. rs1 >= rs2
module branch_unit (
  input  logic       branch,   // BranchE: this is a branch instruction
  input  logic [2:0] funct3,   // which branch
  input  logic       zero,     // ALU zero flag
  output logic       taken
);
  logic cond;

  always_comb begin
    case (funct3)
      3'b000:  cond =  zero;   // beq  : rs1 == rs2
      3'b001:  cond = ~zero;   // bne  : rs1 != rs2
      3'b100:  cond = ~zero;   // blt  : slt  = 1
      3'b101:  cond =  zero;   // bge  : slt  = 0
      3'b110:  cond = ~zero;   // bltu : sltu = 1
      3'b111:  cond =  zero;   // bgeu : sltu = 0
      default: cond = 1'b0;
    endcase
  end

  assign taken = branch & cond;
endmodule
