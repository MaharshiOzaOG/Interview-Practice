# CPU low-power design

[Study index](README.md) · [Timing companion](timing.md) · [Franzon’s low-power lecture](https://paulfranzon.com/wp-content/uploads/2024/06/LowPower.pdf)

**Whiteboard problem.** A CPU runs the same benchmark at half the frequency. Its rail power falls. Did battery life improve? Pick the work unit first. For a CPU, try *one correctly completed task* or *one retired instruction*. A canceled multiply still costs energy, but it earns no retirement credit.

## Slides 1–12 · Watts, joules and the knobs you own

| Slides | What to take from the slide | Where it matters in a CPU |
|---|---|---|
| 1–2 | Specify the optimization objective and its constraint together. | “Minimize joules per frame while delivering 60 frames/s” is actionable. |
| 3–5 | Battery capacity limits energy. Cooling and power delivery also constrain how quickly energy can be spent. | A brief all-core burst can hit a rail-current limit even when average battery power is acceptable. |
| 6 | Silicon area can accommodate more execution hardware than the thermal envelope allows to run simultaneously. | A vector engine can be worthwhile even if it wakes only for selected workloads. |
| 7 | Divide average watts by useful operations per second to obtain joules per operation. | Count retired useful work over the same interval as the rail measurement. |
| 8 | A powered, quiet block draws leakage. A transition also draws charging current and can briefly create a conducting path between the rails. | A stalled pipeline with a live clock still has both leakage and switching. |
| 9 | Charging a node draws $CV^2$ from the supply. Half is stored in the ideal capacitor and dissipates on discharge. | One full charge–discharge costs $CV^2$. Counting both edges as separate full charges doubles the estimate. |
| 10–11 | Weight each node’s activity by its capacitance. Integrate total power over elapsed time to obtain energy. | One high-fanout enable can cost more than many local signal changes. |
| 12 | Lower voltage reduces switching energy, but longer delay exposes the task to leakage for longer. | Measure the minimum-energy operating point and check the deadline. The minimum energy-delay product can occur elsewhere. |

### Derive it once

Let $a_i$ count **0→1 charges per cycle** at node $i$. Then $P_{sw}=fV^2\sum_i a_i C_i$, $P_{leak}=VI_{leak}$, and $E_{task}=\int(P_{sw}+P_{internal}+P_{leak})dt$ when internal cell power is accounted separately from net charging. Use consistent library accounting. For $N$ cycles of stationary activity, $E_{sw}=NV^2\sum_i a_i C_i$. Frequency cancels only while cycle count, voltage and activity stay fixed. A clock charges once each full cycle. A data bit alternating on successive active edges charges once every two cycles. Glitches can add charges between samples.

| Lever | Who can change it? | Cost or constraint |
|---|---|---|
| Activity and work count | RTL and architecture can suppress invalid work, replay, redundant reads and broadcasts. | Qualifiers must be available early enough. Flush, stall and replay semantics still apply. |
| Switched capacitance | Physical design can shorten wires and resize cells. Architecture can localize communication or narrow a proven datapath. | Loads depend on placement, timing, fanout and the cell library. Software cannot resize a routed net. |
| Voltage and frequency | Runtime controls request supported operating points on a rail and its clocks. | Shared rails, SRAM voltage floors, regulator settling and signed-off timing limit the choices. |
| Leakage | Implementation can use high-threshold cells on paths with slack and switch off idle domains. | High threshold slows a path. Area, retention supply and temperature affect the result. |

**Drill · Halve the clock.** A task takes 1 ms at 800 mW switching plus 200 mW leakage. At the same voltage it takes 2 ms. Assuming constant cycles and leakage, what changes?

<details><summary>Solution and reasoning</summary>

The first run costs 1 mJ. The second consumes 400 mW switching plus 200 mW leakage for 2 ms, or **1.2 mJ**. Both runs spend 0.8 mJ charging nodes. The longer run doubles leakage energy. If comparing battery energy over a fixed 2 ms window, include the fast run’s extra millisecond of idle energy.

</details>

## Slides 13–18 · Four different operating scenarios

| Lecture scenario | Example and control decision | Question to ask before choosing |
|---|---|---|
| 13 · Light load, still available | A core services sporadic events. Gate unused clock branches. Use a lower supported voltage/frequency point for work that continues. | Is the quiet interval long enough for an operating-point transition? |
| 14–15 · Domain can switch off | A vector unit sits unused through a scalar phase. Stop admission, drain work and power-gate the domain. | Which state can be discarded, and who can wake the unit while its rail is off? |
| 16 · Energy first, loose deadline | Sweep supported voltages for a periodic sensor computation. Include active time, wake energy and idle residency. | Does slower near-threshold execution increase leakage joules more than it saves in switching? |
| 17–18 · Energy under a performance target | A frame must finish before display refresh. Compare total joules for every feasible operating point and architecture. | Can data reuse or fewer replays save energy without extending the critical work? |

### DVFS in an interview

Voltage sets how quickly gates can switch reliably. A frequency change sets how often they must finish. On a typical upward transition, request higher voltage, wait for a qualified rail, then raise frequency. On a downward transition, first bring frequency inside the lower rail’s safe limit. Include clock switching, regulator ramp and any required acknowledgments in the transition budget.

**1 · If voltage drops from 1.0 V to 0.8 V and frequency from 2 GHz to 1 GHz, what happens?** For a fixed-cycle compute task with unchanged activity, switching power becomes $0.8^2/2=0.32$ of baseline. Runtime doubles, so switching energy becomes **0.64×**. Total energy needs leakage and platform power. Timing at 0.8 V must support 1 GHz.

**2 · A 6-million-cycle task has a 5 ms deadline. Which operating point wins?** Assume the task starts at the selected point, and quoted power is total active power. Compare energy through completion.

| Point | Frequency | Power | Finish | Energy |
|---|---:|---:|---:|---:|
| L | 1 GHz | 0.45 W | 6 ms | 2.7 mJ, misses |
| M | 1.5 GHz | 0.75 W | 4 ms | 3.0 mJ |
| H | 2 GHz | 1.10 W | 3 ms | 3.3 mJ |

M wins among feasible points. **Follow-up:** Suppose the system draws 0.4 W after completion until the 5 ms boundary. M now costs 3.4 mJ and H costs 4.1 mJ. If the starting point is H, a transition to M costing an additional 0.8 mJ can reverse the decision. Account for transition time separately.

**3 · A workload spends 3 ms waiting for DRAM and 1 ms doing compute. Does half frequency double elapsed time?** If the memory wait is fixed in wall time, there is no overlap, and the uncore clock stays fixed, total time becomes **5 ms**. It grows by 25%. Core voltage reduction may be attractive here. Verify with stall counters, elapsed time and memory traffic. Less memory-level parallelism or a shared fabric clock can invalidate the fixed-wait assumption.

**4 · Can one idle core request a lower voltage while its sibling is boosting?** If they share the rail, the rail must satisfy the most demanding active client. The idle core may still gate or divide its local clock. Independent voltage scaling requires suitable domain boundaries, controls and crossing cells where required.

### Sleep transistors and state

A header switch disconnects a virtual supply. A footer disconnects a virtual ground. The switch conducts in active mode and opens for sleep. A larger switch reduces active voltage drop but costs area and can increase wake-up inrush. Staged enable limits simultaneous charging. “Off” in a power budget can still include retention, isolation and always-on control leakage.

| Mode | What stops? | What survives? |
|---|---|---|
| Clock gated | Pulses downstream of an integrated clock gate (ICG) | Ordinary static flops keep state while powered. Changing external operands can still exercise combinational logic. |
| Retention sleep | Main switched rail and clock | Selected state on a retention rail. Save/restore follows the cell protocol. |
| Power off with reinitialization | Main rail and clock | Only state outside the switched domain or explicitly retained. Wake requires reset or reconstruction. |

**Drill · The issue queue is empty. Is the unit safe to power off?** A previously issued divide may still owe a writeback. A result can also be waiting on a blocked return port. Block new issues, drain or architecturally cancel all obligations, and acknowledge quiescence. Save required state while its supply and any required clock are live. Clamp outputs before the domain becomes invalid, stop clocks as the power protocol requires, then open the switch. An always-on controller handles wake, waits for power-good, sequences clock/reset/restore, and releases isolation after outputs are valid. Test wake during entry and a blocked final response.

**Drill · Which idle gaps justify sleep?** Clock-gated idle costs 9 mW, retention sleep costs 1 mW, and entry plus exit costs 32 nJ *in excess of the comparison baseline during transition*. For time actually resident in sleep, break-even is $32\text{ nJ}/8\text{ mW}=4\,\mu s$. A 3 µs residency loses 8 nJ. A 10 µs residency saves 48 nJ. A 2 µs wake penalty can still disqualify sleep for an interrupt that needs a 1 µs response.

## Slides 19–27 · Find and suppress useless switching

| Slides | Engineering interpretation | CPU example |
|---|---|---|
| 19 | Compute a weighted sum of event counts and energies. The lecture’s technology examples illustrate scale. | Saving one off-chip fetch may justify several extra additions. Count real accesses per task. |
| 20–21 | Clocks and long wires have substantial capacitance. Physical proximity can change energy per transfer. | Compare local forwarding with broadcasting every result to every issue-queue entry. Vertical connections can shorten transfers, with packaging and thermal trade-offs. |
| 22 | Combine a workload’s transitions with cell models and wire loads. | Compare vectorless estimates with workload VCD/SAIF activity. Inspect annotation coverage and clock definitions. |
| 23 | Reduce expensive operations, then prevent unused units from evaluating them. | Skip a register-file read for an immediate operand or a valid bypass hit when the decision arrives early enough. |
| 24–25 | In the add-or-bypass circuit, selecting the bypass output leaves an adder connected to changing inputs. | Clamp both adder inputs when bypassing. Preserve the original bypass operand. |
| 26–27 | Holding previous operands avoids repeatedly driving inactive logic to zero and back. The holding registers and controls also consume energy. | Reuse an existing multiplier input stage if its enable and cycle semantics match issue. |

### Tiny RTL drill 1 · Can the sum toggle during bypass?

For an 8-bit result, the specification is “capture the sum when adding, otherwise capture A.” While bypassing, A stays at 3 and B goes from 1 to 5. The captured output stays 3. An unisolated adder nevertheless changes from 4 to 8, including activity inside its carry network. Write the smallest isolation change that preserves the output on every edge.

<details><summary>SystemVerilog solution</summary>

```systemverilog
wire [7:0] add_a = do_add ? a : 8'd0;
wire [7:0] add_b = do_add ? b : 8'd0;
always_ff @(posedge clk)
  q <= do_add ? (add_a + add_b) : a;
```

During a sustained bypass, both adder inputs stay zero. The bypass still tracks A. Masking only B can leave A switching through the adder. Inspect the synthesized cone because equivalent Boolean expressions can map differently. An output mux alone protects the consumer but leaves upstream activity.

</details>

**Advanced follow-up · Is 50% idle the break-even?** Suppose isolation saves 6 pJ per idle cycle and costs 0.8 pJ every cycle plus 1.2 pJ per mode change. At one mode change per ten cycles, expected saving is $6p-0.8-0.12$ pJ/cycle, where $p$ is idle fraction. Break-even is **15.3%** under these assumptions. At the same idle fraction, frequent entry/exit can erase the gain. The slide’s 50% remark is a teaching heuristic.

### Tiny RTL drill 2 · Freeze a CPU multiplier input

The multiplier already has a registered input stage. Issue presents a valid operation and waits for ready. Capture operands only on accepted multiplies. Preserve the stage latency.

```systemverilog
wire take_mul = issue_valid && issue_ready && is_mul;
always_ff @(posedge clk)
  if (take_mul) {mul_a_q, mul_b_q} <= {src_a, src_b};
```

This holds the expensive cone’s inputs through scalar adds and stalls. The result-valid pipeline still handles reset, flush, backpressure and replay. A flushed multiply may already have spent energy. Early kill can save later-stage work if its timing and correctness permit. A register enable may map to a data mux or an ICG. Inspect the clock-gating report. A raw combinational AND on a clock can generate a runt pulse if its enable changes during the high phase.

**Variation · Which issue-queue comparators can sleep?** A ready source in a valid entry no longer needs a wakeup tag comparison. Qualify comparisons by entry valid, source unresolved and broadcast valid. Keep allocation and replay able to create an unresolved source again. Test same-cycle allocate/wakeup and flush priority against the original ready-bit behavior.

### Tiny scripting drill · Find a noisy idle unit

Each sample is an unsigned operand bus value and an enable, taken at the same point in successive cycles. Count bit transitions **inside a sustained disabled interval**. Separately count mode boundaries when estimating total savings.

```python
def idle_flips(samples):
    return sum((a ^ b).bit_count()
               for (en_a, a), (en_b, b) in zip(samples, samples[1:])
               if not en_a and not en_b)
```

For samples [(1,7), (0,0), (0,3), (0,1), (1,7)] the result is **3**. The entry and exit transitions were excluded deliberately. Counting unequal words would return 2 and lose bus width information. This measures cycle-boundary transitions in resolved data. A VCD event walk or delay-aware gate simulation can expose glitches invisible to this script.

**From a counter to a defensible power claim.** Replay the same instruction trace before and after the change. Record useful work, cycles, enable residency and transitions at the physical cone inputs. Include short idle bursts, long stalls and flush-heavy cases. Check cycle-by-cycle equivalence of architecturally visible results and comparable timing constraints. Then compare mapped block and clock power at the same voltage and frequency, using matched activity windows, parasitics and library corners. Divide joules by retired work. A quiet RTL signal is evidence about activity at one node. Only a comparison including new gates, clocks and control wiring establishes a net saving.

**Tiny scripting drill · Choose a DVFS point.** Each tuple is (name, Hz, total active watts). For a fixed-cycle job, return the smallest active energy among points that meet the deadline in seconds.

```python
def choose_point(points, cycles, deadline):
    feasible = [(watts * cycles / hz, name) for name, hz, watts in points
                if cycles / hz <= deadline]
    return min(feasible, default=None)
```

Assume positive frequencies and no transition overhead. For the 6M-cycle table the result is (0.003 J, M). An empty feasible set means the deadline requires a different design or work schedule. For memory-bound execution, substitute measured time per point for cycles/frequency.
