// Schematic helper - PC + 4 adder (address of the next sequential instruction).
module pc_plus4 (
  input  logic [31:0] pc,
  output logic [31:0] pc_plus4
);
  assign pc_plus4 = pc + 32'd4;
endmodule
