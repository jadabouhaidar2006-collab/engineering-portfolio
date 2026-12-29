% PART A - given values (Chapter 5, Lecture 1: natural and flat-top PAM)
A  = 1;       % amplitude of w(t) = A cos(2 pi fm t)   (V)
fm = 1e3;     % message frequency, B = fm               (Hz)
fs = 8e3;     % sampling frequency, Ts = 1/fs           (Hz)
d  = 0.25;    % duty cycle d = tau/Ts
fc = 1.5e3;   % LPF cutoff, B < fc < fs - B (6th-order Butterworth)   (Hz)
