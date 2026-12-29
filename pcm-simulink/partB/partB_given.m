% PART B - given values (Chapter 5, Lectures 2 and 3: uniform quantizer, mu-law companding, encoding)
A    = 1;      % amplitude of x(t) = A cos(2 pi fm t)   (V)
fm   = 1e3;    % message frequency                      (Hz)
fs   = 8e3;    % sampling frequency                     (Hz)
n    = 4;      % bits per sample, M = 2^n levels
mu   = 255;    % mu-law parameter
Xmax = 1;      % quantizer range Xmin ... Xmax          (V)
Xmin = -1;
