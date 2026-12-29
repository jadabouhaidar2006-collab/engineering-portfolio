# Program 2 - sw / lw and the load-use hazard (1-cycle stall)
        addi  x1, x0, 100       # base address 100
        addi  x2, x0, 42
        sw    x2, 0(x1)         # Mem[100] = 42   store data forwarded from WB
        sw    x1, 4(x1)         # Mem[104] = 100
        lw    x3, 0(x1)         # x3 = 42
        add   x4, x3, x3        # 84    LOAD-USE: stall 1 cycle, then forward from WB
        lw    x5, 4(x1)         # x5 = 100
        sw    x5, 8(x1)         # Mem[108] = 100   load followed by a store of it
        lw    x6, 8(x1)         # x6 = 100
        addi  x7, x6, 1         # 101   load-use again
        lw    x8, 0(x1)         # x8 = 42
        addi  x9, x0, 3         # independent instruction in between: no stall needed
        add   x10, x8, x9       # 45    forwarded from WB, no stall
done:   jal   x0, done
