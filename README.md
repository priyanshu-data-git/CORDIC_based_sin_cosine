# CORDIC Sine and Cosine (Full Circle) in Verilog

**RTL Rush 2026 · Problem 01 · Avishkar · Electronics Society, MNNIT Allahabad**
**Team:** TEAM ALPHA (B.Tech 2nd year)

An iterative CORDIC engine that takes an angle and returns its sine and cosine. It reuses **one shift-and-add stage**, performing one small rotation per clock. The bonus extension accepts any angle from **0° to 360°** using a quadrant mapper in front of the engine.

---

## Table of contents

- [Features](#features)
- [How it works](#how-it-works)
- [Number formats](#number-formats)
- [Architecture](#architecture)
- [Interface](#interface)
- [Timing and FSM](#timing-and-fsm)
- [Full-circle extension (bonus)](#full-circle-extension-bonus)
- [Repository structure](#repository-structure)
- [Simulation](#simulation)
- [Results](#results)
- [Limitations](#limitations)
- [Team](#team)

---

## Features

- Iterative architecture: one rotation stage reused every clock (no pipeline, no multiplier)
- Parameterised iteration count (`ITERATIONS`): 12 for the accuracy target, 8 for the speed comparison
- Control handshake: `start`, `busy`, `done` (`done` is a one-clock pulse)
- Full-circle input, 0° to 360°, with no extra clock for the quadrant handling
- Self-checking testbench that sweeps every integer degree and reports the worst error, the angle where it occurs and the clocks per result

---

## How it works

CORDIC rotates a vector by a sum of small fixed angles `atan(2^-i)`. Each step uses only shifts and adds. Starting from `x = K`, `y = 0` and `z = angle`, the iteration is:

```
d      = +1 if z >= 0, otherwise -1
x(i+1) = x(i) - d * y(i) * 2^-i
y(i+1) = y(i) + d * x(i) * 2^-i
z(i+1) = z(i) - d * atan(2^-i)
```

- `z` is the angle still left to rotate. Its sign decides the direction of the next rotation.
- Multiplying by `2^-i` is an arithmetic right shift (`>>>`).
- Every rotation stretches the vector slightly. The total gain is `1/K`, where
  `K = cos(atan(2^0)) * cos(atan(2^-1)) * ... = 0.607253`. Starting `x` at `K` cancels the stretch, so after the last iteration `x = cos(angle)` and `y = sin(angle)`.

---

## Number formats

| Quantity | Format | Example |
|---|---|---|
| Angle | Units of 1/256 degree | 30° = 30 × 256 = 7680 |
| Coordinates `x`, `y` | Signed 16-bit, 14 fractional bits (Q2.14) | 1.0 = 16384, 0.5 = 8192 |
| Start value of `x` | `round(0.607253 × 16384)` | **9949** |
| Output | Divide by 16384 | `x_out / 16384.0` = cosine |

Angle table: `round(256 × atan(2^-i))` in degrees.

| i | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| LUT | 11520 | 6801 | 3593 | 1824 | 916 | 458 | 229 | 115 | 57 | 29 | 14 | 7 |

One LSB of the output is 1/16384 ≈ 0.000061, well below the 0.002 error limit.

---

## Architecture

```
                 +-----------------+      +----------------------+
 angle_in ------>| Quadrant mapper |----->| z_reg                |
 (17 bits)       | (combinational) |      | x_reg (starts 9949)  |--> One rotation stage --> Sign fix --> x_out, y_out
                 +-----------------+      | y_reg (starts 0)     |    (shift + add/sub)     (by quadrant)
                                          +----------------------+          ^
                                                                            |
                          Iteration counter ----> Angle LUT ----------------+
                          FSM (IDLE / COMPUTE) ---> busy, done
```

- **Quadrant mapper:** folds the 0°–360° input into 0°–90° and remembers the quadrant.
- **Rotation stage:** one combinational block; the iteration counter selects the shift amount and the LUT entry.
- **Sign fix:** on the last iteration, negates `x` and/or `y` according to the quadrant.
- **FSM:** two states, `IDLE` and `COMPUTE`.

---

## Interface

Module `complete_cordic` (full circle):

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | Clock |
| `rst_n` | in | 1 | Active-low asynchronous reset |
| `start` | in | 1 | Pulse for one clock to begin; the angle is latched on this edge |
| `angle_in` | in | 17 | Unsigned angle, degrees × 256 (0 to 92160) |
| `x_out` | out | 16 (signed) | Cosine, Q2.14 |
| `y_out` | out | 16 (signed) | Sine, Q2.14 |
| `busy` | out | 1 | High while iterating |
| `done` | out | 1 | One-clock pulse when `x_out`/`y_out` are valid |

Parameters: `DATA_WIDTH` (keep at 16) and `ITERATIONS` (12 or 8, maximum 12).

Instantiation:

```verilog
complete_cordic #(
    .DATA_WIDTH(16),
    .ITERATIONS(12)
) u_cordic (
    .clk(clk), .rst_n(rst_n), .start(start),
    .angle_in(angle_in),
    .x_out(x_out), .y_out(y_out),
    .busy(busy), .done(done)
);
```

Usage: hold `angle_in` stable, pulse `start` for one clock while `busy` is low, then wait for `done`. Read `x_out` and `y_out` while `done` is high.

---

## Timing and FSM

```
IDLE --(start)--> COMPUTE --(last iteration)--> IDLE
```

| Step | Clocks |
|---|---|
| Load edge: `start` is seen, angle latched, `x = 9949`, `y = 0` | 1 |
| Compute: one iteration per clock | `ITERATIONS` |
| `done` pulses when the last iteration completes | |

The testbench reports **12 clocks per result** at 12 iterations and **8** at 8 iterations. These are the compute clocks, counted after the load edge. The quadrant mapping adds no extra clock.

---

## Full-circle extension (bonus)

CORDIC only converges for angles up to about ±99.9°, so the input is folded into 0°–90° first and the signs are corrected after the last iteration.

| Quadrant | Input angle | Sent to engine | cos sign | sin sign |
|---|---|---|---|---|
| Q1 | 0° to 90° | angle | + | + |
| Q2 | 90° to 180° | 180° − angle | − | + |
| Q3 | 180° to 270° | angle − 180° | − | − |
| Q4 | 270° to 360° | 360° − angle | + | − |

Thresholds in 1/256° units: 90° = 23040, 180° = 46080, 270° = 69120, 360° = 92160. A negative angle `-a` is entered as `360 - a`.

---

## Repository structure

The repository contains the complete full-circle design: the CORDIC engine and the quadrant mapper are in a single module. The file is named `cordic.v`, but the module inside it is called `complete_cordic`. Verilog does not require the two names to match, and the testbench instantiates the module name.

```
.
├── cordic.v                 # full-circle design (contains module complete_cordic)
├── tb/_cordic.v             # self-checking testbench
├── CORDIC_TEAM_ALPHA.pptx   # presentation
├──screenshot of output waveform
└── README.md
```

---

## Simulation

### Vivado (XSim)

1. Create a project and add `rtl/cordic.v` as a design source (its module is `complete_cordic`).
2. Add `tb/tb_complete_cordic.v` as a simulation source and set `tb_complete_cordic` as the top module.
3. Run Behavioral Simulation, then **Run All**. The testbench ends with `$finish` and prints the final report in the Tcl console.

### Icarus Verilog

```bash
iverilog -g2012 -o sim rtl/cordic.v tb/tb_complete_cordic.v
vvp sim
```

### Changing the iteration count

Set `ITERATIONS` in the testbench (`localparam ITERATIONS = 12;`). The testbench passes it to the design, so one change is enough. Use 12 for the accuracy test and 8 for the comparison.

### What the testbench does

- Loops over every integer degree from 0 to 360 (361 angles)
- Drives `angle_in = degrees × 256`, pulses `start`, waits for `done` (100-clock timeout)
- Converts the outputs with `/ 16384.0` and compares them with `$cos` and `$sin`
- Tracks the worst cosine and sine errors, the angles where they occur, and the clocks per result
- Prints `FAIL` for any angle above the 0.002 limit and a final PASS/FAIL report

---

## Results

Full-circle design, 361 angles (0° to 360°), error limit 0.002.

| Metric | 12 iterations | 8 iterations |
|---|---|---|
| Clocks per result | 12 | 8 |
| Worst cosine error | 0.000527 (at 303°) | 0.007383 (at 286°) |
| Worst sine error | 0.000658 (at 188°) | 0.007383 (at 196°) |
| Angles over 0.002 | 0 of 361 | 265 of 361 |
| Meets 0.002 limit | Yes | No |

- The 0.002 limit is required at 12 iterations. The 8-iteration run is reported for the accuracy-versus-speed comparison.
- Mirror angles fold to the same reduced angle and have the same error (for example 57°, 123°, 237° and 303°), so the reported "worst angle" is one of several equal cases.
- The error comes from the limited number of iterations (the last unused angle step is about 0.028° at 12 iterations and 0.45° at 8), the 1/256° rounding of the angle table, and fixed-point truncation in the shifts.

---

## Limitations

- Input is unsigned, 0° to 360°. Inputs above 360° are not supported; the current RTL treats them as 0°.
- `ITERATIONS` cannot exceed 12 because the angle table has 12 entries.
- The table and the start value `9949` are written for `DATA_WIDTH = 16`.
- Not pipelined: one result every `ITERATIONS + 1` clocks (counting the load edge).

---
**TEAM ALPHA**, B.Tech 2nd year, MNNIT Allahabad
Built for **Avishkar**, organised by the **Electronics Society, MNNIT Allahabad** (RTL Rush 2026).

---

## License

Add a license of your choice (for example MIT) before publishing.
