// Part II - Register file: 32 registers x 32 bits, 2 read ports, 1 write port.
module reg_file (
  input  logic        clk,
  input  logic        reset,
  input  logic        we,          // RegWriteW
  input  logic [4:0]  ra1, ra2,    // rs1, rs2 (read in the ID stage)
  input  logic [4:0]  wa,          // rd (written in the WB stage)
  input  logic [31:0] wd,          // ResultW
  output logic [31:0] rd1, rd2
);
  logic [31:0] regs [31:0];

  always_ff @(posedge clk) begin
    if (reset) begin
      for (int i = 0; i < 32; i++) regs[i] <= 32'b0;
    end else if (we && wa != 5'd0) begin   // x0 is hard-wired to zero, never written
      regs[wa] <= wd;
    end
  end

  // Internal bypass: an instruction in WB writes at the end of this cycle, but the
  // instruction in ID needs that value now. Passing wd straight through fixes the
  // "WB and ID touch the same register in the same cycle" hazard without a
  // falling-edge write.
  assign rd1 = (ra1 == 5'd0) ? 32'b0 : (we && wa == ra1) ? wd : regs[ra1];
  assign rd2 = (ra2 == 5'd0) ? 32'b0 : (we && wa == ra2) ? wd : regs[ra2];
endmodule
