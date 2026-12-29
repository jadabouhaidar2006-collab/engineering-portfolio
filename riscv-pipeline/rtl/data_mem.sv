// Part II - Data memory (lw / sw), word addressed
// Write happens on the clock edge, read is combinational so lw has its data
// by the end of the MEM stage.
module data_mem #(
  parameter WORDS = 64
) (
  input  logic        clk,
  input  logic        we,      // MemWriteM
  input  logic [31:0] addr,    // ALUResultM = rs1 + offset
  input  logic [31:0] wd,      // WriteDataM = rs2 (value to store)
  output logic [31:0] rd       // ReadDataM
);
  logic [31:0] ram [0:WORDS-1];

  initial for (int i = 0; i < WORDS; i++) ram[i] = 32'b0;

  // Plain "always", not always_ff: SystemVerilog forbids a variable written in an
  // always_ff from also being written elsewhere, and the initial block above writes ram.
  always @(posedge clk)
    if (we) ram[addr[$clog2(WORDS)+1:2]] <= wd;

  assign rd = ram[addr[$clog2(WORDS)+1:2]];
endmodule
