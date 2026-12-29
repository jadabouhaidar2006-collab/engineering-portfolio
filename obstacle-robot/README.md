# Obstacle-avoiding robot

![The finished robot](../images/robot.jpg)

Four-wheel-drive robot built by a team of three: Arduino Uno, L298N motor
driver, five HC-SR04 ultrasonic sensors and one SG90 servo.

- The servo turns the top sensor to find the direction with the most room.
- A low front sensor catches short obstacles, and two corner sensors steer away without stopping.
- The rear sensor is checked before every reverse.
- Three avoidances in a short time trigger a 180 degree turn, to get out of corners.

`Microlab_5Sensor/` is the final sketch. `simulator/` runs earlier, one-sensor versions of the compiled
firmware on an emulated Uno: download `simulator/simulator.html` and open it in a browser.

![The simulator running](../images/robot-simulator.png)

## Wiring

![Wiring diagram](../images/robot-wiring.png)
