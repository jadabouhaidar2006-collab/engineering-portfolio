// Part I - Immediate Generation Unit (IGU)
// Pulls the scattered immediate bits out of the instruction and sign-extends to 32 bits.
// instr[31] is always the immediate's sign bit in every format, which is why every
// line below replicates instr[31].
module imm_gen (
  input  logic [31:0] instr,
  input  logic [2:0]  imm_src,   // which format, from the control unit
  output logic [31:0] imm_ext
);
  import riscv_pkg::*;

  always_comb begin
    case (imm_src)
      // I-type: addi..sltiu, slli, lw, jalr   imm[11:0] = instr[31:20]
      // (for slli this gives the 5-bit shamt, since its funct7 bits are 0)
      IMM_I: imm_ext = {{20{instr[31]}}, instr[31:20]};
      // S-type: sw   imm[11:5] = instr[31:25], imm[4:0] = instr[11:7]
      IMM_S: imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
      // B-type: branches, byte offset is always even so bit 0 is a fixed 0
      IMM_B: imm_ext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
      // U-type: lui   upper 20 bits, low 12 bits are zero
      IMM_U: imm_ext = {instr[31:12], 12'b0};
      // J-type: jal   20-bit even offset
      IMM_J: imm_ext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
      default: imm_ext = 32'b0;
    endcase
  end
endmodule
