// Part I - ALU
// Combinational: result appears in the same cycle as the inputs.
module alu (
  input  logic [31:0] a,          // SrcA = rs1 (after forwarding)
  input  logic [31:0] b,          // SrcB = rs2 or the immediate
  input  logic [3:0]  alu_ctrl,   // which operation, from the control unit
  output logic [31:0] result,
  output logic        zero        // result == 0, used to decide branches
);
  import riscv_pkg::*;

  always_comb begin
    case (alu_ctrl)
      ALU_ADD:   result = a + b;
      ALU_SUB:   result = a - b;
      ALU_AND:   result = a & b;
      ALU_OR:    result = a | b;
      ALU_XOR:   result = a ^ b;
      ALU_SLT:   result = {31'b0, $signed(a) < $signed(b)};  // signed compare
      ALU_SLTU:  result = {31'b0, a < b};                    // unsigned compare
      ALU_SLL:   result = a << b[4:0];   // RISC-V only uses the low 5 bits as shift amount
      ALU_PASSB: result = b;             // lui: the IGU already built imm<<12
      default:   result = 32'b0;
    endcase
  end

  assign zero = (result == 32'b0);
endmodule
