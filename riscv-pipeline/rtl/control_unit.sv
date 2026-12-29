// Part III - Main control unit (sits in the ID stage)
// Decodes opcode / funct3 / funct7 into every control signal the later stages need.
// The signals then travel down the pipeline registers with their instruction.
module control_unit (
  input  logic [6:0] opcode,
  input  logic [2:0] funct3,
  input  logic       funct7b5,     // instr[30]: 1 for sub, 0 for add
  output logic       reg_write,    // WB: write rd
  output logic [1:0] result_src,   // WB: ALU / memory / PC+4
  output logic       mem_write,    // MEM: sw
  output logic       jump,         // EX: jal or jalr (always taken)
  output logic       branch,       // EX: conditional branch
  output logic       jalr,         // EX: target = rs1+imm instead of PC+imm
  output logic       alu_src,      // EX: SrcB = immediate (1) or rs2 (0)
  output logic [2:0] imm_src,      // ID: immediate format
  output logic [3:0] alu_ctrl      // EX: ALU operation
);
  import riscv_pkg::*;

  // ---------------- main decoder: one case per opcode row of the table ----------------
  always_comb begin
    // Defaults = "do nothing". An all-zero bubble or any unknown opcode lands here,
    // so it can never write a register or memory.
    reg_write  = 1'b0;
    result_src = RES_ALU;
    mem_write  = 1'b0;
    jump       = 1'b0;
    branch     = 1'b0;
    jalr       = 1'b0;
    alu_src    = 1'b0;
    imm_src    = IMM_I;

    case (opcode)
      OP_R: begin                       // add sub and or xor slt sltu
        reg_write = 1'b1;
      end
      OP_I_ALU: begin                   // addi andi ori xori slti sltiu slli
        reg_write = 1'b1;
        alu_src   = 1'b1;
        imm_src   = IMM_I;
      end
      OP_LOAD: begin                    // lw: rd = Mem[rs1 + imm]
        reg_write  = 1'b1;
        alu_src    = 1'b1;
        imm_src    = IMM_I;
        result_src = RES_MEM;
      end
      OP_STORE: begin                   // sw: Mem[rs1 + imm] = rs2
        mem_write = 1'b1;
        alu_src   = 1'b1;
        imm_src   = IMM_S;
      end
      OP_BRANCH: begin                  // beq bne blt bge bltu bgeu: ALU compares rs1, rs2
        branch  = 1'b1;
        imm_src = IMM_B;
      end
      OP_JAL: begin                     // jal: rd = PC+4, PC = PC + imm
        reg_write  = 1'b1;
        jump       = 1'b1;
        imm_src    = IMM_J;
        result_src = RES_PC4;
      end
      OP_JALR: begin                    // jalr: rd = PC+4, PC = (rs1 + imm) & ~1
        reg_write  = 1'b1;
        jump       = 1'b1;
        jalr       = 1'b1;
        alu_src    = 1'b1;
        imm_src    = IMM_I;
        result_src = RES_PC4;
      end
      OP_LUI: begin                     // lui: rd = imm << 12
        reg_write = 1'b1;
        alu_src   = 1'b1;
        imm_src   = IMM_U;
      end
      default: ;
    endcase
  end

  // ---------------- ALU decoder: picks the ALU operation ----------------
  always_comb begin
    case (opcode)
      OP_R, OP_I_ALU:
        case (funct3)
          // Only R-type checks funct7: in addi, bit 30 is part of the immediate,
          // so a negative addi would otherwise be decoded as a subtract.
          3'b000:  alu_ctrl = (opcode == OP_R && funct7b5) ? ALU_SUB : ALU_ADD;
          3'b001:  alu_ctrl = ALU_SLL;    // slli
          3'b010:  alu_ctrl = ALU_SLT;    // slt, slti
          3'b011:  alu_ctrl = ALU_SLTU;   // sltu, sltiu
          3'b100:  alu_ctrl = ALU_XOR;    // xor, xori
          3'b110:  alu_ctrl = ALU_OR;     // or, ori
          3'b111:  alu_ctrl = ALU_AND;    // and, andi
          default: alu_ctrl = ALU_ADD;    // 101 (shift right) is not in our subset
        endcase
      OP_BRANCH:
        case (funct3[2:1])
          2'b00:   alu_ctrl = ALU_SUB;    // beq, bne : equal  <=> rs1 - rs2 == 0
          2'b10:   alu_ctrl = ALU_SLT;    // blt, bge : signed less-than
          2'b11:   alu_ctrl = ALU_SLTU;   // bltu, bgeu : unsigned less-than
          default: alu_ctrl = ALU_SUB;
        endcase
      OP_LUI:  alu_ctrl = ALU_PASSB;
      default: alu_ctrl = ALU_ADD;        // lw, sw, jalr: address = rs1 + imm
    endcase
  end
endmodule
