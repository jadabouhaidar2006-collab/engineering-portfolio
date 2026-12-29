// Part III - Forwarding unit (solves RAW data hazards without stalling)
// If the instruction in EX reads a register that an older instruction (now in MEM
// or WB) is about to write, take the new value from that stage instead of the stale
// value read from the register file.
//   00 = register file value   10 = ALUResultM (1 instr older)   01 = ResultW (2 older)
module forwarding_unit (
  input  logic [4:0] rs1E, rs2E,     // sources of the instruction in EX
  input  logic [4:0] rdM, rdW,       // destinations of the instructions in MEM, WB
  input  logic       reg_writeM, reg_writeW,
  output logic [1:0] forwardAE,      // mux select for SrcA
  output logic [1:0] forwardBE       // mux select for rs2 (SrcB / store data)
);
  always_comb begin
    // MEM is checked first: if both MEM and WB write the same register,
    // MEM holds the more recent value.
    if      (reg_writeM && rdM != 5'd0 && rdM == rs1E) forwardAE = 2'b10;
    else if (reg_writeW && rdW != 5'd0 && rdW == rs1E) forwardAE = 2'b01;
    else                                                forwardAE = 2'b00;

    if      (reg_writeM && rdM != 5'd0 && rdM == rs2E) forwardBE = 2'b10;
    else if (reg_writeW && rdW != 5'd0 && rdW == rs2E) forwardBE = 2'b01;
    else                                                forwardBE = 2'b00;
  end
endmodule
