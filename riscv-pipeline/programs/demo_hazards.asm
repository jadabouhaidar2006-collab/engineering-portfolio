# Demo - one example of every hazard, in order, for explaining the pipeline.
        addi  x1, x0, 5         # x1 = 5
        addi  x2, x1, 3         # 8    FORWARD from MEM: x1 is still in the MEM stage
        add   x3, x1, x2        # 13   FORWARD x2 from MEM and x1 from WB
        sw    x3, 0(x0)         # Mem[0] = 13   store data x3 FORWARDED from MEM
        lw    x4, 0(x0)         # x4 = 13
        add   x5, x4, x4        # 26   LOAD-USE: STALL 1 cycle, then FORWARD from WB
        lw    x6, 0(x0)         # x6 = 13
        sw    x6, 4(x0)         # Mem[4] = 13   lw then sw: STALL 1 cycle, then FORWARD from WB
        beq   x5, x5, skip      # always taken -> FLUSH the 2 instructions behind it
        addi  x7, x0, 1         # thrown away (x7 must stay 0)
        addi  x8, x0, 1         # thrown away (x8 must stay 0)
skip:   addi  x9, x0, 9         # x9 = 9
done:   jal   x0, done
