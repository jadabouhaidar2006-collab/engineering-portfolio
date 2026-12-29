# Adaptive wind turbine

A small turbine that catches wind from any direction and changes shape to suit it. Designed and built as a
prototype by a team of five in Spring 2025.

![Seen from above: the blades reach 11.75 cm in weak wind and pull in to 8.75 cm in dangerous wind](../images/wind-turbine.png)

## The problem

Ordinary turbines must face the wind, make little power when it is weak, and shut down or break when it is too
strong. This one spins on a vertical axis, so it never has to turn to face the wind, and its blades move in and
out by 3 cm.

## The prototype

| Part | Job |
|---|---|
| Arduino Mega | Controls the blades |
| Two 12 V linear actuators | Push the blades out and pull them in |
| H-bridge motor driver | Lets the 5 V Arduino drive the 12 V actuators |
| Rotary encoder | Tells the Arduino which way to move the blades |
| PVC blades on a ball bearing | Catch the wind and spin |

[`blade_control.ino`](blade_control/blade_control.ino) is the code from the prototype: turning the encoder one way
extends both blades, and turning it the other way retracts them.

## Next step

The design calls for the blades to extend below 5 m/s and retract above 15 m/s on their own. The prototype
proves the moving blades. Reading the wind speed and acting on it is the part still to build.
