# Full test - all 25 instructions of the handout + every hazard case, in one program.
# ---- R-type / I-type / lui with forwarding ----
        addi  x1, x0, 12
        addi  x2, x0, -5
        add   x3, x1, x2        # 7
        sub   x4, x1, x2        # 17
        and   x5, x1, x2        # 8
        or    x6, x1, x2        # 0xFFFFFFFF
        xor   x7, x1, x2        # 0xFFFFFFF7
        slt   x8, x2, x1        # 1
        sltu  x9, x2, x1        # 0
        andi  x10, x1, 7        # 4
        ori   x11, x1, 0x700    # 0x70C
        xori  x12, x1, -1       # 0xFFFFFFF3
        slti  x13, x2, 0        # 1
        sltiu x14, x1, 13       # 1
        slli  x15, x1, 4        # 192
        lui   x16, 0x12345
        addi  x16, x16, 0x678   # 0x12345678
# ---- sw / lw / load-use ----
        addi  x17, x0, 64
        sw    x16, 0(x17)
        sw    x3, 4(x17)
        lw    x18, 0(x17)       # 0x12345678
        add   x19, x18, x3      # load-use stall -> 0x1234567F
        lw    x20, 4(x17)       # 7
        sw    x20, 8(x17)
        lw    x21, 8(x17)       # 7
# ---- branches, each not-taken then taken; x22 counts passes (12) ----
        addi  x22, x0, 0
        beq   x1, x2, fail
        addi  x22, x22, 1
        beq   x1, x1, b1
        jal   x0, fail
b1:     addi  x22, x22, 1
        bne   x1, x1, fail
        addi  x22, x22, 1
        bne   x1, x2, b2
        jal   x0, fail
b2:     addi  x22, x22, 1
        blt   x1, x2, fail
        addi  x22, x22, 1
        blt   x2, x1, b3
        jal   x0, fail
b3:     addi  x22, x22, 1
        bge   x2, x1, fail
        addi  x22, x22, 1
        bge   x1, x2, b4
        jal   x0, fail
b4:     addi  x22, x22, 1
        bltu  x2, x1, fail
        addi  x22, x22, 1
        bltu  x1, x2, b5
        jal   x0, fail
b5:     addi  x22, x22, 1
        bgeu  x1, x2, fail
        addi  x22, x22, 1
        bgeu  x2, x1, b6
        jal   x0, fail
b6:     addi  x22, x22, 1
# ---- jal / jalr call + loop ----
        addi  x23, x0, 5
        jal   x24, double       # x24 = return address
        addi  x25, x23, 0       # 10
        addi  x27, x0, 0
        addi  x28, x0, 5
loop:   add   x27, x27, x28     # 5+4+3+2+1 = 15
        addi  x28, x28, -1
        bne   x28, x0, loop
        jal   x0, done
fail:   addi  x31, x0, -1
done:   jal   x0, done
double: add   x23, x23, x23
        jalr  x0, 0(x24)
