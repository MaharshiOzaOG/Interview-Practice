# CPU timing design

[Study index and the four coding mantras](README.md) · [Low-power companion](low-power.md) · [Franzon’s timing lecture](https://paulfranzon.com/wp-content/uploads/2024/06/timing.pdf)

**Start with two questions.** When is the *last* instant that this instruction’s data may arrive? That gives setup. When is the *first* instant that the following instruction may disturb it? That gives hold. For ordinary same-edge, single-cycle flip-flop paths, **setup uses maximum delay and hold uses minimum delay**. With different clock arrivals or constraints, rank paths by slack. Gate count alone can pick the wrong critical path.

## Slides 1–14 · Registers and the clock that reaches them

Slides 1–8 introduce the design discipline. Sketch the state elements, combinational work per stage, and active edge. For a CPU bypass network, draw the producer flop, tag comparison, priority select, data mux, wire to the ALU, and consumer flop. Mark which cycle owns the producer’s tag and data. A passing zero-delay RTL simulation tells you the cycle logic is plausible. STA asks whether physical arrivals fit those cycles.

Slides 9–10 turn this sketch into paths. The path with the least setup slack sets the single-cycle frequency limit under its constraints. An ALU carry chain may dominate, or a short logical function driving a distant consumer can dominate. Synthesis can restructure logic. It needs architectural permission to add a visible cycle to a dependency.

### Slides 11–14 · Clock tree synthesis (CTS)

One root drives thousands of clock pins through branches. Wire resistance and capacitance, sink pin loads, buffer drive, input slew and placement all contribute delay. A perfectly symmetric drawing can have unequal electrical loads. CTS typically builds a tree after placement and before final routing. Post-route extraction reveals the wire RC the finished network actually sees.

| Quantity | Where to put the probes | What the number means |
|---|---|---|
| Insertion delay | Root and one sink, same source edge | Time taken to deliver the clock to that sink. |
| Skew | Two sinks, same source edge | Difference between their arrival times. Use capture minus launch below. |
| Jitter | One sink over successive edges | Variation in edge timing. Period jitter compares one measured period with nominal. |
| Slew | One transition at one sink | Time for voltage to travel between two specified threshold levels. This is the rise/fall duration you described. |

![Two clock waveforms labeled with times at each sink](figures/clock-edges.svg)

**How to balance a tree.** Cluster nearby sinks, limit each branch’s load and fanout, size or insert clock buffers, and route branches with comparable electrical delay. An H-tree gives identical geometric distances in an ideal symmetric floorplan. Macros, obstructions, gated subtrees and unequal loads break that symmetry. Verify insertion delay, pairwise skew on timed paths, slew, capacitance, pulse width, gating checks and clock power across modes and corners. Global skew compares extreme sinks. Path-local skew between communicating flops determines that path’s timing. Useful skew deliberately shifts capture time and consumes margin on neighboring paths.

**Drill · Both sinks arrive 300 ps later after CTS. Did setup lose 300 ps?** If both move equally and other delays stay fixed, their difference is unchanged. The same-domain flop-to-flop budget is unchanged. An externally timed interface with an independently fixed reference can see the full shift.

## Slides 16–23 · One timeline for both skew signs

A flip-flop is characterized with an input stability window around its sampling edge. If D changes inside that window, Q can capture the old or new bit, or resolve late. A timing report with negative slack means guaranteed operation has been lost under the modeled conditions. A failure can depend on the data pattern and operating corner. RTL waveforms seldom reveal the analog resolution.

For a bus changing from 0111 to 1000, different bits can capture different generations and create 0000 or 1111. Each sampled bit can eventually settle to a legal voltage while the word is still incorrect. If a valid signal and its payload travel on different paths, a consumer can act on the wrong instruction even when valid itself is stable.

### Derive the equations from edge times

Take the launch clock edge as time zero. Define $S=L_C-L_L$, where $L_C$ and $L_L$ are the capture and launch clock insertion delays. Positive $S$ means **capture is later**. For the same nominal source edge, capture is at $S$. Next cycle’s capture is at $T+S$. Assume a single-cycle path and repeatable nominal skew. Use separate, nonnegative residual uncertainty margins $U_s,U_h$.

| Check | Physical requirement | Slack (pass when ≥ 0) |
|---|---|---|
| Setup, next edge | Latest data must arrive by capture minus setup and margin. | $T+S-t_{su}-U_s-(t_{cq,max}+d_{max})$ |
| Hold, same edge | Earliest new data must arrive after capture plus hold and margin. | $t_{cq,min}+d_{min}-(S+t_h+U_h)$ |

**Why the signs differ.** Move the capture edge 30 ps to the right. You gain 30 ps to deliver the current result, but you must protect the previous result for another 30 ps. If the only information is a bound $|S|\le B$, pick $S=-B$ for setup and $S=+B$ for hold. That gives the lecture’s positive worst-case penalty in both required budgets. If STA already propagates clock arrival effects, include only the appropriate remaining uncertainty. Charging the same skew twice invents a violation.

### Slide 32 · Work the NOR example

The longest route has two gates at 3 ns each. The shortest relevant route has one at 1 ns. Clock-to-Q ranges from 3 to 5 ns, setup is 1 ns, hold is 2 ns and skew magnitude is bounded by 1 ns.

- **Setup:** Early capture is adverse. Minimum period is $5+2(3)+1+1=13$ ns, giving about **76.9 MHz**.
- **Hold:** Late capture is adverse. Earliest new data arrives at $3+1=4$ ns. Protection must last $2+1=3$ ns. **Hold slack is +1 ns.**
- **Interview trap:** Using two NORs on the hold check would credit delay the shortest path never experiences. Typical delays answer neither worst-case question.

### Original drill · Fix hold without losing setup

A CPU issue-valid path has $T=800$ ps, $S=+50$ ps, $t_{cq,max/min}=65/25$ ps, $d_{max/min}=685/30$ ps, $t_{su}=55$ ps, $t_h=20$ ps and $U_s/U_h=15/5$ ps. Which check fails? Would a slower clock help?

<details><summary>Work the two deadlines, then choose the repair</summary>

Latest arrival is 750 ps. Setup deadline is $800+50-55-15=780$ ps, so slack is **+30 ps**. Earliest arrival is 55 ps. Same-edge protection lasts $50+20+5=75$ ps, so hold slack is **−20 ps**. Increasing the period moves only the next edge. Fix the early path, for example with a branch-local delay cell. If it adds 24 ps minimum and 28 ps maximum, hold becomes **+4 ps** and setup **+2 ps**. A cell adding 40 ps maximum would break setup. Check every affected endpoint and corner.

</details>

**Variation · Can skew alone fix both?** Before the repair, moving capture 20 ps earlier would bring hold to zero and leave 10 ps setup slack in this example. That capture flop also *launches* the next stage. An earlier launch moves the downstream stage’s earliest data earlier and may break its hold. Inspect fan-in and fan-out before choosing useful skew.

## Slides 25–30 · Latches and cycle stealing

A positive-level latch opens when its enable goes high. While open, D can propagate to Q after a D-to-Q delay. At the falling edge it closes and retains the value. Setup and hold apply around **closing**. If D is already waiting when the latch opens, account for opening-clock-to-Q. If D arrives during transparency, account for D-to-Q. Use the relevant timing arc once.

Slides 26–28 exploit the distance between opening and closing. A stage that misses the nominal opening boundary can still deliver data before the close-minus-setup deadline. Its successor starts later and has less time remaining. Slide 27’s extra high-time term uses the **minimum guaranteed transparent time** when extending the setup budget. Slide 28 shows successive long stages drawing from one finite allowance. A downstream stage can take a nominal period if the accumulated lateness still fits the downstream deadline. In a repeated pipeline or feedback loop, stage delays cannot exceed the sustained time budget indefinitely.

![Latch opening, arrival, closing deadline and next-stage deadline](figures/latch-window.svg)

**Drill · Where did the borrowed time go?** Use the diagram. A latch opens at 500 ps, closes at 700 ps and needs 20 ps setup. D arrives at 560 ps. D-to-Q is 15 ps. The following register’s D deadline is 1000 ps, with its setup already deducted. How much logic fits after the latch?

<details><summary>Solution and two failure modes</summary>

The latch’s latest legal input is **680 ps**. Arrival at 560 ps borrows **60 ps** past opening and still has **120 ps** of local setup slack. Q is valid at 575 ps, leaving **425 ps** for downstream logic. A 430 ps block misses by 5 ps even though the latch passes setup comfortably. An arrival at 685 ps violates the latch itself by 5 ps. Speeding up only the downstream block cannot cure that local failure.

</details>

**Slide 29 · Why is latch hold harder?** Two active-high latches on the same phase may be transparent simultaneously. A *new* value launched as the first opens can race through the second before it closes on the *old* value. For this topology, measure from launch opening. Require earliest new arrival ≥ latest capture close + hold margin. With 200 ps worst-case high width, +20 ps capture skew and 10 ps hold, new data must wait at least **230 ps**. If opening-to-Q minimum plus logic minimum is 185 ps, the path fails by **45 ps**. The maximum high width is adverse for this check. The minimum width is adverse for available setup borrowing.

**Drill · Does widening the transparent phase cure a slow path?** It can move its closing deadline later, but increases the race-through window for a short path. Recheck duty-cycle distortion, pulse-width and neighboring stages. Opposite-phase latches with guaranteed non-overlap or targeted minimum delay can protect short paths. Use the actual phase waveform when calculating either check. A latch-based design requires deliberate phase constraints and STA that models borrowing.

## Slides 34–45 · Make a slow CPU stage faster

| Slides | What the example teaches | Interview application |
|---|---|---|
| 34 | A stronger output driver can charge a load faster. A first-order intuition is delay proportional to effective resistance times capacitance. | Upsizing a select buffer adds input capacitance to the preceding decoder. Check both arcs and power. |
| 36–38 | FO4 is the delay of a reference inverter driving four equivalent inverter inputs. It gives a convenient unit for logic-depth estimates. | For a 600 ps period, 120 ps sequential/clock overhead and a characterized 20 ps FO4, the rough logic budget is 24 FO4. Routed wires and actual cells can dominate. |
| 39 | Three serial compare-select operations at 10 FO4 each plus 4 FO4 overhead give 34 FO4. | Identify the dependency chain before changing the code. |
| 40–42 | Partition into one comparator per stage. Period becomes 14 FO4, for a throughput gain of 34/14 ≈ 2.43× on independent inputs after fill. | Match bypassed operands and tags with delay registers. Three stages take 42 FO4 end-to-end versus 34 originally, on this simplified model. |
| 43 | Pairwise maxima of (A,B) and (C,D) can run concurrently. A final compare gives two levels and 24 FO4, still using three comparators. | A balanced reduction changes logic depth without adding a cycle. Verify tie priority if the winning index is observable. |
| 44–45 | Moving an internal register can change a 25/10 FO4 partition into 20/15. Including 4 FO4 overhead changes the period from 29 to 24. | Retiming preserves the intended interface behavior only when parallel paths, initialization and controls are accounted for. |

**Drill · Can the storage-only registers on slide 41 be removed?** Feed tuple X and tuple Y in consecutive cycles. If stage one forwards the partial maximum of X but the unregistered fourth operand now belongs to Y, the circuit combines two different tuples. Delay every side input by its matching stage count. In a CPU include valid, destination tag, exception bits and kill information. Under stalls the aligned bundle must hold together.

**Drill · Pipeline or parallelize an issue selector?** A chain picks the oldest of eight ready entries. A tournament tree cuts comparison depth from seven to three using seven comparisons, assuming a consistent age ordering. Carry the valid bit, age and winning index together. If registered halfway, throughput can still be one winner per cycle, but issuing a newly woken dependent instruction may take another cycle. Measure $IPC\times f$ on dependent code. A clock-rate gain can coexist with a throughput loss.

**Drill · Retiming across a mux.** A stage computes two candidates, chooses by `sel`, then registers the winner under `advance`. You move the register to each mux input. Is that equivalent?

<details><summary>Counterexample and repair</summary>

On edge n the original captures A because sel=0. If live sel becomes 1 immediately afterward, a mux behind two candidate registers can expose B during that same cycle. Register sel with the candidates under the same enable, or prove it is held throughout the observation interval. Match reset values, valid and stall behavior and use sequential equivalence across stalls and flushes. The move can duplicate flops and increase clock energy even while the critical path shrinks.

</details>

**Drill · Improve setup at the lowest energy cost.** A wakeup path report shows 65% net delay on a distant broadcast, with slack to most local sinks. Adding a faster comparator improves only a small part of the path. Try local buffering for distant loads, placement changes or clustered comparison. Compare extracted worst slack, hold and energy per issued instruction. If partitioning adds a wakeup cycle, rerun an IPC-sensitive workload.

## Slides 47–48 and 54 · Close timing on the implementation

1. **Constrain the design.** Define actual clocks and waveforms, interface delays, operating modes and justified exceptions. Check for unconstrained paths. A clean slack report can simply mean a missing clock.
2. **Synthesize and inspect.** Read a failing max- or min-delay report from launch clock to capture clock. Split clock, cell and net contributions. Decide whether the issue is logic depth, fanout, placement, or a bad constraint.
3. **Propagate the clock after CTS.** Replace idealized arrivals with the implemented tree. Examine skew and short data paths. Repair locally where possible.
4. **Sign off with extracted parasitics.** Analyze the routed netlist with library timing, constraints and RC data such as SPEF. Inspect setup and hold over required modes, voltage points and process/temperature corners. Fast/slow labels are heuristics. The limiting corner follows the characterized data and path.
5. **Recheck after each fix.** Report worst negative slack, total negative slack and number of failing endpoints per check and scenario. Check functional equivalence when changing logic or sequential boundaries.

**Closing question · Functional simulation passes at every DVFS point, but silicon fails only on wake at the high-frequency point. Where do you start?** Reconstruct the first failing edge. Confirm the clock did not accelerate before the supply was valid, reset/restore completed, and isolation released in order. Inspect first-pulse width and clock-gate enable timing. Then check max and min STA at the actual operating point, including the wake control path and possible voltage droop. This distinguishes a sequencing failure from a steady-state datapath failure and tells you what waveform or timing report would falsify each hypothesis.
