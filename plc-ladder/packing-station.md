# Packing Station: Ladder Program

8 networks, 1 internal memory bit (M0.0).

## I/O table

| Input | Addr | Meaning | Output | Addr | Meaning |
|---|---|---|---|---|---|
| Product | I0.0 | 4 containers aligned | Motor | Q0.0 | Infeed drive |
| Tray | I0.1 | Tray row under head | Conveyer | Q0.1 | Tray conveyor |
| C1B | I0.2 | Carriage at pickup | Stopper | Q0.2 | 1 = stopper retracts (lets containers pass) |
| C1F | I0.3 | Carriage at tray | C1 | Q0.3 | 1 = go to tray, 0 = return to pickup |
| C2Up | I0.4 | Head raised | C2 | Q0.4 | 1 = lower head, 0 = raise |
| C2Down | I0.5 | Head lowered | Vacuum | Q0.5 | Suction on |
| Vac_on | I0.6 | Vacuum confirmed | RotateCW | Q0.6 | Grip |
| CW | I0.7 | Gripper at CW | RotateCCW | Q0.7 | Release |
| CCW | I1.0 | Gripper at CCW | Index | M0.0 | "Tray must advance one row" |

## Cycle seen in the video

1. Infeed brings 4 containers to the pickup point; the stopper holds the rest.
2. Head lowers, vacuum on, gripper rotates CW, head rises with the row.
3. Carriage travels to the tray, head lowers, vacuum off, gripper rotates CCW, head rises.
4. Carriage returns; tray advances one row. After 4 rows (16 containers) the tray leaves and the next one comes in.

## Networks

```
Network 1 – Infeed
   Product    C2Up                     Motor
|----|/|-------| |---------+------------( )----|
                           |          Stopper
                           +------------( )----|

Network 2 – Vacuum
     C1B     C2Down                    Vacuum
|----| |-------| |---------+------------( )----|
    Vacuum   C2Down        |
|----| |-------|/|---------+

Network 3 – Grip
    Vac_on     CW                     RotateCW
|----| |-------|/|----------------------( )----|

Network 4 – Release
    Vacuum     CCW                   RotateCCW
|----|/|-------|/|----------------------( )----|

Network 5 – Vertical head C2
     C1B     Product     CW                C2
|----| |-------| |-------|/|----+---------( )----|
     C1F      Tray      CCW     |
|----| |-------| |-------|/|----+

Network 6 – Horizontal carriage C1
    Vac_on     CW       C2Up               C1
|----| |-------| |-------| |----+---------( )----|
      C1      C2Up              |
|----| |-------|/|--------------+

Network 7 – Index memory
     C1F      C2Up      CCW             Index
|----| |-------| |-------| |----+---------( )----|
    Index     Tray              |
|----| |-------| |--------------+

Network 8 – Tray conveyor
     Tray                            Conveyer
|----|/|-------+------------------------( )----|
    Index      |
|----| |-------+
```

## Network explanations

**N1 Infeed.** Feed while no row is ready AND the head is up (clearance). Motor and Stopper share one rung because they always switch together: when Product turns on, the motor stops and the stopper extends to hold back the next container.

**N2 Vacuum.** Turns on when the head reaches the bottom at the pickup (C1B · C2Down). The second branch is a seal-in that holds the vacuum as long as the head is NOT down. The next time the head is down is at the tray (C1F, so branch 1 is false) and the seal breaks there: that is the release. No reset coil is needed.

**N3 Grip.** Rotate CW only once vacuum is confirmed, and stop when CW is reached. Because of this, CW = 1 means "row is held" and the rest of the program can rely on it.

**N4 Release.** As soon as the vacuum is off, rotate back to CCW until CCW is reached. This also homes the gripper at power-up.

**N5 Head C2.** No memory needed: two position-based branches.
- At pickup: lower if a row is ready and the gripper is not gripping yet (/CW). When CW is reached the branch opens, so the head rises with the row.
- At tray: lower if the tray row is in place and the gripper is still loaded (/CCW). When CCW is reached (released), the head rises.

**N6 Carriage C1.** Branch 1 starts the move to the tray: row held (Vac_on · CW) and head up. Branch 2 holds C1 while the head is down at the tray, because Vac_on drops during the release. When the head is back up and empty, both branches are false, C1 = 0, and the carriage returns.

**N7 Index.** Set when the carriage is at the tray, head up, gripper released (= one row has been placed). It stays on while Tray still sees the filled row and drops by itself once the tray moves off that row.

**N8 Tray conveyor.** Run whenever no tray row is under the head (brings in a new tray, or carries a full tray out) OR when Index asks for a one-row step. It stops when Tray sees the next empty row. After the 4th row, the tray leaves and the conveyor keeps running until the next tray arrives, so no counter is needed.

## Assumptions

- C1 and C2 are single-solenoid valves with spring return (1 = to tray / down, 0 = back / up), as the descriptions in Packing.docx suggest.
- The Tray sensor turns on each time a tray row is under the head (the video shows the tray stepping forward one row after each drop).
- If the PLC powers up with the empty carriage parked at the tray, N7 will step the tray once. Start the machine with the carriage at the pickup.
