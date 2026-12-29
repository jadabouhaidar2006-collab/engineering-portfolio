![Jad Abou Haidar, Computer Engineering student at the University of Balamand. Beside the name, a chart of eight instructions moving through a five-stage processor.](images/banner.png)

I build things, then check that they really work. My strongest areas are cybersecurity, Linux and automation.

The chart above is a real run of [my team's RISC-V processor](riscv-pipeline/): one row per instruction,
one column per clock cycle. The two orange cells are the processor waiting for data to load.

## Working on now: a rescue robot

A six-wheel robot that enters collapsed buildings so rescue workers don't have to. It looks for survivors in
several ways at once: camera, body heat, radar and sound. The design was defended in December 2026, and building
the prototype is next. Senior project, team of three.

## What I can do, and the proof

| Skill | Project |
|---|---|
| Find security holes and explain how to fix them | [Web security test](web-security-test/): four vulnerabilities on a Linux server, each with its fix |
| Write Python tools with automated tests | [Moodle dashboard](balamand-tracker/): collects courses and deadlines, covered by 15 tests |
| Build and debug a working machine | [Obstacle-avoiding robot](obstacle-robot/): five distance sensors, plus a simulator that runs the real firmware |
| Design digital hardware | [RISC-V processor](riscv-pipeline/): 25 instructions, passes all seven test programs |
| Program industrial control | [PLC ladder programs](plc-ladder/): a packing station and a stamping station |
| Write firmware in C | [Exam room timer](exam-timer-pic18/): countdown with pause, warning and extra time |
| Model and measure a system | [PCM in Simulink](pcm-simulink/): a signal sampled, sent as bits and rebuilt |
| Automate repetitive work | [Video clip tools](video-clip-tools/): cut, subtitle and compress clips with Python |

| Robot | Dashboard | Security test |
|---|---|---|
| ![Four-wheel robot with five ultrasonic sensors](images/robot.jpg) | ![Dashboard showing the Fall 26/27 courses](images/balamand-tracker.png) | ![Test page after a SQL injection, 40 records found](web-security-test/screenshots/sqli_header_browser.png) |

The robot, processor and PCM projects were done in teams of three, and the exam timer in a team of two.
Most projects were built with AI-assisted development (Claude Code).
