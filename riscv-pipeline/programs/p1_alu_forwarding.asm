# Program 1 - Every R-type and I-type ALU instruction + lui, written back-to-back
# so almost every instruction depends on the one or two before it (forwarding test).
        addi  x1, x0, 12        # x1 = 12
        addi  x2, x0, -5        # x2 = -5 (0xFFFFFFFB)
        add   x3, x1, x2        # 7          x2 forwarded from MEM, x1 from WB
        sub   x4, x1, x2        # 17
        and   x5, x1, x2        # 8
        or    x6, x1, x2        # 0xFFFFFFFF
        xor   x7, x1, x2        # 0xFFFFFFF7
        slt   x8, x2, x1        # 1  (-5 < 12 signed)
        sltu  x9, x2, x1        # 0  (0xFFFFFFFB is huge unsigned)
        andi  x10, x1, 7        # 4
        ori   x11, x1, 0x700    # 0x70C
        xori  x12, x1, -1       # 0xFFFFFFF3 (= NOT 12)
        slti  x13, x2, 0        # 1
        sltiu x14, x1, 13       # 1
        slli  x15, x1, 4        # 192
        lui   x16, 0x12345      # 0x12345000
        addi  x16, x16, 0x678   # 0x12345678  lui result forwarded into addi
        add   x17, x3, x3       # 14 (x3 now from register file, no hazard)
done:   jal   x0, done
