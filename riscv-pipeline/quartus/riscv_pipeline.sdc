# Timing constraint: the processor clock is 50 MHz (20 ns period), the usual
# on-board oscillator on Intel/Terasic boards. Without this file Quartus assumes 1 GHz.
create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty
