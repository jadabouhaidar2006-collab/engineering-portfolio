`timescale 1ns/1ps
// Testbench for the pipelined RISC-V, run from Quartus:
// Tools > Run Simulation Tool > RTL Simulation.
// Quartus turns the schematic into Verilog and adds "b2v_" in front of every block
// name, so the paths to the register file and instruction memory depend on that.
`ifdef SCHEMATIC
  `define RF   dut.b2v_u_rf
  `define IMEM dut.b2v_imem
`else
  `define RF   dut.u_rf
  `define IMEM dut.imem
`endif

module tb_ex;
  parameter string PROG = "p2_memory_loaduse";   // change this to run another program
  // ModelSim runs inside quartus/simulation/modelsim, three folders below the project
  parameter string DIR  = "../../../programs/";

  logic        clk = 0, reset;
  logic [31:0] write_dataM, data_addrM;
  logic        mem_writeM;
  logic [31:0] expected [0:31];
  int          cycle = 0, errors = 0;

  // Ports named in full: Quartus can't use the short ".clk" form when the top is a .bdf
  riscv_pipeline dut (.clk(clk), .reset(reset), .write_dataM(write_dataM),
                      .data_addrM(data_addrM), .mem_writeM(mem_writeM));

  always #5 clk = ~clk;   // 10 ns clock

  always @(posedge clk) if (!reset) begin
    cycle++;
    $display("%3d | IF %h | ID %h | EX %h | fwdA=%b fwdB=%b | stall=%b flushD=%b flushE=%b",
             cycle, dut.pcF, dut.instrD, dut.pcE, dut.forwardAE, dut.forwardBE,
             dut.stallF, dut.flushD, dut.flushE);
  end

  initial begin
    reset = 1;
    // A wrong path only gives a warning in $readmemh, so stop here with a clear message
    if ($fopen({DIR, PROG, ".hex"}, "r") == 0) $fatal(1, "Cannot open %s%s.hex", DIR, PROG);
    #1;   // run after instr_mem's own initial block, so this program replaces its default
    for (int i = 0; i < 128; i++) `IMEM.rom[i] = 32'b0;
    $readmemh({DIR, PROG, ".hex"}, `IMEM.rom);
    $readmemh({DIR, PROG, ".exp"}, expected);
    repeat (2) @(posedge clk);
    #1 reset = 0;

    // Every program ends with "jal x0, 0" (0000006F). It counts only when it is not being
    // flushed, because a taken branch can fetch it early on the wrong path.
    while (!(dut.instrD == 32'h0000006F && !dut.flushD) && cycle < 2000) @(posedge clk);
    repeat (4) @(posedge clk);   // let the last real instructions reach WB

    for (int i = 0; i < 32; i++)
      if (`RF.regs[i] !== expected[i]) begin
        $display("WRONG x%0d = %h, expected %h", i, `RF.regs[i], expected[i]);
        errors++;
      end

    if (errors == 0) $display("PASS: %s, all 32 registers correct after %0d cycles", PROG, cycle);
    else             $display("FAIL: %s, %0d register(s) wrong", PROG, errors);
    $stop;
  end
endmodule