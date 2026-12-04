# ⏱️ Timing Design in Digital Systems — Interview Guide

> **Based on:** Dr. Paul Franzon, *Digital ASIC Design — Timing Design in Digital Systems* (54 slides)
> **Target role:** CPU design / low-power design engineer (Qualcomm-style interview)
> **How to use:** Each section gives 🧠 the concept, a 📐 diagram, then ❓ questions with ✅ folded solutions.
> **Slides:** [timing.pdf](slides/timing.pdf). The matching 📊 **lecture slides** are shown at the start of each section, right next to the explanation.

[⬅ Study index](README.md) · [⬅ Low-power guide](low-power.md)

---

## 📑 Contents

0. [⚠️ Two misconceptions to fix first](#0-️-two-misconceptions-to-fix-first)
1. [The course "mantras", explained](#1--the-course-mantras-explained)
2. [General approach & critical path](#2-️-general-approach--critical-path-slides-910)
3. [Clock distribution & clock tree synthesis](#3--clock-distribution--clock-tree-synthesis-slide-11)
4. [Skew vs jitter (with diagrams)](#4--skew-vs-jitter-slides-1213)
5. [Flip-flop basics & what a violation really does](#5--flip-flop-basics--what-a-violation-really-does-slides-1618)
6. [⭐ ONE generalized equation with signed skew](#6--one-generalized-equation-with-signed-skew)
7. [Setup violations](#7--setup-violations-slide-20)
8. [Hold violations](#8--hold-violations-slides-2122)
9. [Latch-based design & cycle stealing](#9--latch-based-design--cycle-stealing-slides-2530)
10. [Slide 32 example + my own worked examples](#10--slide-32-example--my-own-worked-examples)
11. [CMOS drive strength (brief)](#11--cmos-drive-strength-brief-slide-34)
12. [FO4, pipelining, parallelism, retiming](#12-️-fo4-pipelining-parallelism-retiming-slides-3745)
13. [Timing in the CAD flow](#13-️-timing-in-the-cad-flow-slides-4748)
14. [Multiple clock domains & synchronization](#14--multiple-clock-domains--synchronization-slides-5053)
15. [Rapid-fire round](#15--rapid-fire-round)

---

## 0. ⚠️ Two misconceptions to fix first

> ❌ *"Setup's critical path is the shortest path, and hold's is the longest."*
> ✅ **It's the other way around.**

| Check | Which path is the worst? | Why | Worst corner |
|---|---|---|---|
| **Setup** | **Longest / slowest** path (t<sub>max</sub>) | Data must arrive **early enough** before the *next* edge. The slowest path arrives last. | **Slow** (SS process, low V, high T*) |
| **Hold** | **Shortest / fastest** path (t<sub>min</sub>) | Data must **not arrive too early** and overwrite what the capture flop is still holding from the *same* edge. The fastest path arrives first. | **Fast** (FF process, high V, low T*) |

<sub>*In advanced FinFET nodes, **temperature inversion** can make low temperature the slow corner at low V. Mentioning this earns a bonus point.</sub>

> 💡 **Memory hook:** **S**etup = **S**low = **S**lowest path. **H**old = **H**urry = fastest path.

> ❌ *"Skew is the time the clock takes to go from 0 to 1."*
> ✅ That is **slew** (transition time / rise time). **Skew** is the difference in **arrival time** of the *same* clock edge at **two different flops**.

| Term | Definition | Dimension |
|---|---|---|
| **Slew / transition** | Time for one clock edge to rise from 10 % → 90 % at **one** pin | Shape of the edge |
| **Skew** | Arrival(capture flop) − Arrival(launch flop), for the **same** edge | **Space**: flop-to-flop |
| **Jitter** | Variation of edge time from **cycle to cycle** at the **same** flop | **Time**: edge-to-edge |

---

## 1. 🧘 The course "mantras", explained

> 📊 **Lecture slides 2, 8**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 2: Course “Mantras”](img/timing/s02.png)

![Slide 8: Mantra #1](img/timing/s08.png)

Slide 2 lists four rules for the whole course, not just this module.

### Mantra 1 — *One clock, one edge, flip-flops only (per module)*

| | |
|---|---|
| **What it means** | Each module uses one clock and only `posedge` (no `negedge`), and only edge-triggered flops (no latches). |
| **Why the professor insists** | Every path is then exactly **one full cycle**, so STA is trivial and synthesis constraints are a one-line `create_clock`. Mixing edges creates **half-cycle paths** (the timing budget silently halves). Latches create **transparent paths** and hold problems (§9). Multiple clocks create **CDC** problems (§14). |
| **What students miss** | ① An incomplete `if`/`case` in `always @(*)` **infers a latch** that nobody asked for. ② Using `negedge` "to get data half a cycle earlier" halves the budget on that path. ③ "Gating" a clock in RTL with `assign gclk = clk & en` creates a second, skewed and glitchy clock. Use an enable instead. |
| **In a real CPU** | Real CPUs **do** use multiple clocks, latches and both edges (in custom arrays and register files), but deliberately, with custom timing sign-off. The mantra is the **default**. Break it only on purpose. |

### Mantra 2 — *Design BEFORE coding*

| | |
|---|---|
| **What it means** | Draw the **datapath** (registers, muxes, ALUs) and the **control FSM** on paper, then decide which signal is registered in which cycle. Then write Verilog. |
| **Why** | Verilog is a **hardware description** language. If you can't draw the hardware, the synthesizer will invent some, often a bad one: latches, giant mux trees, long critical paths. |
| **What students miss** | They write code like software (`for` loops, sequential thinking) and are surprised when a `for` loop of 32 additions becomes **32 adders in series**. They also can't answer "what's your critical path?" because they never drew it. |

### Mantra 3 — *Behavior implies function*

| | |
|---|---|
| **What it means** | Every line of RTL *implies* a hardware structure. `if (en) q <= d;` in a clocked block means a flop with an enable (mux or ICG). A missing `else` in a combinational block means a latch. `a * b` means a multiplier. |
| **Why** | The synthesizer is literal. It builds exactly what the behavior *implies*, not what you *intended*. |
| **What students miss** | Simulation matches intent while synthesis doesn't (sim/synth mismatch): incomplete sensitivity lists, blocking (`=`) vs non-blocking (`<=`) misuse in sequential blocks (race conditions), `x` handling. |

### Mantra 4 — *Clearly separate control and datapath*

| | |
|---|---|
| **What it means** | Datapath = wide, regular (registers, ALUs, muxes). Control = narrow FSM that generates `sel`, `en`, `ld` signals. Keep them in separate blocks or modules. |
| **Why** | It makes timing analysis readable (control signals often form the critical path into a wide mux), lets synthesis optimize each appropriately, and makes verification easier. |
| **What students miss** | Mixing them produces "spaghetti RTL" where you can't tell which signal is the critical select. **Low-power link:** clean control signals (`valid`, `sel`) are exactly what you need for clock gating and operand isolation. |

> 🎯 **What students *always* fail to understand:** these mantras aren't style preferences. Each one exists because it makes **timing analyzable** by a tool. Every violation creates a class of path the tool may get wrong (half-cycle, transparent, asynchronous) unless you add constraints by hand.

---

## 2. 🛤️ General approach & critical path (slides 9–10)

> 📊 **Lecture slides 3, 4, 9, 10**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 3: Objectives](img/timing/s03.png)

![Slide 4: Motivation](img/timing/s04.png)

![Slide 9: General Approach to Timing Design](img/timing/s09.png)

![Slide 10: Critical Path](img/timing/s10.png)

```
   ┌────┐   ┌───────────────┐   ┌────┐   ┌───────────────┐   ┌────┐
 ─►│ FF ├──►│ Combinational ├──►│ FF ├──►│ Combinational ├──►│ FF ├─►
   └─▲──┘   │    logic      │   └─▲──┘   │    logic      │   └─▲──┘
     │      └───────────────┘     │      └───────────────┘     │
 CLK─┴────────────────────────────┴────────────────────────────┘
       Every signal STARTS at a flop and ENDS at a flop every cycle.
```

- **Critical path** = the slowest register-to-register path. It sets the **minimum clock period**.
- It grows with **logic depth** (gates in series), **fanout** and **wire length**.
- Paths also exist from inputs to registers, registers to outputs, and inputs to outputs. Those are constrained with `set_input_delay` / `set_output_delay`.

---

## 3. 🌳 Clock distribution & clock tree synthesis (slide 11)

> 📊 **Lecture slide 11**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 11: Synchronous Clock Distribution](img/timing/s11.png)

**Goal:** the same clock edge arrives at *every* flop at the *same* time (zero skew), with sharp slew and low power.

```
                        H-TREE (balanced by symmetry)
          ┌───────┴───────┐                ┌───────┴───────┐
        ┌─┴─┐           ┌─┴─┐            ┌─┴─┐           ┌─┴─┐
        ▼   ▼           ▼   ▼            ▼   ▼           ▼   ▼
       FF   FF         FF   FF          FF   FF         FF   FF
                          ▲
                   [PLL]──┘ root at the center; every leaf has equal wire length
```

### What actually causes clock-tree delay?

| Source | Explanation |
|---|---|
| **Buffer/inverter delays** | Each stage is about R<sub>on</sub>·C<sub>load</sub>. A tree is typically 10–20 levels. |
| **Wire RC** | Distributed RC: delay ∝ R·C ∝ **length²** (Elmore). That is why we insert repeaters. |
| **Load capacitance** | Each flop's clock pin plus wire. Uneven loads give uneven delays. |
| **PVT variation** | Two "identical" buffers differ due to process, local IR drop and temperature, which gives random skew (slide 12). |
| **OCV / crosstalk** | On-chip variation, and neighboring aggressor nets coupling into clock wires |

### What to keep in mind when building a clock tree (CTS)

1. **Balance both buffer delays and RC delays** (slide 11): same number of levels, same buffer types, matched load per branch.
2. **Control slew/transition** (e.g. < 50–80 ps). Slow edges increase t<sub>cq</sub>, short-circuit power and jitter sensitivity.
3. **Done after placement** (slide 11): you need flop locations to balance wires.
4. **Minimize insertion latency**. A longer tree means more variation (OCV scales with depth) and more power.
5. **Use clock-specific cells** (balanced rise/fall CKBUF/CKINV), **shielded** or double-spaced, on upper metal layers.
6. **Share common path** between launch and capture (CPPR/CRPR): variation on the shared part cancels.
7. **Power:** the clock is 20–40 % of chip power (low-power guide), so put ICGs **as high in the tree as possible**.
8. **Structures:** H-tree, **clock mesh/grid** (very low skew, high power, used in high-performance CPUs), **spine**, or hybrid tree + mesh.
9. **Useful skew:** deliberately skew some flops to borrow time for critical paths (slide 13: "deliberate non-random skew").

---

## 4. 📶 Skew vs jitter (slides 12–13)

> 📊 **Lecture slides 12–14**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 12: Clock skew and jitter](img/timing/s12.png)

![Slide 13: Comments on Clock Skew](img/timing/s13.png)

![Slide 14: Summary](img/timing/s14.png)

```
   SKEW  (space: same edge, two flops)

   CLK @ FF1 (launch)   ____┌─────┐_____┌─────┐____
                            ↑
   CLK @ FF2 (capture)  ______┌─────┐_____┌─────┐__
                              ↑
                         |←→| t_skew = arrival(FF2) − arrival(FF1)


   JITTER (time: same flop, edge-to-edge)

   ideal                ____┌──┐__┌──┐__┌──┐__┌──┐__
   actual @ FF1         ____┌──┐___┌─┐__┌───┐_┌──┐__
                                 ↑↑     ↑↑
                           edges move ± t_jitter each cycle (noise, PLL, supply)
```

| | Skew | Jitter |
|---|---|---|
| Cause | PVT mismatch between buffer branches, unbalanced RC | PLL phase noise, supply noise on clock buffers, crosstalk |
| Systematic? | Mostly static for a given chip/condition | Random, cycle-to-cycle |
| Size | Usually larger | "Usually much smaller" (slide 12) |
| Affects hold? | **Yes** | Mostly **no**: hold compares the *same* edge, so cycle-to-cycle jitter cancels (to first order) |
| Affects setup? | Yes | Yes: the period can be short by up to 2·t<sub>jitter</sub> |
| Synopsys name | Both lumped as **`set_clock_uncertainty`** | Same |

**Slide 13: ASIC vs custom clocks.** ASIC CTS aims for one **global skew target**. Custom CPU clocks achieve **local skew < global skew** (neighboring flops are well matched, and that is what matters for most paths), multiple phases and deliberate skew.

---

## 5. 🔲 Flip-flop basics & what a violation really does (slides 16–18)

> 📊 **Lecture slides 16–18**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 16: Flip-Flop based design](img/timing/s16.png)

![Slide 17: What can happen with a timing violation?](img/timing/s17.png)

![Slide 18: What can happen with a timing violation?](img/timing/s18.png)

```
            t_su   t_hold
          |←───→|←───→|
   CLK  ________┌────────────
                ↑ edge
   D    ══════╳═══ STABLE ═══╳════   D must not change in the [t_su, t_hold] window
   Q    ═════════════╳═══════════
                |←──→|
                t_clk→Q
```

| Term | Meaning |
|---|---|
| **t<sub>setup</sub>** | D must be stable this long **before** the edge |
| **t<sub>hold</sub>** | D must stay stable this long **after** the edge |
| **t<sub>clk→Q</sub>** | Delay from the clock edge to the new Q |

### What happens on a violation?

| Case (slides 17–18) | Result |
|---|---|
| D changes **outside** the window | ✅ Normal t<sub>cq</sub> |
| D changes **inside** the window, mildly | ⚠️ **t<sub>cq</sub> gets longer**, so the *next* stage may miss its setup (the error propagates) |
| D changes **inside** the window, badly | ❌ **Metastability**: Q hovers at mid-rail, then resolves randomly to 0 or 1, possibly after a long time → **logic failure** |
| D changes **too early** (hold) | ❌ **Race-through**: new data passes through the capture flop on the **same** edge, so Q changes in the **wrong cycle** |

### Single-bit vs multi-bit violation ⭐

- **Single bit:** the bit may resolve to the wrong value, or late. Bad, but only one bit.
- **Multi-bit bus:** each bit has a *different* path delay and resolves *independently*. You can capture a **mix of old and new bits**, giving a value that **never existed** (e.g. 0111 → 1000 captured as 1111 or 0000). This is **incoherency**, and it is exactly why CDC buses use **Gray code** or a **handshake/FIFO**, never a plain multi-bit synchronizer (§14).

---

## 6. ⭐ ONE generalized equation with signed skew

> 📊 **Lecture slides 19, 23**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 19: Deriving Timing Equations](img/timing/s19.png)

![Slide 23: Summary](img/timing/s23.png)

> This is the part to understand once and then **derive** in the interview, instead of memorizing two formulas.

### Define the sign

$$
\boxed{\;\delta \;=\; t_{clk}(\text{capture}) - t_{clk}(\text{launch})\;}
$$

- **δ > 0 (positive skew):** the capture clock arrives **later** than the launch clock.
- **δ < 0 (negative skew):** the capture clock arrives **earlier**.

```
           launch FF1                         capture FF2
   CLK ──[tree]──► at time 0           CLK ──[tree]──► at time δ
            │                                    ▲
            └──► Q1 ──► [ logic ] ──► D2 ────────┘
            data arrives at:  t_cq + t_logic
```

### Setup (data launched at edge 0 must be captured by the NEXT edge)

Data arrival ≤ the next capture edge, minus setup time:

$$
t_{cq,max} + t_{logic,max} \;\le\; T_{clk} + \delta - t_{su}
$$

$$
\boxed{T_{clk} \;\ge\; t_{cq,max}+t_{logic,max}+t_{su} \;-\; \delta}
$$

### Hold (data launched at edge 0 must not corrupt the capture of the SAME edge 0)

The new data must arrive after the capture flop's hold window closes:

$$
t_{cq,min} + t_{logic,min} \;\ge\; \delta + t_{hold}
$$

$$
\boxed{t_{hold} \;+\; \delta \;\le\; t_{cq,min}+t_{logic,min}}
$$

### 🔑 Reading the signs

| | δ > 0 (capture clock late) | δ < 0 (capture clock early) |
|---|---|---|
| **Setup** | ✅ **Helps**: you get a longer effective period (T + δ) | ❌ Hurts |
| **Hold** | ❌ **Hurts**: the capture flop holds longer, so a fast path can race through | ✅ Helps |
| **T<sub>clk</sub> independent?** | — | **Hold doesn't depend on T<sub>clk</sub>.** You can't fix a hold violation by slowing the clock. ⭐ |

> 🎯 **Why the slide writes `+ t_skew` in BOTH equations:** the slide treats t<sub>skew</sub> as an **unknown-sign magnitude** ("you do not know whether it is positive or negative", slide 16). For safety you take the **worst case for each check**:
> - Setup worst case: δ = −t<sub>skew</sub> → `T ≥ tcq + tlogic + tsu + tskew`
> - Hold worst case: δ = +t<sub>skew</sub> → `thold + tskew ≤ tcq,min + tlogic,min`
>
> Both get **+t<sub>skew</sub>** because skew is a **penalty** in the worst case. The signed version tells you **which direction** of skew causes which problem.

### Adding jitter (Synopsys "uncertainty")

$$
\text{Setup: } T \ge t_{cq}+t_{logic}+t_{su}-\delta+t_{jit}\qquad\text{Hold: } t_{hold}+\delta \le t_{cq,min}+t_{logic,min}\;\;(\text{jitter} \approx 0)
$$

**Slack** = required − arrival. Positive slack means the path passes. "The amount of time required to turn '>' into '='" (slide 20).

---

## 7. 🐢 Setup violations (slide 20)

> 📊 **Lecture slide 20**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 20: Preventing Set-Up Violations](img/timing/s20.png)

**Cause:** the logic is too slow. **Worst at:** slow corner.

| Fixes (in order of how designers think) | Notes |
|---|---|
| Lower frequency | The last resort for a product. Fine for silicon debug. |
| Restructure logic (fewer levels, move late-arriving signals closer to the output) | ⭐ The RTL designer's job (Mantra 2) |
| Pipelining / retiming (§12) | Adds latency or moves registers |
| Upsize cells, use LVT/ULVT, buffer high fanout | Costs area and **leakage** (low-power conflict!) |
| Useful skew (delay the capture clock) | Steals from the *next* stage |
| Raise V<sub>DD</sub> | Costs power |

---

## 8. ⚡ Hold violations (slides 21–22)

> 📊 **Lecture slides 21–22**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 21: Preventing hold violations](img/timing/s21.png)

![Slide 22: Preventing hold violations](img/timing/s22.png)

**Cause:** a path is too **fast**. New data reaches the capture flop before it has finished holding the old data. **Worst at:** fast corner, large positive skew.

```
   launch CLK   ┌────          (edge 0)
   capture CLK    ┌────        (edge 0, arrives δ later)
                  |← t_hold →|
   D2       ═════╳═══ new data arrives here = TOO EARLY ═══
                  ↑ violation: capture flop sees NEW data on the OLD edge
```

| Fix | Why it works |
|---|---|
| **Insert delay buffers** on the short path (slide 22: "insert additional logic") | Increases t<sub>logic,min</sub>. Tools do this automatically after CTS. |
| Use flops with a larger t<sub>cq</sub> or a lower hold requirement | Better margin |
| Reduce skew (or make it negative on that path) | Removes the δ penalty |
| Use high-V<sub>t</sub> cells on the short path | Slower, and leaks less ✅ |

> ⚠️ **A hold violation is fatal.** The chip fails at **every** frequency, because T<sub>clk</sub> is absent from the hold equation. A setup violation can be fixed in silicon by slowing the clock. That's why hold is checked at the **fast** corner with margin.

> 🎯 **Classic shift-register trap:** FF → FF with **zero logic** in between (scan chains, shift registers). t<sub>logic,min</sub> = 0, so you need t<sub>cq,min</sub> ≥ t<sub>hold</sub> + δ. Scan chains are where most hold buffers get inserted.

---

## 9. 🚪 Latch-based design & cycle stealing (slides 25–30)

> 📊 **Lecture slides 25–30**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 25: Latch Based Design](img/timing/s25.png)

![Slide 26: Latch Timing Constraints](img/timing/s26.png)

![Slide 27: Latch timing constraints WITH cycle stealing](img/timing/s27.png)

![Slide 28: Latches … Cycle Stealing](img/timing/s28.png)

![Slide 29: …Latch timing constraints](img/timing/s29.png)

![Slide 30: Summary](img/timing/s30.png)

### Latch behavior (slide 25)

```
  CLK   ____┌────────┐________┌────────┐____
            │transparent│ opaque │
  D     ══╳═══╳══╳═══════╳═══════════════
  Q     ════╳═══╳══╳═════   (holds)        Q follows D while CLK=1,
                     ↑                     stores D at the FALLING edge
              setup/hold around the CLOSING (falling) edge
```

### Cycle stealing (time borrowing) ⭐

With a flop, data **must** arrive before the rising edge. With a latch, data can arrive **late, during the transparent phase**, and still pass through. It simply **borrows** time from the next stage.

```
 Flip-flops:           |←──── T ────→|←──── T ────→|
   stage1 logic t1 must fit in T  ✗  (t1 > T) → setup violation

 Latches (transparent while CLK high):
   CLK  ┌────┐_____┌────┐_____┌────┐_____
        |←─── t1 (> T) ───→|            stage 1 ends DURING the high phase of edge 2
                           |←── t2 (< T) ──→|   stage 2 gets less time
   Condition: t1 + t2 ≤ 2T   (the total over the pipeline is still bounded)
```

**Slide 27 constraint (max a stage can borrow):**

$$
T + t_{high,min} \;\ge\; t_{cq,max}+t_{logic,max}+t_{su}+t_{skew}
$$

The data can arrive as late as the **closing** (falling) edge minus setup, which is T + t<sub>high</sub> after launch.

**Slide 28:** the total stealing within a pipeline is limited to t<sub>high</sub>. If t<sub>1</sub> and t<sub>2</sub> both exceed T, then t<sub>3</sub> must be ≤ T **minus what was borrowed**: "the loan must be paid back". The slide's answer, *t3 = t_clock*, assumes the pipeline must re-align to the clock at the end.

### Why latch hold is harder (slide 29)

$$
t_{high,max} + t_{hold} + t_{skew} \;\le\; t_{cq,min}+t_{logic,min}
$$

The capture latch stays **open for the whole high phase**, so new data has the whole t<sub>high</sub> to race through. A flop is only vulnerable for t<sub>hold</sub>. That is why real latch designs use **two non-overlapping phases** (φ1/φ2 latch pairs): no path is ever open from end to end.

> 📝 Slide 27: *"In DesignCompiler cycle stealing is not enabled by default."* That's one reason Mantra 1 says flops only.

### ❓ Cycle-stealing numerical questions

<details>
<summary><b>L1.</b> T = 1 ns, 50 % duty (t<sub>high</sub> = 0.5 ns), t<sub>cq</sub> = t<sub>dq</sub> = 50 ps, t<sub>su</sub> = 30 ps, skew = 20 ps. Stage A logic = 1.2 ns, stage B logic = 0.6 ns. Does it work with flops? With latches?</summary>

**Flops:** stage A needs 50 + 1200 + 30 + 20 = 1300 ps > 1000 ps ✗.

**Latches:** maximum arrival allowed at latch 2 = T + t<sub>high</sub> − t<sub>su</sub> − skew = 1000 + 500 − 30 − 20 = **1450 ps**. A arrives at 50 + 1200 = **1250 ps** ✓, so it borrows **250 ps** past the rising edge.
Stage B then starts at 1250 ps (data flows through the transparent latch: t<sub>dq</sub> = 50) and must arrive at latch 3 by its rising edge at 2000 ps (to avoid borrowing further): 1250 + 50 + 600 = 1900 ps. Required = 2000 − 30 (setup) − 20 (skew) = 1950 ps, so slack = **50 ps** ✓.

**Total check:** A + B = 1.8 ns ≤ 2T = 2 ns ✓. Borrowing works because B was short.

</details>

<details>
<summary><b>L2.</b> Same setup, but stage B is 0.9 ns. What now?</summary>

B's data arrives at 1250 + 50 + 900 = **2200 ps**. That is past the rising edge (2000), so B also borrows 200 ps. The latch closes at 2500 − 30 − 20 = 2450, so it still passes, but now stage C starts in debt. A + B = 2.1 ns > 2T, so the **borrowing accumulates**. If the pipeline ends at a flop or loops back to itself (a CPU loop such as the ALU→bypass loop), it **must** fit within N·T overall. **Loops can't borrow forever.**

</details>

<details>
<summary><b>L3 (conceptual).</b> Why do high-frequency CPUs use latches/pulsed latches in some places despite hold pain?</summary>

1. **Time borrowing** absorbs imbalanced stages and clock uncertainty (soft edges).
2. **Lower overhead:** a latch's t<sub>dq</sub> is smaller than a flop's t<sub>su</sub> + t<sub>cq</sub>, and a flop is literally two latches.
3. **Skew tolerance:** with transparent latches, skew within the window doesn't add to the critical path.
4. **Power/area:** about half the clocked transistors of a flop.
Cost: hold checks, min-delay padding, harder STA. Hence custom design teams and two-phase clocking.

</details>

---

## 10. 🧪 Slide 32 example + my own worked examples

> 📊 **Lecture slide 32**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 32: Example:](img/timing/s32.png)

### Slide 32 (FF → NOR → NOR → NOR → FF)

| | min | typ | max |
|---|---|---|---|
| t<sub>cq</sub> | 3 | 4 | 5 |
| t<sub>NOR</sub> | 1 | 2 | 3 |
| t<sub>su</sub> = 1, t<sub>hold</sub> = 2, t<sub>skew</sub> = 1 ns | | | |

The critical path has **3 NOR gates** (3 × 3 = 6 max, and the shortest path through 1 NOR = 1 min).

- **Setup:** T ≥ 5 + 6 + 1 + 1 = **13 ns** → f<sub>max</sub> = **76.9 MHz**
- **Hold:** t<sub>hold</sub> + t<sub>skew</sub> = 2 + 1 = **3** ≤ t<sub>cq,min</sub> + t<sub>logic,min</sub> = 3 + 1 = **4** ✅ (1 ns slack)

> 💡 **Note:** setup uses **max** values, hold uses **min** values. Students often mix these up.

### ❓ My worked examples

<details>
<summary><b>E1 (signed skew).</b> t<sub>cq</sub> = 80–100 ps, t<sub>logic</sub> = 40–700 ps, t<sub>su</sub> = 40 ps, t<sub>hold</sub> = 60 ps. The capture clock arrives <b>+60 ps</b> later than launch. Find f<sub>max</sub> and check hold. Then redo with δ = −60 ps.</summary>

**δ = +60 ps**
- Setup: T ≥ 100 + 700 + 40 − 60 = **780 ps** → 1.28 GHz
- Hold: 60 + 60 = 120 ≤ 80 + 40 = 120 → **0 slack**: marginal. Any variation fails.

**δ = −60 ps**
- Setup: T ≥ 100 + 700 + 40 + 60 = **900 ps** → 1.11 GHz
- Hold: 60 − 60 = 0 ≤ 120 ✅ (120 ps slack)

**Lesson:** the **same skew trades setup margin against hold margin**. Useful skew is a balancing tool, not free time.

</details>

<details>
<summary><b>E2 (fix the hold).</b> In E1 with δ = +60 ps, hold needs 30 ps margin. Hold buffers are 15 ps each (min). How many, and does setup suffer?</summary>

Need t<sub>logic,min</sub> ≥ 120 + 30 − 80 = 70 ps, i.e. +30 ps → **2 buffers**.
Setup suffers **only if the buffers sit on the long path too**. Insert them on the **short branch only** (for example, right at the D-pin of the endpoint, only on the fast fan-in). If the short and long paths share the same endpoint pin, the buffer adds ~2 × 20 ps (max) to the long path → T ≥ 820 ps. Tools try to insert at points that touch only short paths.

</details>

<details>
<summary><b>E3 (CPU loop).</b> An ALU→bypass→ALU loop: t<sub>cq</sub> 30, ALU 180, bypass mux 40, t<sub>su</sub> 20, uncertainty 15 ps. Can useful skew help this loop reach 4 GHz (250 ps)?</summary>

Path = 30 + 180 + 40 + 20 + 15 = **285 ps** > 250.
Useful skew **can't help a single-stage loop**: the launch and capture flop are the **same flop** (or the same pipe stage around a loop), so any δ you add at capture is also added at launch on the next iteration. Around a loop, **Σδ = 0**. You must reduce logic (faster adder, fewer bypass inputs, a narrower critical bypass) or pipeline the bypass, which costs IPC: back-to-back dependent ops can no longer issue every cycle.
⭐ This is a great "does a timing trick work here?" question.

</details>

<details>
<summary><b>E4 (multicorner).</b> A path passes setup at SS/0.72 V/125 °C and hold at FF/0.88 V/−40 °C. After a DVFS change to 0.6 V, a hold failure appears. How?</summary>

At low V the **clock tree** and the **data path** scale differently. The clock buffers (large, few) and the data gates (small, many, different V<sub>t</sub> mix) slow by different ratios, so **skew changes with voltage**. If the capture clock path slows more than the data path, δ grows and hold fails. The fix: sign off hold at **every DVFS voltage corner** (multi-mode multi-corner, MMMC), not just the endpoints. That is a direct link between low power and timing.

</details>

---

## 11. 🔌 CMOS drive strength (brief, slide 34)

> 📊 **Lecture slide 34**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 34: CMOS Drive Strength](img/timing/s34.png)

$$
\tau \approx R_{on}\,C_{load},\qquad R_{on}\approx\frac{1}{\beta (V_{GS}-V_t)},\qquad \beta=\frac{\mu\varepsilon}{t_{ox}}\frac{W}{L}
$$

- A wider W (X2, X4 cells) gives lower R<sub>on</sub> and a **faster** gate, but a **larger input capacitance** (which loads the previous stage) and more power and leakage.
- C<sub>load</sub> = fanout gate inputs + wire.
- Lower V<sub>DD</sub> or higher V<sub>t</sub> → higher R<sub>on</sub> → slower. This is the **link to DVFS and multi-V<sub>t</sub>**.

---

## 12. 🏎️ FO4, pipelining, parallelism, retiming (slides 37–45)

> 📊 **Lecture slides 36–45**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 36: Estimating and Improving Performance](img/timing/s36.png)

![Slide 37: Delay Metric](img/timing/s37.png)

![Slide 38: Timing Driven Design](img/timing/s38.png)

![Slide 39: Examples of Improving Timing Performance](img/timing/s39.png)

![Slide 40: Pipelining](img/timing/s40.png)

![Slide 41: Pipelining](img/timing/s41.png)

![Slide 42: Pipelining](img/timing/s42.png)

![Slide 43: Logic Level Parallelism](img/timing/s43.png)

![Slide 44: Retiming](img/timing/s44.png)

![Slide 45: Summary](img/timing/s45.png)

### FO4 — a technology-independent delay unit

**FO4** = the delay of an inverter driving 4 copies of itself. Use it to compare designs across nodes: a modern high-frequency CPU stage is about **15–25 FO4** of logic per cycle.

Slide 38 values: INV = 1, NAND2 = 2, 1-bit adder = 4, MUX2 = 4, t<sub>cq</sub> = 2, t<sub>su</sub> = t<sub>h</sub> = 1, skew = 1 (all in FO4).

### Pipelining: max of 4 numbers (slides 39–42)

```
 Unpipelined (serial chain):           Pipelined:
 A,B→[CMP]→[CMP with C]→[CMP with D]→FF   A,B→[CMP]→FF→[CMP]→FF→[CMP]→FF
 T = 2 + 3×10 + 1 + 1 = 34 FO4            T = 2 + 10 + 1 + 1 = 14 FO4
                                          Speedup = 34/14 = 2.4×  (NOT 3×)
```

**Why not 3×?** The register overhead (t<sub>cq</sub> + t<sub>su</sub> + skew = 4 FO4) is paid **every stage**. Ideal speedup is only possible when that overhead is 0.

**Slide 41:** you need the "just storage" registers (holding C and D) so each value stays with **its own** computation. Without them, data from different "waves" mixes. This is **pipeline balancing of operands**.

### Logic-level parallelism (slide 43)

```
 A,B→[CMP]──┐
            ├──►[CMP]──►FF      T = 2 + 2×10 + 1 + 1 = 24 FO4
 C,D→[CMP]──┘                    Tree instead of chain: same # comparators, no extra area
```

Depth goes from **N−1** down to **log₂N**.

### Retiming (slide 44)

```
 Before:  FF → [20] → [5] → FF → [10] → FF      stage 1 = 25, stage 2 = 10
          T = 2 + 25 + 1 + 1 = 29 FO4

 After:   FF → [20] → FF → [5] → [10] → FF      stage 1 = 20, stage 2 = 15
          T = 2 + 20 + 1 + 1 = 24 FO4           (register moved backward across the 5-FO4 block)
```

**Retiming** = moving registers across combinational logic **without changing the I/O behavior** (latency stays the same). Slide note: *"Clock level logic sequence has been changed"*, so the internal register **contents** differ, and that changes verification (equivalence checking needs sequential awareness) and **reset values**.

### ❓ Performance questions (beyond the sheet)

<details>
<summary><b>P1.</b> A 20-FO4 logic stage is split into N pipeline stages with 4 FO4 overhead each. Derive the throughput speedup vs N. What's the limit, and why do real CPUs stop at ~15–20 stages?</summary>

T(N) = 20/N + 4. Speedup = 24 / (20/N + 4) → **6× max** as N → ∞.
N = 2: 1.71×. N = 4: 2.4×. N = 10: 4×.
Real limits: ① overhead dominates; ② **branch mispredict penalty** grows with depth, which kills IPC; ③ **power**: more flops, more clock load (from the low-power guide: energy/op rises); ④ loops (bypass, wakeup–select) can't be pipelined without losing back-to-back issue. The famous industry example is the **31-stage** NetBurst pipeline, which was abandoned for power.

</details>

<details>
<summary><b>P2 (retiming).</b> Pipeline: FF → [A=8] → [B=12] → FF → [C=6] → FF (FO4 logic, 4 FO4 overhead). Find T, then retime for minimum T. Is the latency the same?</summary>

Before: stage 1 = 8 + 12 = 20 → T = 24. Stage 2 = 6.
Retime the middle register to sit between A and B: stage 1 = A = 8, stage 2 = B + C = 18 → T = **22 FO4**.
Better split impossible without breaking B. Latency is still 2 cycles ✓, but the internal register now holds A's output instead of B's output, so the **reset value must be recomputed** (reset state = A(reset inputs)). Mention this, because it's the classic retiming gotcha. Also, a register with an **enable or reset** is harder to retime.

</details>

<details>
<summary><b>P3.</b> Pipelining vs parallelism: which is better for low power at a fixed throughput?</summary>

Both shorten the critical path relative to the required rate, so you can **lower V<sub>DD</sub>**.
- **Parallel (2 copies at f/2):** each copy has twice the time, so V can drop a lot. ~2.15× area, but power can fall to ~0.36× (the classic Chandrakasan result).
- **Pipelined (2 stages):** each stage has twice the slack, so V drops similarly with less area (only extra flops), but there is clock overhead.
For a CPU, parallelism of whole cores (multi-core at lower V/f) is exactly why phones have 8 cores instead of 1 very fast one.

</details>

<details>
<summary><b>P4.</b> A 32-bit ripple-carry adder (4 FO4/bit) is the critical path. Give 3 ways to fix it and their costs.</summary>

1. **Carry-lookahead / Kogge-Stone** prefix adder: O(log N) depth ≈ 5 levels × ~2–3 FO4 ≈ 12–15 FO4 vs 128 FO4. Cost: area and wiring (KS is wire-heavy, and more capacitance means more power).
2. **Carry-select:** compute both carry-in cases and mux. Cost: ~2× area in the upper blocks.
3. **Pipeline the adder** (lower and upper halves in separate cycles). Cost: latency, which hurts dependent instructions.
For a CPU ALU on the bypass loop, option 1 (a sparse prefix tree such as Han-Carlson) is usual, because latency matters.

</details>

---

## 13. 🛠️ Timing in the CAD flow (slides 47–48)

> 📊 **Lecture slides 47–48**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 47: Timing in CAD Flow](img/timing/s47.png)

![Slide 48: Delay Estimation Sub-Flow](img/timing/s48.png)

```mermaid
flowchart LR
  A[RTL] --> B["Synthesis<br/>worst-case delays<br/>fix setup, add hold logic"]
  B --> C["STA (PrimeTime)<br/>setup @ slow corner<br/>hold @ fast corner"]
  C --> D[Place & Route + CTS]
  D --> E["Extract SPEF<br/>(real wire RC)"]
  E --> F["Signoff STA<br/>back-annotated"]
  F -->|violations| D
```

| Stage | Clock model | Wire model |
|---|---|---|
| Synthesis | **Ideal clock** + uncertainty | Wire-load model / topographical estimate |
| Post-CTS | **Propagated clock** (real skew) | Estimated |
| Signoff | Propagated + OCV/AOCV/POCV derates | **SPEF** (extracted RC) |

---

## 14. 🔀 Multiple clock domains & synchronization (slides 50–53)

> 📊 **Lecture slides 50–53**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 50: Synchronization across clock domains](img/timing/s50.png)

![Slide 51: Synchronization across clock domains](img/timing/s51.png)

![Slide 52: Synchronization between clock domains](img/timing/s52.png)

![Slide 53: Synchronization Across Clock Domains](img/timing/s53.png)

> The full CDC section comes later. This covers what these slides teach, with interview questions.

### 14.1 Related clocks (power-of-2, slide 50)

100 MHz → 200 MHz: the edges align, so STA *can* time the path, but the fast side must know the slow data changes only **every other cycle**. Use `set_multicycle_path` or put the logic in separate modules.

### 14.2 Unrelated clocks: the 2/3-flop synchronizer (slide 51)

```
  clk_A domain                    clk_B domain
  ┌────┐  Q2(async)  ┌────┐ Q3  ┌────┐ Q4
  │ FF ├────────────►│ FF ├────►│ FF ├────► safe to use
  └─▲──┘             └─▲──┘     └─▲──┘
  clkA             clkB        clkB       NO logic between sync flops!
                   may go         resolves
                   metastable     (almost surely)
```

**MTBF** grows **exponentially** with the resolution time:

$$
MTBF = \frac{e^{t_r/\tau}}{T_0\, f_{clk}\, f_{data}}
$$

Each extra flop adds about one clock period to t<sub>r</sub>, so MTBF improves by e<sup>T/τ</sup> (enormous). That's why "**no logic between sync flops**": logic eats resolution time.

**Transition detector (slide 51):** `pulse = Q4 ^ Q5`, which detects that the synchronized level changed. It is used to turn a level-toggle into a one-cycle pulse in the destination domain.

### 14.3 Fast → slow (slide 52)

A pulse that lasts one fast cycle can be **missed** entirely by the slow clock. Fixes: **stretch** the pulse (hold it ≥ 1.5 slow cycles), use a **toggle synchronizer**, or use a **req/ack handshake**.

### 14.4 Async FIFO with Gray pointers (slide 53)

```
  write clk domain                         read clk domain
  wptr(bin)→gray ──[2-FF sync]──────────► compare → EMPTY
  FULL ◄── compare ◄──────[2-FF sync]──── gray←rptr(bin)
           ┌──────────────────────────┐
  wdata ──►│ dual-port RAM (circular) │──► rdata
           └──────────────────────────┘
```

- **Gray code:** only **one bit changes** per increment. If the synchronizer samples mid-change, you get either the **old or the new** pointer, never a garbage value (§5 multi-bit incoherency solved).
- Slide's flags: Empty = (r == w), Full = (w + 1 == r). Real designs use an **extra MSB** on the pointer so you can distinguish full from empty without wasting a slot.
- **Pessimism is safe:** the synchronized pointer is *old*, so the writer may think "full" a bit late to clear, and the reader may think "empty" a bit late to clear. This never overflows or underflows.

### ❓ Synchronization questions

<details>
<summary><b>X1.</b> Why can't you synchronize an 8-bit binary counter by putting 2 flops on each bit?</summary>

Each bit resolves independently. On 0111→1000 all 4 low bits change, so the receiver can see **any combination**: 0000, 1111, 0101, … a value that never existed. Use **Gray code** (1-bit change), a **handshake** with a stable bus plus a synchronized "valid" (mux-recirculation synchronizer), or an **async FIFO**.

</details>

<details>
<summary><b>X2.</b> Flop τ = 20 ps, T<sub>0</sub> = 50 ps, f<sub>clk</sub> = 1 GHz, f<sub>data</sub> = 100 MHz. MTBF with 1 cycle of resolution (2-flop sync, t<sub>su</sub> ≈ 50 ps lost)? With 2 cycles?</summary>

t<sub>r</sub> ≈ 1000 − 50 = 950 ps → t<sub>r</sub>/τ = 47.5 → e<sup>47.5</sup> ≈ 4.3×10²⁰.
Denominator: 50e-12 × 1e9 × 1e8 = 5×10⁶.
MTBF ≈ **8.6×10¹³ s ≈ 2.7 million years** ✅.
With 3 flops, t<sub>r</sub> ≈ 1950 ps → the exponent gains another 50 → about e<sup>50</sup> ≈ 5×10²¹ times more: effectively infinite.
**Insight:** at low voltage (DVFS) τ grows a lot, so MTBF can collapse. Check synchronizers at the **lowest OPP**. This is a low-power ↔ CDC link.

</details>

<details>
<summary><b>X3.</b> A 2-flop synchronizer feeds an FSM, and also directly feeds a counter enable from the first flop (Q3) "to save a cycle". What's wrong?</summary>

Q3 may still be metastable, or resolve differently at the FSM and the counter (**reconvergence / fan-out divergence**). Only the **final** synchronizer output may fan out, and it should fan out from **one** point. Otherwise two consumers see different values in the same cycle and the design becomes inconsistent.

</details>

<details>
<summary><b>X4.</b> Async FIFO, depth 8. Why must the depth be a power of 2 for simple Gray-pointer FIFOs? How deep should it be for a 200 MHz writer bursting 64 words into a 150 MHz reader (1 word/cycle each)?</summary>

Gray code wraps with a single-bit change only when the count is a power of 2. Odd depths need special Gray sequences.
**Depth:** the burst lasts 64/200 MHz = 320 ns. In that time the reader takes 320 ns × 150 MHz = 48. Backlog = 64 − 48 = **16**, plus synchronization latency (~2–3 cycles each side on the pointers): pick **32** (power of 2, with margin).

</details>

<details>
<summary><b>X5 (DVFS link).</b> A CPU's clock changes frequency (DVFS) while an async FIFO crosses to a fixed-frequency interconnect. Do you need to re-verify anything?</summary>

Logic correctness: no. The async FIFO is frequency-agnostic (a key reason it's used at DVFS boundaries). Re-check: ① **FIFO depth** at the worst frequency ratio (the slowest reader against the fastest writer); ② **synchronizer MTBF** at the lowest voltage (τ grows); ③ throughput/latency at each OPP. Also, any path that used a **multicycle constraint** assuming a fixed ratio is now invalid.

</details>

---

## 15. ⚡ Rapid-fire round

> 📊 **Lecture slide 54**, Dr. Paul Franzon, *Timing Design in Digital Systems* ([full deck](slides/timing.pdf))

![Slide 54: Module Summary](img/timing/s54.png)

| Question | Answer |
|---|---|
| Setup: worst path & corner? | Longest path, slow corner |
| Hold: worst path & corner? | Shortest path, fast corner |
| Can a slower clock fix hold? | **No**: T<sub>clk</sub> isn't in the hold equation |
| Positive skew helps…? | Setup (hurts hold) |
| Skew vs slew vs jitter? | Space difference / edge rise time / time-to-time variation |
| Why does jitter mostly not affect hold? | Same edge at launch and capture |
| Why are latches risky? | Transparent → race-through, hold harder |
| What's time borrowing? | A latch lets a late stage pass during the transparent phase, taking time from the next stage |
| Why isn't pipelining speedup = N? | Per-stage register overhead (t<sub>cq</sub> + t<sub>su</sub> + skew) |
| Retiming gotcha? | Reset values and verification (state encoding changes) |
| FO4 used for? | Process-independent delay estimates |
| Why Gray code in async FIFO? | Single-bit change → the synchronized value is old or new, never garbage |
| Synchronizer rule? | No logic between flops; fan out from the last flop only |
| Why sign off hold at every DVFS point? | Clock and data paths scale differently with V, so skew changes |

---

[⬅ Study index](README.md) · [⬅ Low-power guide](low-power.md)
