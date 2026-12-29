% PART D - given values (Chapter 5, Lectures 1-3: the complete PCM link)
A    = 1;      % amplitude of w(t) = A cos(2 pi fm t)   (V)
fm   = 1e3;    % message frequency                      (Hz)
fs   = 8e3;    % sampling frequency                     (Hz)
d    = 0.25;   % duty cycle d = tau/Ts of the PAM pulses
n    = 4;      % bits per sample, M = 2^n levels
mu   = 255;    % mu-law parameter
Xmax = 1;      % quantizer range Xmin ... Xmax          (V)
Xmin = -1;
fc   = 1.5e3;  % receiver LPF cutoff, B < fc < fs - B (6th-order Butterworth)   (Hz)
samp  = 2;     % sampling:  1 = natural, 2 = flat-top
quant = 1;     % quantizer: 1 = uniform, 2 = mu-law      (C1 = 1,1   C2 = 1,2   C3 = 2,1   C4 = 2,2)
