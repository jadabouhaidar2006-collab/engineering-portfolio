# Waste-powered fuel cell

A design for a cell in which bacteria turn farm waste into electricity, by a team of four in Spring 2026.
My part was the automation and the sensors.

![The loop: bacteria eat waste, the voltage drops when food runs out, an ESP32 opens a valve, and fresh waste flows in](../images/fuel-cell-loop.png)

## How it runs itself

The voltage shows how well the bacteria are fed, so no extra probe is needed. When it falls below a set level, an
ESP32 opens a valve and fresh liquid waste flows in by gravity. The used liquid is collected and used again for
the next batch. The ESP32 also logs the readings over Wi-Fi, so the cell can be followed from anywhere.

## Made from waste too

| Part | Made from |
|---|---|
| Negative side | Used cigarette filters |
| Positive side | Watermelon rind |
| Membrane between them | Plant-based nanocellulose |
| Food for the bacteria | Liquid from stored animal feed (silage) |

The team estimated the cost at 70 to 83% below usual designs. This is a design study based on published research,
and the cell has not been built.
