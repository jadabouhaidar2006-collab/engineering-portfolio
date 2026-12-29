# Five-stage pipelined RISC-V processor

SystemVerilog processor with 25 RISC-V instructions, built by a team of three. Stages: fetch, decode, execute, memory, write back.

- **Forwarding** sends a result straight to the next instruction that needs it.
- **Stalling** waits one cycle when an instruction needs a value that is still being loaded.
- **Flushing** removes the wrong instructions after a taken branch or jump.

## Test it

Each program in `programs/` has a `.exp` file with the expected value of all 32 registers, and the
testbench compares them. All seven programs pass in ModelSim 18.1. From the `sim` folder, in ModelSim:

```
do run.do                       # full_test
do run.do p2_memory_loaduse     # any other program
```

`quartus/` holds the Quartus Prime 18.1 project with the block diagram as the top level.
