// Top level: 5-stage pipelined Mini-RISC-V   IF -> ID -> EX -> MEM -> WB
// Naming: every signal ends with the stage it belongs to (F, D, E, M, W),
// so "rdE" is the destination register of the instruction currently in EX.
module riscv_pipeline #(
  parameter PROGRAM = "../programs/full_test.hex"
) (
  input  logic        clk,
  input  logic        reset,
  // Debug outputs: the store bus. They also stop Quartus from optimizing the
  // whole processor away for having no outputs.
  output logic [31:0] write_dataM,
  output logic [31:0] data_addrM,
  output logic        mem_writeM
);
  import riscv_pkg::*;

  // ---------------- signal declarations, grouped by stage ----------------
  // IF
  logic [31:0] pcF, pc_nextF, pc_plus4F, instrF;
  // ID
  logic [31:0] instrD, pcD, pc_plus4D, rd1D, rd2D, imm_extD;
  logic [4:0]  rs1D, rs2D, rdD;
  logic        reg_writeD, mem_writeD, jumpD, branchD, jalrD, alu_srcD;
  logic [1:0]  result_srcD;
  logic [2:0]  imm_srcD;
  logic [3:0]  alu_ctrlD;
  // EX
  logic        reg_writeE, mem_writeE, jumpE, branchE, jalrE, alu_srcE;
  logic [1:0]  result_srcE;
  logic [3:0]  alu_ctrlE;
  logic [2:0]  funct3E;
  logic [31:0] rd1E, rd2E, pcE, imm_extE, pc_plus4E;
  logic [4:0]  rs1E, rs2E, rdE;
  logic [31:0] src_aE, src_bE, write_dataE, alu_resultE, pc_targetE;
  logic        zeroE, branch_takenE, pc_srcE;
  // MEM
  logic        reg_writeM;
  logic [1:0]  result_srcM;
  logic [31:0] alu_resultM, read_dataM, pc_plus4M;
  logic [4:0]  rdM;
  // WB
  logic        reg_writeW;
  logic [1:0]  result_srcW;
  logic [31:0] alu_resultW, read_dataW, pc_plus4W, resultW;
  logic [4:0]  rdW;
  // hazard / forwarding
  logic        stallF, stallD, flushD, flushE;
  logic [1:0]  forwardAE, forwardBE;

  // =====================================================================
  // IF - Instruction Fetch
  // =====================================================================
  // Next PC: the branch/jump target if EX decided to jump, otherwise PC+4
  // (we always "predict not taken").
  assign pc_nextF  = pc_srcE ? pc_targetE : pc_plus4F;
  assign pc_plus4F = pcF + 32'd4;

  always_ff @(posedge clk) begin
    if (reset)        pcF <= 32'b0;
    else if (!stallF) pcF <= pc_nextF;   // frozen during a load-use stall
  end

  instr_mem #(.INIT_FILE(PROGRAM)) imem (.addr(pcF), .instr(instrF));

  if_id_reg u_if_id (
    .clk, .reset, .en(!stallD), .clr(flushD),
    .instrF, .pcF, .pc_plus4F,
    .instrD, .pcD, .pc_plus4D
  );

  // =====================================================================
  // ID - Instruction Decode + register read
  // =====================================================================
  assign rs1D = instrD[19:15];
  assign rs2D = instrD[24:20];
  assign rdD  = instrD[11:7];

  control_unit u_cu (
    .opcode(instrD[6:0]), .funct3(instrD[14:12]), .funct7b5(instrD[30]),
    .reg_write(reg_writeD), .result_src(result_srcD), .mem_write(mem_writeD),
    .jump(jumpD), .branch(branchD), .jalr(jalrD), .alu_src(alu_srcD),
    .imm_src(imm_srcD), .alu_ctrl(alu_ctrlD)
  );

  // Read happens here in ID, write comes back from WB (rdW, resultW).
  reg_file u_rf (
    .clk, .reset, .we(reg_writeW),
    .ra1(rs1D), .ra2(rs2D), .wa(rdW), .wd(resultW),
    .rd1(rd1D), .rd2(rd2D)
  );

  imm_gen u_igu (.instr(instrD), .imm_src(imm_srcD), .imm_ext(imm_extD));

  id_ex_reg u_id_ex (
    .clk, .reset, .clr(flushE),
    .reg_writeD, .mem_writeD, .jumpD, .branchD, .jalrD, .alu_srcD,
    .result_srcD, .alu_ctrlD, .funct3D(instrD[14:12]),
    .rd1D, .rd2D, .pcD, .imm_extD, .pc_plus4D, .rs1D, .rs2D, .rdD,
    .reg_writeE, .mem_writeE, .jumpE, .branchE, .jalrE, .alu_srcE,
    .result_srcE, .alu_ctrlE, .funct3E,
    .rd1E, .rd2E, .pcE, .imm_extE, .pc_plus4E, .rs1E, .rs2E, .rdE
  );

  // =====================================================================
  // EX - Execute (ALU, branch decision, jump target)
  // =====================================================================
  // Forwarding muxes: pick the newest value of rs1 / rs2
  always_comb begin
    case (forwardAE)
      2'b10:   src_aE = alu_resultM;
      2'b01:   src_aE = resultW;
      default: src_aE = rd1E;
    endcase
    case (forwardBE)
      2'b10:   write_dataE = alu_resultM;
      2'b01:   write_dataE = resultW;
      default: write_dataE = rd2E;
    endcase
  end

  // write_dataE (forwarded rs2) is also the data sw stores, which is why the
  // immediate mux comes after forwarding and not before.
  assign src_bE = alu_srcE ? imm_extE : write_dataE;

  alu u_alu (.a(src_aE), .b(src_bE), .alu_ctrl(alu_ctrlE), .result(alu_resultE), .zero(zeroE));

  branch_unit u_bu (.branch(branchE), .funct3(funct3E), .zero(zeroE), .taken(branch_takenE));

  assign pc_srcE = jumpE | branch_takenE;

  // jal and branches: PC + imm.   jalr: (rs1 + imm) with bit 0 cleared (RISC-V spec).
  assign pc_targetE = jalrE ? {alu_resultE[31:1], 1'b0} : (pcE + imm_extE);

  ex_mem_reg u_ex_mem (
    .clk, .reset,
    .reg_writeE, .mem_writeE, .result_srcE, .alu_resultE, .write_dataE, .pc_plus4E, .rdE,
    .reg_writeM, .mem_writeM, .result_srcM, .alu_resultM, .write_dataM, .pc_plus4M, .rdM
  );

  // =====================================================================
  // MEM - Data memory access
  // =====================================================================
  data_mem u_dmem (
    .clk, .we(mem_writeM), .addr(alu_resultM), .wd(write_dataM), .rd(read_dataM)
  );

  assign data_addrM = alu_resultM;

  mem_wb_reg u_mem_wb (
    .clk, .reset,
    .reg_writeM, .result_srcM, .alu_resultM, .read_dataM, .pc_plus4M, .rdM,
    .reg_writeW, .result_srcW, .alu_resultW, .read_dataW, .pc_plus4W, .rdW
  );

  // =====================================================================
  // WB - Write back: choose what goes into rd
  // =====================================================================
  always_comb begin
    case (result_srcW)
      RES_MEM: resultW = read_dataW;
      RES_PC4: resultW = pc_plus4W;
      default: resultW = alu_resultW;
    endcase
  end

  // =====================================================================
  // Hazard handling (Part III)
  // =====================================================================
  hazard_unit u_hu (
    .rs1D, .rs2D, .rdE, .result_srcE, .pc_srcE,
    .stallF, .stallD, .flushD, .flushE
  );

  forwarding_unit u_fu (
    .rs1E, .rs2E, .rdM, .rdW, .reg_writeM, .reg_writeW,
    .forwardAE, .forwardBE
  );
endmodule
