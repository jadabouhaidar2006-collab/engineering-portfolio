// Schematic helper - Program Counter register.
// Holds the address of the instruction being fetched. Frozen (en = 0) during a
// load-use stall so the same instruction is fetched again.
module pc_reg (
  input  logic        clk, reset,
  input  logic        en,          // = !stallF
  input  logic [31:0] pc_next,
  output logic [31:0] pc
);
  always_ff @(posedge clk) begin
    if (reset)   pc <= 32'b0;
    else if (en) pc <= pc_next;
  end
endmodule
