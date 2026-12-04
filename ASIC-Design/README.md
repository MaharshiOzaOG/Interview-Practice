# ASIC design interview practice

**CPU low-power design and timing** · A whiteboard guide for Qualcomm CPU low-power design interview preparation. The practice questions are original scenarios built around Paul Franzon’s NCSU lectures.

| Start with a question | Study chapter | Jump to the lecture |
|---|---|---|
| If I halve core frequency, what happens to joules per retired instruction? | [Power equations, DVFS and deadlines](low-power.md#derive-it-once) | [Power, slide 9](https://paulfranzon.com/wp-content/uploads/2024/06/LowPower.pdf#page=9) |
| When should a CPU unit stay clock-gated, retain state or switch off? | [Idle states and sleep transistors](low-power.md#sleep-transistors-and-state) | [Power, slide 13](https://paulfranzon.com/wp-content/uploads/2024/06/LowPower.pdf#page=13) |
| Why does an unselected adder still consume power? | [Tiny RTL and activity-counting exercises](low-power.md#tiny-rtl-drill-1--can-the-sum-toggle-during-bypass) | [Power, slide 24](https://paulfranzon.com/wp-content/uploads/2024/06/LowPower.pdf#page=24) |
| Why can the same skew help setup and hurt hold? | [Clock diagrams, signed equations and worked examples](timing.md#derive-the-equations-from-edge-times) | [Timing, slide 20](https://paulfranzon.com/wp-content/uploads/2024/06/timing.pdf#page=20) |
| Where does the next stage lose time when a latch borrows? | [Latch timing and race-through](timing.md#slides-2530--latches-and-cycle-stealing) | [Timing, slide 27](https://paulfranzon.com/wp-content/uploads/2024/06/timing.pdf#page=27) |
| Would you restructure the logic, move a register or add a stage? | [FO4, parallelism and retiming](timing.md#slides-3445--make-a-slow-cpu-stage-faster) | [Timing, slide 39](https://paulfranzon.com/wp-content/uploads/2024/06/timing.pdf#page=39) |

## Four coding mantras across modules

The timing lecture collects four course-wide rules on slide 2. Apply each to the smallest block you can draw, then repeat at its interface. [Timing, slide 2](https://paulfranzon.com/wp-content/uploads/2024/06/timing.pdf#page=2)

| Course idea | What the professor wants you to decide | What students often miss | CPU example |
|---|---|---|---|
| Choose a single clock and active edge per ordinary sequential module, using flops | Make the launch and capture relationship explicit. Give each stage a defined cycle boundary. | Introducing a falling-edge register to “get more time” can create a half-cycle path. Incomplete combinational assignments can silently introduce a latch. | Use an enable on the issue-stage registers. When physical clock gating is intended, use the supported clock-gating flow and time the gate. |
| Design the hardware before writing RTL | Draw registers, combinational cones, handshakes and the cycle-by-cycle protocol before choosing syntax. | Two lines in an always block can describe two parallel arithmetic units. A procedural statement count says little about latency or energy. | For a multiply, mark issue acceptance, operand capture, kill and writeback. Decide which stage owns each valid bit. |
| Infer hardware from observable behavior | Ask when each signal may change and when it must remember a value. | An if with no else in a clocked process describes hold on that edge. The same missing assignment in intended combinational logic can require storage. | An enable that holds a result flop still allows its combinational input cone to switch. |
| Distinguish control decisions from data movement | Name the conditions for accept, hold, select, flush and wake. Show which wide operations each condition authorizes. | Putting control and data in separate source files does little if their enables refer to different transactions. | A held result needs a matching held tag and valid. A flush may clear valid while the unused payload stays quiet. |

> **Practice prompt.** Draw a one-stage multiplier input with stall and flush. Point to the clock pin, the accepted transaction, the switching you expect to remove and the path that might become critical after adding the enable. Those four answers apply all four mantras to one block.

## Read a slide, then solve a variation

- In [low-power design](low-power.md), the slide tables introduce the lecture examples. Start with the four scenarios, then answer the DVFS, sleep and toggling questions aloud. For each power claim, name the workload, comparison interval and denominator.
- In [timing design](timing.md), draw the launch edge and both candidate capture edges before calculating. Work slide 32, then try the signed-skew and latch variations with the solutions folded.
