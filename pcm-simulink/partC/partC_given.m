% PART C - given values (Chapter 5, Lecture 3: quantization noise and SNR)
A    = 0.1;      % amplitude of x(t) = A cos(2 pi fm t)   (V)
fm   = 1e3;    % message frequency                      (Hz)
fs   = 8e3;    % sampling frequency                     (Hz)
n    = 4;      % bits per sample, M = 2^n levels
mu   = 255;    % mu-law parameter
Xmax = 1;      % quantizer range Xmin ... Xmax  (V = Xmax is the peak level in the SNR formula)
Xmin = -1;
