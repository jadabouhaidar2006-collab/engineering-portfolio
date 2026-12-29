# Robot simulator

`simulator.html` runs the real compiled `.hex` of each sketch on an emulated ATmega328P
(avr8js) and connects the emulated pins to a modelled car, HC-SR04 and SG90. Open it in any browser.

| File | What it is |
|---|---|
| `src/robot-sim.js` | Emulated Uno + pin wiring + car/sensor/servo physics |
| `src/world.js` | The 4 test arenas |
| `src/ui.js`, `src/template.html` | The live page |
| `src/headless.js` | Batch test without graphics |
| `build.js` | Bundles everything into `simulator.html` |

After changing a sketch, recompile and rebuild (run these from this folder):

```powershell
arduino-cli compile --fqbn arduino:avr:uno --output-dir build ..\obstacle_robot_final
```
```powershell
node src/headless.js 90 1,2,3 final
```
```powershell
node build.js
```

The car model's numbers (speed, turn rate, motor lag, sensor noise) are assumptions listed at the bottom of the page. Real motors and floors differ, so still calibrate `MS_PER_DEG` and the trims on the real car.
