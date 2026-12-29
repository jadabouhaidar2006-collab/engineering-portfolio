// Schematic helper - 32-bit 3-to-1 multiplexer.
// Used for the two forwarding muxes (00 register file, 01 resultW, 10 alu_resultM)
// and the write-back result mux (00 ALU, 01 memory, 10 PC+4).
module mux3 (
  input  logic [31:0] d0, d1, d2,
  input  logic [1:0]  sel,
  output logic [31:0] y
);
  always_comb begin
    case (sel)
      2'b01:   y = d1;
      2'b10:   y = d2;
      default: y = d0;
    endcase
  end
endmodule
