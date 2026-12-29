// Shared constants: opcodes from the handout table, plus the internal codes our
// control unit uses for the ALU, the immediate generator and the write-back mux.
package riscv_pkg;

  // Opcodes (handout table, "Opcode" column)
  localparam logic [6:0] OP_R      = 7'b0110011;  // add sub and or xor slt sltu
  localparam logic [6:0] OP_I_ALU  = 7'b0010011;  // addi andi ori xori slti sltiu slli
  localparam logic [6:0] OP_LOAD   = 7'b0000011;  // lw
  localparam logic [6:0] OP_STORE  = 7'b0100011;  // sw
  localparam logic [6:0] OP_BRANCH = 7'b1100011;  // beq bne blt bge bltu bgeu
  localparam logic [6:0] OP_JALR   = 7'b1100111;  // jalr
  localparam logic [6:0] OP_JAL    = 7'b1101111;  // jal
  localparam logic [6:0] OP_LUI    = 7'b0110111;  // lui

  // ALU operations (our own encoding, chosen by the control unit)
  localparam logic [3:0] ALU_ADD   = 4'd0;
  localparam logic [3:0] ALU_SUB   = 4'd1;
  localparam logic [3:0] ALU_AND   = 4'd2;
  localparam logic [3:0] ALU_OR    = 4'd3;
  localparam logic [3:0] ALU_XOR   = 4'd4;
  localparam logic [3:0] ALU_SLT   = 4'd5;
  localparam logic [3:0] ALU_SLTU  = 4'd6;
  localparam logic [3:0] ALU_SLL   = 4'd7;
  localparam logic [3:0] ALU_PASSB = 4'd8;   // result = B, used by lui

  // Immediate formats for the immediate generation unit (IGU)
  localparam logic [2:0] IMM_I = 3'd0;
  localparam logic [2:0] IMM_S = 3'd1;
  localparam logic [2:0] IMM_B = 3'd2;
  localparam logic [2:0] IMM_U = 3'd3;
  localparam logic [2:0] IMM_J = 3'd4;

  // Write-back source (what gets written into rd)
  localparam logic [1:0] RES_ALU = 2'd0;   // ALU result
  localparam logic [1:0] RES_MEM = 2'd1;   // data read from memory (lw)
  localparam logic [1:0] RES_PC4 = 2'd2;   // return address PC+4 (jal, jalr)

endpackage
