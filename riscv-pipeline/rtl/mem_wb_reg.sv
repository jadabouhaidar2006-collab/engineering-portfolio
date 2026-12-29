// Part II - MEM/WB pipeline register
// Holds the three candidate results; the write-back mux picks one with result_srcW.
module mem_wb_reg (
  input  logic        clk, reset,
  input  logic        reg_writeM,
  input  logic [1:0]  result_srcM,
  input  logic [31:0] alu_resultM, read_dataM, pc_plus4M,
  input  logic [4:0]  rdM,
  output logic        reg_writeW,
  output logic [1:0]  result_srcW,
  output logic [31:0] alu_resultW, read_dataW, pc_plus4W,
  output logic [4:0]  rdW
);
  always_ff @(posedge clk) begin
    if (reset) begin
      reg_writeW <= 1'b0; result_srcW <= 2'b0;
      alu_resultW <= 32'b0; read_dataW <= 32'b0; pc_plus4W <= 32'b0; rdW <= 5'b0;
    end else begin
      reg_writeW <= reg_writeM; result_srcW <= result_srcM;
      alu_resultW <= alu_resultM; read_dataW <= read_dataM; pc_plus4W <= pc_plus4M; rdW <= rdM;
    end
  end
endmodule
