// Part II - Instruction memory (read-only, word addressed)
module instr_mem #(
  parameter WORDS     = 128,
  parameter INIT_FILE = "../programs/full_test.hex"
) (
  input  logic [31:0] addr,    // PCF (byte address)
  output logic [31:0] instr
);
  logic [31:0] rom [0:WORDS-1];

  initial begin
    // Zero first: unused words become 0x00000000, which the control unit decodes as
    // "do nothing", so wrong-path fetches past the program never produce X values.
    for (int i = 0; i < WORDS; i++) rom[i] = 32'b0;
    $readmemh(INIT_FILE, rom);
  end

  // PC counts bytes, memory counts words -> drop the 2 low bits
  assign instr = rom[addr[$clog2(WORDS)+1:2]];
endmodule
