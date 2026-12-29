`timescale 1ns/1ps
// The testbench reads the register file and fills the instruction memory by name.
// When the top level is the Quartus schematic, the schematic-to-Verilog conversion
// prefixes every block name with "b2v_", so compile with +define+SCHEMATIC there.
`ifdef SCHEMATIC
  `define RF   dut.b2v_u_rf
  `define IMEM dut.b2v_imem
`else
  `define RF   dut.u_rf
  `define IMEM dut.imem
`endif
// Self-checking testbench.
// Runs one program on the pipeline, waits for the final "jal x0, 0" loop, then
// compares all 32 registers with the expected values in programs/<PROG>.exp.
// Pick the program by name, e.g. from ModelSim:
//   vsim -GPROG=p2_memory_loaduse tb_riscv_pipeline
// In Quartus, change the PROG default below, then Tools > Run Simulation Tool > RTL Simulation.
module tb_riscv_pipeline;
  parameter PROG    = "full_test";
  parameter TRACE   = 1;      // 1 = print one line per clock cycle
  parameter MAX_CYC = 2000;   // safety timeout

  logic        clk = 0, reset;
  logic [31:0] write_dataM, data_addrM;
  logic        mem_writeM;
  logic [31:0] expected [0:31];
  int          cycles = 0, stalls = 0, flushes = 0, errors = 0;
  bit          finished = 0;
  string       dir;

  // ModelSim started from sim/ (run.do) sees the programs at ../programs/, but when
  // Quartus launches it, it runs in quartus/simulation/modelsim/, three levels deeper.
  // Try both locations and keep the one where the file actually opens.
  function automatic string find_programs();
    string dirs [2] = '{"../programs/", "../../../programs/"};
    foreach (dirs[i]) begin
      int fd = $fopen({dirs[i], PROG, ".hex"}, "r");
      if (fd != 0) begin
        $fclose(fd);
        return dirs[i];
      end
    end
    $fatal(1, "Cannot find programs/%s.hex", PROG);
  endfunction

  riscv_pipeline dut (
    .clk, .reset, .write_dataM, .data_addrM, .mem_writeM
  );

  always #5 clk = ~clk;   // 10 ns period

  // Statistics + optional cycle-by-cycle trace (good for screenshots in the report)
  always @(posedge clk) if (!reset && !finished) begin
    cycles++;
    if (dut.stallD) stalls++;
    if (dut.flushD) flushes++;
    if (TRACE)
      $display("%4d | IF pc=%h | ID %h | EX pc=%h | fwdA=%b fwdB=%b | stall=%b flushD=%b flushE=%b %s",
               cycles, dut.pcF, dut.instrD, dut.pcE, dut.forwardAE, dut.forwardBE,
               dut.stallD, dut.flushD, dut.flushE,
               mem_writeM ? $sformatf("| STORE Mem[%0d]=%0d", data_addrM, write_dataM) : "");
  end

  initial begin
    reset = 1;
    dir = find_programs();
    // Load the chosen program into the instruction memory, overwriting whatever its
    // own initial block loaded. #1 makes sure this runs after that initial block.
    #1;
    for (int i = 0; i < 128; i++) `IMEM.rom[i] = 32'b0;
    $readmemh({dir, PROG, ".hex"}, `IMEM.rom);
    $readmemh({dir, PROG, ".exp"}, expected);
    repeat (2) @(posedge clk);
    #1 reset = 0;

    // End of program = "jal x0, 0" reaches ID and is not being flushed
    // (if it is flushed, it was only a wrong-path fetch behind a taken branch).
    while (!(dut.instrD == 32'h0000006F && !dut.flushD) && cycles < MAX_CYC)
      @(posedge clk);
    repeat (4) @(posedge clk);   // let the older instructions finish EX, MEM, WB
    finished = 1;

    for (int i = 0; i < 32; i++)
      if (`RF.regs[i] !== expected[i]) begin
        $display("MISMATCH x%0d = %h, expected %h", i, `RF.regs[i], expected[i]);
        errors++;
      end

    $display("--------------------------------------------------------------");
    $display("Program : %s%s.hex", dir, PROG);
    $display("Cycles  : %0d   load-use stalls: %0d   branch/jump flushes: %0d", cycles, stalls, flushes);
    if (cycles >= MAX_CYC)  $display("RESULT  : FAIL (timeout)");
    else if (errors == 0)   $display("RESULT  : PASS - all 32 registers match the expected values (.exp)");
    else                    $display("RESULT  : FAIL - %0d register(s) wrong", errors);
    $display("--------------------------------------------------------------");
    $stop;
  end
endmodule
