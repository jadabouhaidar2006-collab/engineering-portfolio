# Program 4 - Function calls with jal (call) and jalr (return).
# square(n) computes n*n by repeated addition; called twice.
        addi  x10, x0, 6        # argument n = 6
        jal   x1, square        # call: x1 = return address
        addi  x11, x10, 0       # x11 = 36
        addi  x10, x0, 9        # n = 9
        jal   x1, square
        addi  x12, x10, 0       # x12 = 81
        add   x13, x11, x12     # 117
        addi  x5, x0, tail      # x5 = address of the tail function (label -> number)
        jalr  x1, 0(x5)         # indirect call through a register
        addi  x15, x14, 1       # 501
        jal   x0, done
square: addi  x6, x0, 0         # result = 0
        addi  x7, x10, 0        # counter = n
sq_lp:  add   x6, x6, x10       # result += n
        addi  x7, x7, -1
        bne   x7, x0, sq_lp
        addi  x10, x6, 0        # return value in x10
        jalr  x0, 0(x1)         # return
tail:   addi  x14, x0, 500
        jalr  x0, 0(x1)
done:   jal   x0, done
