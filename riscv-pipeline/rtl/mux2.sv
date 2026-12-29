// Schematic helper - 32-bit 2-to-1 multiplexer (PC mux, ALUSrc mux).
module mux2 (
  input  logic [31:0] d0, d1,
  input  logic        sel,
  output logic [31:0] y
);
  assign y = sel ? d1 : d0;
endmodule
