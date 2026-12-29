# PCM system in Simulink

Pulse-code modulation: how an analog signal is sampled, rounded to levels, sent as bits and rebuilt.
Each `partX_given.m` holds the given values, and the model loads it when it starts.

| Part | Topic |
|---|---|
| A | Natural and flat-top sampling, with recovery of the signal |
| B | Uniform and mu-law quantization, 2 to 12 bits |
| C | Quantization noise and signal-to-noise ratio against theory |
| D | The complete chain, transmitter to receiver |

Needs MATLAB and Simulink R2026b. Part A also needs the DSP System Toolbox.
