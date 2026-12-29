# Program 3 - A loop (sum of 1..10) and every branch type, taken and not taken.
# x20 counts how many branch checks passed (should end at 12); x31 = -1 means failure.
        addi  x1, x0, 0         # sum
        addi  x2, x0, 1         # i
        addi  x3, x0, 11        # limit
loop:   add   x1, x1, x2        # sum += i
        addi  x2, x2, 1         # i++
        blt   x2, x3, loop      # taken 9 times, then falls through -> x1 = 55
        addi  x4, x0, 7
        addi  x5, x0, -3
        beq   x4, x5, fail      # not taken
        addi  x20, x20, 1
        beq   x4, x4, t1        # taken
        jal   x0, fail
t1:     addi  x20, x20, 1
        bne   x4, x4, fail      # not taken
        addi  x20, x20, 1
        bne   x4, x5, t2        # taken
        jal   x0, fail
t2:     addi  x20, x20, 1
        blt   x4, x5, fail      # 7 < -3 false  -> not taken
        addi  x20, x20, 1
        bge   x5, x4, fail      # -3 >= 7 false -> not taken
        addi  x20, x20, 1
        bge   x4, x5, t3        # 7 >= -3 taken
        jal   x0, fail
t3:     addi  x20, x20, 1
        bltu  x5, x4, fail      # 0xFFFFFFFD < 7 unsigned false -> not taken
        addi  x20, x20, 1
        bltu  x4, x5, t4        # 7 < 0xFFFFFFFD unsigned taken
        jal   x0, fail
t4:     addi  x20, x20, 1
        bgeu  x4, x5, fail      # not taken
        addi  x20, x20, 1
        bgeu  x5, x4, t5        # taken
        jal   x0, fail
t5:     addi  x20, x20, 1
        bge   x4, x4, t6        # equal counts as >=, taken
        jal   x0, fail
t6:     addi  x20, x20, 1
        jal   x0, done
fail:   addi  x31, x0, -1
done:   jal   x0, done
