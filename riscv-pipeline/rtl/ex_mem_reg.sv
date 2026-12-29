// Part II - EX/MEM pipeline register
// Only what MEM and WB still need goes forward; branch/ALU control is finished.
module ex_mem_reg (
  input  logic        clk, reset,
  input  logic        reg_writeE, mem_writeE,
  input  logic [1:0]  result_srcE,
  input  logic [31:0] alu_resultE, write_dataE, pc_plus4E,
  input  logic [4:0]  rdE,
  output logic        reg_writeM, mem_writeM,
  output logic [1:0]  result_srcM,
  output logic [31:0] alu_resultM, write_dataM, pc_plus4M,
  output logic [4:0]  rdM
);
  always_ff @(posedge clk) begin
    if (reset) begin
      reg_writeM <= 1'b0; mem_writeM <= 1'b0; result_srcM <= 2'b0;
      alu_resultM <= 32'b0; write_dataM <= 32'b0; pc_plus4M <= 32'b0; rdM <= 5'b0;
    end else begin
      reg_writeM <= reg_writeE; mem_writeM <= mem_writeE; result_srcM <= result_srcE;
      alu_resultM <= alu_resultE; write_dataM <= write_dataE; pc_plus4M <= pc_plus4E; rdM <= rdE;
    end
  end
endmodule
