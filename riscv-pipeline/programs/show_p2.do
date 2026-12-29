# For each clock tick, prints the instruction whose result shows up in the register list at that time.
set names(1) "addi x1, x0, 100"
set names(2) "addi x2, x0, 42"
set names(3) "lw   x3, 0(x1)"
set names(4) "add  x4, x3, x3"
set names(5) "lw   x5, 4(x1)"
set names(6) "lw   x6, 8(x1)"
set names(7) "addi x7, x6, 1"
set names(8) "lw   x8, 0(x1)"
set names(9) "addi x9, x0, 3"
set names(10) "add  x10, x8, x9"
set stores(25) "sw   x2, 0(x1)"
set stores(26) "sw   x1, 4(x1)"
set stores(27) "sw   x5, 8(x1)"
set addr(25) 100
set addr(26) 104
set addr(27) 108
restart -f
puts ""
puts "TICK |  TIME  | INSTRUCTION                | OUTPUT"
puts "-----+--------+----------------------------+--------------------------------"
set prevmem(25) 0
set prevmem(26) 0
set prevmem(27) 0
set pend ""
for {set t 1} {$t <= 23} {incr t} {
  run 10ns
  set tm [expr {$t*10}]
  set printed 0
  if {$pend != ""} {
    puts [format "%4d | %3d ns | %-26s | %s" $t $tm [lindex $pend 0] [lindex $pend 1]]
    set printed 1
  }
  set pend ""
  if {[examine -unsigned /tb_ex/dut/reg_writeW] == 1 && [examine -unsigned /tb_ex/dut/rdW] != 0} {
    set rd [examine -unsigned /tb_ex/dut/rdW]
    if {[info exists names($rd)]} {
      set pend [list $names($rd) "register x$rd becomes [examine -unsigned /tb_ex/dut/resultW]"]
    }
  }
  foreach a {25 26 27} {
    set v [examine -unsigned /tb_ex/dut/b2v_u_dmem/ram\[$a\]]
    if {$v != $prevmem($a)} {
      puts [format "%4d | %3d ns | %-26s | memory at address %d becomes %s" $t $tm $stores($a) $addr($a) $v]
      set prevmem($a) $v
      set printed 1
    }
  }
  if {!$printed} { puts [format "%4d | %3d ns | (nothing new this tick)" $t $tm] }
}
puts ""
set final "FINAL REGISTERS:"
foreach r {1 2 3 4 5 6 7 8 9 10} { append final "  x$r=[examine -unsigned /tb_ex/dut/b2v_u_rf/regs\[$r\]]" }
puts $final
