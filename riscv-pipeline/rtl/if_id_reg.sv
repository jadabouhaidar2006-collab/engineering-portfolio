// Part II - IF/ID pipeline register
// en  = 0 -> hold (load-use stall keeps the same instruction in ID)
// clr = 1 -> becomes all zeros = a "do nothing" instruction (branch/jump flush)
module if_id_reg (
  input  logic        clk, reset,
  input  logic        en, clr,
  input  logic [31:0] instrF, pcF, pc_plus4F,
  output logic [31:0] instrD, pcD, pc_plus4D
);
  always_ff @(posedge clk) begin
    if (reset || clr) begin
      instrD    <= 32'b0;
      pcD       <= 32'b0;
      pc_plus4D <= 32'b0;
    end else if (en) begin
      instrD    <= instrF;
      pcD       <= pcF;
      pc_plus4D <= pc_plus4F;
    end
  end
endmodule
