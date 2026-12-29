# Program 5 - Forwarding priority: when the instructions in MEM and WB both write the
# register that EX reads, the value must come from MEM (the newer one), not from WB.
        addi  x1, x0, 1
        addi  x1, x0, 2
        add   x2, x1, x1        # 4   MEM holds x1 = 2, WB holds x1 = 1 (wrong priority gives 2)
        addi  x3, x0, 5
        addi  x3, x3, 5
        sub   x4, x3, x1        # 8   x3 = 10 from MEM, x3 = 5 in WB (wrong priority gives 3)
done:   jal   x0, done
