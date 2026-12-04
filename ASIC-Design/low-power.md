# ⚡ CPU Low-Power Design — Interview Guide

> **Based on:** Dr. Paul Franzon, *Digital ASIC Design — Low Power Design* (27 slides)
> **Target role:** CPU Low-Power Design Engineer (Qualcomm-style interview)
> **How to use:** Read the 🧠 concept, then try the ❓ question **before** opening the ✅ solution.

[⬅ Study index](README.md) · [Timing guide ➡](timing.md)

---

## 📑 Contents

1. [The one equation you must own](#1--the-one-equation-you-must-own)
2. [Slide-by-slide notes](#2--slide-by-slide-notes)
3. [Dynamic power — every knob explained](#3--dynamic-power--every-knob-explained)
4. [Static (leakage) power](#4--static-leakage-power)
5. [Power vs energy — the trap interviewers love](#5--power-vs-energy--the-trap-interviewers-love)
6. [Speed–energy trade-off](#6--speedenergy-trade-off)
7. [The 4 scenarios](#7--the-4-scenarios-slides-1317)
8. [DVFS deep dive](#8--dvfs-deep-dive)
9. [Clock gating, power gating, sleep transistors, idle states](#9--clock-gating-power-gating-sleep-transistors-idle-states)
10. [Useless toggling — slide 24–26 explained and extended](#10--useless-toggling--slides-2426-explained-and-extended)
11. [How to *find* wasted power](#11--how-to-find-wasted-power)
12. [Formula-based interview questions](#12--formula-based-interview-questions)
13. [Small RTL coding questions](#13--small-rtl-coding-questions)
14. [Scripting questions](#14--scripting-questions)
15. [Rapid-fire round](#15--rapid-fire-round)

---

## 1. 🎯 The one equation you must own

$$
\boxed{P_{total} \;=\; \underbrace{\alpha \, C \, V_{DD}^{2} \, f}_{\text{dynamic (switching)}} \;+\; \underbrace{P_{short\text{-}circuit}}_{\text{small}} \;+\; \underbrace{V_{DD}\, I_{leak}}_{\text{static}}}
$$

| Symbol | Meaning | Slide name | Typical value |
|:--:|---|---|---|
| **α** | Activity factor: fraction of cycles in which the node makes a 0→1 transition | `Nswitch` | Clock = 1.0, glitch-free logic ≤ 0.5, typical logic ≈ 0.1 |
| **C** | Switched capacitance (gate inputs + wire + diffusion) | `Cload` | fF per node |
| **V<sub>DD</sub>** | Supply voltage | `Vdd` | 0.5 – 1.1 V in modern nodes |
| **f** | Clock frequency | `f` | GHz |
| **I<sub>leak</sub>** | Sub-threshold + gate + junction leakage | "leakage" | Grows exponentially as V<sub>t</sub> falls and as temperature rises |

> 💡 **Memory hook:** *"Power is **ACV²F** + leak."* Each term is a knob, and each knob has a cost.

**Energy is power integrated over time (slide 11):**

$$
E_{task} = \sum_{cycles}\sum_{nodes} \alpha_i C_i V_{DD}^2 \;+\; P_{leak}\cdot t_{task}
$$

> ⚠️ **Note that `f` disappears from switching *energy*.** Running slower at the **same voltage** does **not** reduce switching energy per task. It only spreads that energy over a longer time, and leakage keeps accumulating during that time.

---

## 2. 📖 Slide-by-slide notes

| # | Slide | Key idea in simple terms | Interview angle |
|:--:|---|---|---|
| 3 | Why power matters | Battery life, **cooling cost**, reliability. Hot chips are slower, leak more and wear out faster (electromigration, NBTI). | *"Why does temperature matter?"* Leakage rises roughly exponentially with temperature, which can cause **thermal runaway**. |
| 4 | Cost of delivery | Regulators are only 80–95 % efficient, so a watt on-die costs more than a watt at the wall. | Higher current means more IR drop, more bumps and a bigger PDN. |
| 5 | Power is THE constraint | The chip used to be limited by transistor count. Now power limits it. | Phones are limited by **thermal budget (skin temperature)** more than by peak frequency. |
| 6 | **Dark silicon** | You can't power every transistor at once within the thermal budget, so parts of the chip stay off. | This is why phones use **big.LITTLE / heterogeneous cores** and accelerators (DSP, NPU). |
| 7 | **Energy per operation** | 1 GOPS @ 1 W and 0.1 GOPS @ 0.1 W both cost **1 nJ/op**. Slowing down does not improve efficiency. | ⭐ The most important conceptual slide. |
| 8 | Static vs dynamic | Leakage flows all the time. Switching power flows only on transitions. | — |
| 9 | Inverter derivation | Charging C from the rail draws CV² from the supply. ½CV² is lost in the PMOS and ½CV² is stored, then lost in the NMOS on discharge. | ⭐ *"Where does the energy go?"* |
| 10 | Full power equation | Sum over all nodes. The clock has α = 1. | Why is the clock tree so expensive? α = 1 and the capacitance is huge. |
| 11 | Energy equation | Energy = Σ switching + leakage × time. | — |
| 12 | **Speed–energy curve** | Lowest V<sub>DD</sub> is not always best. The energy·delay optimum is around 0.6–0.8 V. | ⭐ Explain the U-shaped energy curve. |
| 13–17 | **4 scenarios** | Idle, Off, energy-only, energy under a deadline. | ⭐ See [§7](#7--the-4-scenarios-slides-1317). |
| 15 | **Sleep transistors** | High-V<sub>t</sub> header/footer switches that cut the supply. | ⭐ See [§9](#9--clock-gating-power-gating-sleep-transistors-idle-states). |
| 19 | **Energy per µ-op table** | DRAM (nJ) ≫ SRAM ≫ ALU ≫ register. Moving data costs more than computing on it. | ⭐ *"Where would you optimize first?"* Memory traffic. |
| 20 | Power breakdown | **Clock 20–40 %**, interconnect 20–40 %, leakage is a large share of memory power. | Why clock gating is the first thing to do. |
| 21 | 3DIC | Shorter wires mean less capacitance and so less data-movement energy. | — |
| 22 | CAD power estimation | Fixed α (rough) vs simulation-derived α (accurate, from SAIF/VCD/FSDB). | ⭐ See [§11](#11--how-to-find-wasted-power). |
| 23 | Smart design | Fewer expensive µ-ops, use muxes instead of arithmetic, fewer registers and memory accesses, **avoid wasted toggling**. | — |
| 24–26 | **Toggle reduction** | **Operand isolation** (AND or mux with 0) and **input freezing** (hold with a register). | ⭐ See [§10](#10--useless-toggling--slides-2426-explained-and-extended). |
| 27 | Summary | DRAM > SRAM > Arith > Reg. Off-chip > on-chip > 3DIC. **Adding pipeline registers increases energy per op.** | — |

### Slide 9: where the energy goes

```
          VDD
           │
        ┌──┴──┐  PMOS ON ── charging: supply delivers Q·VDD = C·VDD²
  in ──►│     │              ½·C·VDD² burned in PMOS (heat)
        └──┬──┘              ½·C·VDD² stored on capacitor
           ├────── out
           │       ═╪═ C_load
        ┌──┴──┐  NMOS ON ── discharging: the stored ½·C·VDD² is burned in NMOS
        │     │
        └──┬──┘
          GND
  One full 0→1→0 cycle draws C·VDD² from the supply. α counts these full cycles.
```

> 🎯 **Common trap:** "Every transition costs CV²." That's wrong. Only the 0→1 transition draws charge from the supply. One rise plus one fall together cost CV². If you count each edge as CV², your estimate is **2× too high**.

---

## 3. 🔧 Dynamic power — every knob explained

| Knob | How to reduce it | What it costs you | Who controls it |
|---|---|---|---|
| **α (activity)** | Clock gating, operand isolation, data gating, glitch reduction, bus encoding (Gray / bus-invert), avoiding speculative work | Area, enable logic on the critical path, verification effort | **RTL designer** ✅ |
| **C (capacitance)** | Smaller cells, shorter wires, better floorplan, narrower datapaths, banked memories | Weaker drive means slower gates | Physical design + architecture |
| **V<sub>DD</sub>** (squared!) | DVFS, multi-voltage islands, near-threshold operation | **Slower gates**, timing closure at many corners, level shifters, SRAM V<sub>min</sub> floor | Architecture + PMIC + software (governor) |
| **f** | DVFS, run slower | Longer task time, missed deadlines | Software / power manager |

> 🧠 **Why V<sub>DD</sub> is the most powerful knob:** power ∝ V². And because delay rises as V falls, f must also fall, so **P ∝ V²·f ≈ V³** under DVFS. A 20 % voltage drop gives about 0.8³ ≈ **0.51×**, roughly **half the dynamic power**.

### What you can and cannot change (a practical answer)

| ✅ Can change (as a CPU RTL/LP engineer) | ❌ Usually cannot change |
|---|---|
| Clock-gating enables and their granularity | Process node, V<sub>t</sub> flavors offered by the foundry |
| Operand isolation, data gating, FIFO/RF read enables | The physics of leakage vs temperature |
| Power-domain partitioning (UPF) and retention choices | Regulator ramp rate and PLL relock time (owned by the PMIC/clock team) |
| Micro-architecture: fewer reads, predictor filtering, way prediction | The workload the customer runs |
| Encodings (one-hot vs binary, Gray counters) | SRAM V<sub>min</sub> floor (bitcell stability) |

---

## 4. 🧊 Static (leakage) power

$$
I_{sub} \propto e^{\frac{V_{GS}-V_t}{n\,v_T}}\left(1-e^{-V_{DS}/v_T}\right),\qquad v_T = kT/q \approx 26\text{ mV at }300\text{ K}
$$

**What to say in simple terms:**
- Leakage is **exponential in V<sub>t</sub>**. About every 60–100 mV lower V<sub>t</sub> gives about **10× more leakage**.
- It is **exponential in temperature**. Hotter means more leakage, which means more heat (positive feedback).
- It **depends on V<sub>DD</sub>** through DIBL. Lower V<sub>DD</sub> also reduces leakage current, not just leakage power.
- It flows **whether or not the clock is running**. Clock gating does **nothing** to leakage.

| Technique | Saves | Cost |
|---|---|---|
| **Multi-V<sub>t</sub> cells** (HVT off critical path, LVT/ULVT only where needed) | 2–10× leakage on non-critical cells | Slower cells, so only usable where there is slack |
| **Power gating / sleep transistors** | ~all leakage in the domain | State lost (unless retained), wake latency, rush current, area, IR drop |
| **Body biasing** (reverse body bias raises V<sub>t</sub>, mainly in FD-SOI) | Tunable leakage | Process support required |
| **Lower V<sub>DD</sub> / retention voltage** | Leakage through DIBL | Must stay above the retention V<sub>min</sub> |
| **Transistor stacking** | 2 off devices in series leak much less (stack effect) | Slower |

---

## 5. ⚖️ Power vs energy — the trap interviewers love

> 🔋 **Battery = energy (joules). Thermal = power (watts). Always ask which one is the constraint.**

| If the interviewer says… | They are really asking about… | The right metric |
|---|---|---|
| "Battery life" | Energy over a workload | **J / task** or J / instruction |
| "The phone gets hot" / "throttling" | Sustained power | **W** (and power density W/mm²) |
| "Performance at the same battery" | Efficiency | **Perf / W** = ops / J |
| "Balance speed and energy" | Both | **EDP** = E·t, or **ED²P** = E·t² (when voltage scaling is available) |

**Race-to-idle vs. pace-to-idle:**
- **Race-to-idle:** finish fast at a high operating point, then power-gate. This wins when **leakage/platform power is large** and the idle state is deep and cheap to enter.
- **Pace (crawl)-to-deadline:** run at the lowest V/f that still meets the deadline. This wins when **dynamic power dominates** and V can actually drop, because the V² saving is real.
- If voltage **can't drop** (already at V<sub>min</sub>), slowing down only adds leakage time, so race-to-idle wins.

---

## 6. 📉 Speed–energy trade-off

```
 Energy/op
   │ \                                       /
   │  \  leakage energy rises           /    dynamic CV² rises
   │   \ (task takes forever)        /
   │    \                         /
   │     \___               ___/
   │         \_____★_______/        ★ = minimum-energy point (often near/sub-Vt ~0.3–0.5 V)
   │                ▲                  
   │                └── EDP optimum is at higher V (~0.6–0.8 V per slide 12)
   └───────────────────────────────────────────► VDD
        ~Vt        2Vt                  nominal
```

**Why the curve turns back up at very low V:** delay grows exponentially below about 2V<sub>t</sub>, so `t_task` explodes and `P_leak · t_task` dominates.

**Practical problems at low V<sub>DD</sub> (slide 16):**
1. The spread between t<sub>min</sub> and t<sub>max</sub> grows a lot. Variation is huge, which makes hold **and** setup closure painful.
2. The library must be characterized at those voltages.
3. SRAM bitcells fail first, so memories need a separate, higher rail or assist circuits.

---

## 7. 🗺️ The 4 scenarios (slides 13–17)

```mermaid
flowchart TD
    A[Is the unit needed right now?] -->|Yes, at full speed| B[Run at nominal V/f]
    A -->|Yes, but lightly loaded| C["Scenario 1 · IDLE-ish<br/>DVFS + fine clock gating"]
    A -->|No, for a long time| D["Scenario 2 · OFF<br/>Clock gate + power gate<br/>(sleep transistors, retention?)"]
    B --> E{Is there a deadline?}
    E -->|No deadline| F["Scenario 3 · Energy only<br/>Lowest Vdd, maybe sub-Vt"]
    E -->|Deadline / perf target| G["Scenario 4 · Energy under constraint<br/>Pick V/f at energy·delay optimum<br/>+ kill useless toggling"]
```

| # | Scenario | Real example | Main tools | Catch |
|:--:|---|---|---|---|
| **1** | **Low power in idle / light load** | CPU waiting for a keystroke, scrolling a webpage | **DVFS**, clock gating | Transitions are **not instant** (PLL relock, regulator ramp: µs). |
| **2** | **Zero power when off** | Camera JPEG engine while the camera app is closed; SIMD unit during scalar code | **Clock gating** (dynamic → 0) + **power gating** (leakage → 0) | State is lost unless retained. Wake latency, rush current, isolation cells. |
| **3** | **Minimum energy, no performance constraint** | Hearing aid, wristwatch, sensor hub | **Lowest V<sub>DD</sub>** (near/sub-threshold) | Timing convergence is hard (huge min/max spread). Most products use 0.6–1 V in practice. |
| **4** | **Minimum energy under a performance target** | Every modern phone CPU: "render this frame in 16.6 ms" | V/f at the EDP optimum, plus **architecture and RTL to cut useless µ-ops and toggles** | The work you remove must not hurt the critical path. |

> 🎯 **Interview framing for a CPU role:** a Snapdragon CPU lives in **all four** scenarios within one second. Your job is to make transitions between them cheap and safe.

---

## 8. 🎚️ DVFS deep dive

**Idea:** frequency needs a minimum voltage (f<sub>max</sub>(V)). If you don't need the frequency, drop the voltage too. That is where the V² saving comes from.

$$
f_{max} \propto \frac{(V_{DD}-V_t)^{\alpha_{sat}}}{V_{DD}},\quad \alpha_{sat}\approx 1.3\text{ (velocity saturated)}
$$

### The safe ordering rule ⭐

```
  Going UP (faster):    1. Raise V  ──► 2. wait for V to settle ──► 3. Raise f
  Going DOWN (slower):  1. Lower f  ──► 2. Lower V
```

> ❓ **Why?** At every instant, the current frequency must be ≤ f<sub>max</sub>(current V). If you raise f first, the logic is too slow for one or more cycles and you get **setup violations**: silent data corruption.

### What a real CPU DVFS system has

| Block | Role |
|---|---|
| **OPP table** (operating performance points) | Discrete (V, f) pairs signed off in STA at every corner |
| **Governor** (software, e.g. schedutil) | Picks the OPP based on load |
| **PMIC / on-die LDO** | Changes voltage (µs-scale ramp) |
| **PLL / clock divider / glitch-free mux** | Changes frequency (PLL relock is µs; a divider switch is ns) |
| **AVS / CPR (adaptive voltage scaling)** | On-die ring oscillators / critical-path monitors lower V to *this chip's* real need (process + temperature) |
| **Droop detector / clock stretcher** | Responds within a few cycles to di/dt voltage droop by stretching the clock |

### ❓ DVFS interview questions

<details>
<summary><b>Q1.</b> A core runs at 1.0 V, 2 GHz. Dynamic power = 2 W, leakage = 0.4 W. You move to 0.8 V, 1.4 GHz. Assume leakage scales ∝ V³ (DIBL + V). What is the new power, and what is energy per task if the task is 2×10⁹ cycles?</summary>

**Dynamic:** 2 W × (0.8)² × (1.4/2) = 2 × 0.64 × 0.7 = **0.896 W**
**Leakage:** 0.4 × 0.8³ = 0.4 × 0.512 = **0.205 W**
**Total:** ≈ **1.10 W** (was 2.4 W, so 54 % lower power)

**Time:** 2e9 / 2e9 = 1.0 s → 2e9 / 1.4e9 = **1.43 s**
**Energy:** before = 2.4 J. After = 1.10 × 1.43 ≈ **1.57 J**, a **35 % saving**.

**Reasoning:** power fell 54 % but energy fell only 35 %, because leakage now accumulates for 43 % longer. Always convert to **energy per task** before claiming a win.

</details>

<details>
<summary><b>Q2.</b> Why might DVFS to a lower point <i>increase</i> energy for a memory-bound workload? And why might it <i>decrease</i> it more than expected?</summary>

- **Increase:** if the core rail cannot drop further (already at V<sub>min</sub>, or shared with another busy cluster), lowering f only stretches time, so leakage energy goes up. Uncore/DRAM/platform power is also "on" longer.
- **Decrease more than expected:** a memory-bound workload stalls on DRAM, whose latency is in **nanoseconds, not cycles**. Lowering core f barely increases runtime because stall time stays fixed, so you get the V² saving almost for free. This is why governors look at **memory stall ratio**, not just utilization.

</details>

<details>
<summary><b>Q3.</b> The voltage regulator takes 20 µs to ramp. A burst of work arrives that needs high frequency for 10 µs. What do you do?</summary>

Don't change V. A 20 µs ramp for a 10 µs burst means you arrive late and pay transition energy for nothing. Options:
1. Handle the burst at the current OPP if latency allows.
2. Keep a **frequency-only boost** within the headroom of the current voltage (OPPs often have slack).
3. Use **hysteresis** in the governor so short bursts don't trigger transitions.
4. In hardware, fast **clock dividers** change f in nanoseconds at fixed V.

**Rule:** only transition if `E_saved_during_residency > E_transition` **and** the latency is acceptable. That gives a *break-even time*.

</details>

<details>
<summary><b>Q4.</b> Two cores share a voltage rail. Core A needs 2 GHz, core B needs 500 MHz. What happens to B's power, and how can you fix it architecturally?</summary>

The rail must satisfy the **highest** demand, so B runs at A's voltage. B can drop f but not V, so it gets only a linear saving instead of a quadratic one. Fixes: **per-core rails/LDOs** (area, cost), move B's task to a little core on another rail (**scheduler / big.LITTLE**), or race B to idle and power-gate it.

</details>

<details>
<summary><b>Q5 (hard).</b> STA is signed off at the OPP table points only. During a transition, the voltage ramps from 0.9 V to 0.7 V while the clock stays at the 0.7 V point's frequency. Is that safe? What about during the upward ramp?</summary>

- **Downward** (f already lowered to f(0.7 V)): every intermediate V is ≥ 0.7 V, so the logic is faster than required. **Safe**, as long as **hold** is clean at the higher voltage (faster gates make hold *worse*). Hold must be signed off across the whole range, not just at the endpoints.
- **Upward** with f raised only after V has settled: also safe.
- **The real risk** is **di/dt droop** when the frequency steps up, since current jumps instantly. You need guardband, droop detection or adaptive clocking.

</details>

---

## 9. 💤 Clock gating, power gating, sleep transistors, idle states

### 9.1 The ladder of idle states (deeper = more savings, slower wake)

| State | What's done | Dynamic | Leakage | State kept? | Wake latency |
|---|---|:--:|:--:|:--:|---|
| **Run** | Normal | ✔ | ✔ | ✔ | — |
| **Fine clock gating** | Gate idle units cycle by cycle (ICG cells) | ~0 in gated logic | ✔ full | ✔ | **0–1 cycle** |
| **WFI / core clock-gated** (C1-like) | Whole core clock stopped | ~0 | ✔ full | ✔ | ~10s of ns |
| **Retention** | V lowered to the retention minimum, or power gated with retention flops | 0 | ↓ reduced | ✔ (retention flops / SRAM) | ~µs |
| **Power collapse** (C3/C4-like) | Sleep transistors off | 0 | **~0** | ✘ (save/restore to memory) | **µs – 100s of µs** |
| **Cluster / rail off** | PMIC turns the rail off | 0 | 0 | ✘ | ms |

> 📐 **Break-even time:** enter a deeper state only if the expected idle time is longer than
> $$ t_{BE} = \frac{E_{enter}+E_{exit}}{P_{shallow}-P_{deep}} $$
> The CPU idle governor predicts idle time from timers and history and picks the deepest state whose break-even time and wake latency fit.

### 9.2 Clock gating (the ICG cell)

```
            ┌──────────┐
   EN  ────►│D  LATCH Q├──┐       Latch is transparent when CLK is LOW,
            │  (active │  │       so EN is captured while CLK is low and
   CLK ──┬─►│  low)    │  │       held stable while CLK is high.
         │  └──────────┘  ▼
         │              ┌───┐
         └─────────────►│AND├────► GCLK   (glitch-free gated clock)
                        └───┘
```

> ❓ **Why not just `assign gclk = clk & en;`?** If EN changes while CLK is high, GCLK gets a **glitch** (a runt pulse), which can clock flops falsely. The latch freezes EN during the high phase.
>
> 📝 **Slide 14 note:** "Designed by clock tree designer, not inserted in RTL." In practice you write an **enable** in RTL (`if (en) q <= d;`) and the synthesis tool (`set_clock_gating_style`, `insert_clock_gating` / `compile_ultra -gate_clock`) swaps it for an ICG. **Never build gated clocks out of plain logic in RTL.**

### 9.3 Power gating with sleep transistors (slide 15)

```
         VDD (always-on)
          │
      ┌───┴───┐
SLEEP─┤ HEADER│  High-Vt PMOS (huge, low leakage when OFF)
      └───┬───┘
          │  VVDD  (virtual VDD, collapses when sleeping)
   ┌──────┴────────────┐
   │   Gated logic     │──► outputs ──► [ISOLATION cell] ──► always-on logic
   │   (low-Vt, fast)  │                 clamps to 0/1 when off
   └──────┬────────────┘
          │ (optional NMOS FOOTER to GND)
         GND
```

| Component | Why it's needed |
|---|---|
| **Header (PMOS) / footer (NMOS) switch** | High-V<sub>t</sub>, so it leaks very little when off. It is wide, to keep IR drop small when on. |
| **Isolation cells** | A powered-off output floats at an unknown value and can cause crowbar current or bad logic in the always-on domain. Clamp it. |
| **Retention flops** (balloon latch on the always-on rail) | Save critical state (PC, config) without spilling to memory |
| **Level shifters** | Needed when domains run at different voltages |
| **Power-switch daisy chain** | Turn switches on *gradually* to limit **rush (in-rush) current**. Otherwise a big di/dt droops the rail and upsets neighboring logic. |
| **Power-management controller (PMU FSM)** | Sequences: stop clock → isolate → save → switch off, and the reverse on wake |
| **UPF / CPF** | The file that describes domains, switches, isolation and retention for tools |

### 9.4 Power-down and power-up sequence ⭐ (frequently asked)

```
  POWER DOWN                          POWER UP
  1. Drain pipeline / stop new work   1. Turn on switches (staggered)
  2. Gate the clock                   2. Wait for VVDD good (ack chain)
  3. Assert ISOLATION                 3. Assert reset (if no retention)
  4. SAVE retention state             4. RESTORE retention state
  5. Turn OFF sleep switches          5. De-assert ISOLATION
                                      6. Ungate the clock
```

> 🎯 **Mnemonic:** **"C-I-S-O down, O-R-I-C up"**: Clock, Isolate, Save, Off… then On, Restore, de-Isolate, Clock. Restore happens *before* isolation is released, so garbage never escapes.

### ❓ Sleep / idle interview questions

<details>
<summary><b>Q1.</b> A NEON/SIMD unit leaks 30 mW. Powering it off and on costs 3 µJ total (switch charging, rush current, state restore). For what idle duration is power-gating worth it? What would you also want to know?</summary>

Break-even: t = 3 µJ / 30 mW = **100 µs**. Gate only if the predicted idle time is > 100 µs, ideally with some margin.
You'd also want: **wake latency** (does it stall the next SIMD instruction?), how **predictable** idle is (scalar phases), whether **clock gating alone** gets most of the benefit, and whether retention is needed (SIMD registers belong to the architectural state, so the OS or hardware must save them, or the unit is gated only when the register state is dead).
**Bonus:** hardware can use a "power down after N idle cycles" counter with hysteresis.

</details>

<details>
<summary><b>Q2.</b> Why are sleep transistors high-V<sub>t</sub> while the logic inside is low-V<sub>t</sub>? What's the downside of the header?</summary>

This is **MTCMOS**. Low-V<sub>t</sub> logic is fast in active mode. In sleep, the high-V<sub>t</sub> switch is off, so the series stack is limited by its very small leakage. **Downsides:** the header adds series resistance, which causes an IR drop on VVDD and makes the logic slower (so the header must be sized wide); area overhead; wake-up time; rush current.

</details>

<details>
<summary><b>Q3.</b> After a power-gated domain wakes up, a downstream always-on block sees a random value for one cycle. What went wrong?</summary>

**Isolation was released too early**: before the domain's outputs were valid (reset/restore not finished, or VVDD not fully up). Fix the sequence: wait for the power-good acknowledgment, then restore, then de-isolate. Also check that the isolation enable itself is driven from the **always-on** domain.

</details>

<details>
<summary><b>Q4.</b> Does clock gating reduce leakage? Does power gating reduce dynamic power?</summary>

Clock gating: **no** reduction in leakage (the transistors are still powered). Power gating: yes, both go to roughly zero, but you must clock-gate *first* anyway to stop switching during the transition. In older nodes dynamic power dominated, so clock gating alone was enough. In advanced nodes leakage is large, so power gating is needed (slide 14: "In advanced nodes, reduce leakage power to zero").

</details>

---

## 10. 🔁 Useless toggling — slides 24–26 explained and extended

### 10.1 The slide example in simple terms

```verilog
always @(posedge clock)
  if (C) D <= A + B;   // use the sum
  else   D <= A;       // ignore the sum
```

```
   A ──┬──────────┐
       │  ┌─────┐ │
       └─►│     │ └──►│0
   B ────►│  +  ├────►│1  MUX ──► D (flop)
          └─────┘     │ sel=C
```

**The problem:** the adder is **combinational**, so it evaluates whenever A or B changes, **even when C = 0 and nobody uses the sum**. All 32 bits of the carry chain toggle for nothing. That is wasted power.

**Fix 1 — Operand isolation (slides 24–25):**

```verilog
assign E = C ? A : 32'd0;   // AND-gates on adder inputs
assign F = C ? B : 32'd0;
always @(posedge clock)
  if (C) D <= E + F;
  else   D <= A;
```

When C = 0, the adder inputs sit at 0, so the adder stops switching.

> ⚠️ **Slide 25: "Only useful if C is low more than 50 % of the time."** Why? Each time C toggles, the inputs jump between 0 and real values, which causes *extra* toggles in the adder. The isolation gates also add their own capacitance. If C is mostly 1, you pay overhead and save almost nothing. It also adds an AND gate in front of the adder, which **lengthens the critical path**.

**Fix 2 — Hold / freeze the inputs (slide 26):** instead of forcing 0, register the operands and **only load them when the result will be used**:

```verilog
always @(posedge clock)
  if (C) begin A_q <= A; B_q <= B; end   // enable => becomes clock-gated flops
// MULT sees A_q, B_q which don't move when C==0
```

Holding the **previous** value is better than forcing 0, because when the unit wakes again the inputs change only by the real data delta, not from 0 to data. The cost is extra flops (more clock load). That is worth it for a **multiplier** (large, deep, glitchy) but not for a small adder.

### 10.2 One step further — how a real CPU does it

| Technique | Where in a CPU | Idea |
|---|---|---|
| **Operand isolation / data gating** | Integer multiplier, divider, FP units, AGUs | Hold operands when the issue slot has no valid µ-op of that type |
| **Valid-qualified pipeline enables** | Every pipeline register | `if (valid_in && !stall) stage_q <= ...`. Bubbles and stalls don't move the datapath, and synthesis turns this into clock gating. |
| **Don't clear what's invalid** | Payload of flushed µ-ops | On flush, clear only the **valid bit**, not the 64-bit payload (clearing the payload toggles 64 flops for nothing) |
| **Read-port enables** | Register file, caches, BTB, TLB | Don't read the RF for an operand obtained through bypass. Don't read BTB/predictors for non-branches (pre-decode filter). |
| **Way prediction / way memoization** | L1 I-cache and D-cache | Read 1 way instead of 4–8 in parallel. This saves a lot of SRAM read energy. |
| **Filter caches / L0 loop buffer** | Front end | Tight loops replay from a small buffer, so the I-cache and decoders are clock-gated |
| **Narrow-width detection** | ALU, RF | If the upper 32 bits are zero or sign-extension, gate the upper half |
| **Glitch reduction** | Adders, multipliers | Balance path delays and add pipeline flops in the Wallace tree (glitches can be 20–60 % of multiplier power) |
| **Bus encoding** | Long buses, memory interfaces | Bus-invert coding: if > N/2 bits would flip, send the inverse plus 1 invert bit. Gray-code addresses for sequential access. |
| **Hierarchical clock gating** | Whole design | Gating near the root saves the clock-tree buffers too, not just the leaf flops |
| **Avoid wasted speculation** | Front end / LSU | Throttle fetch when branch confidence is low. Each wrong-path µ-op is pure wasted energy. |

### 10.3 How to decide (the engineer's checklist)

```
For a candidate block X:
 1. What fraction of cycles is X's output actually USED?        (utilization u)
 2. When unused, do X's inputs still change?                    (wasted activity)
 3. Energy of X per evaluation  vs  overhead of gating logic     (big X => worth it)
 4. Is the enable available EARLY enough? (timing!)
 5. Does gating change function? (equivalence check / LEC must pass)
 Gate if:  (1-u) * E_wasted  >  E_overhead_per_cycle    and timing closes.
```

---

## 11. 🔍 How to *find* wasted power

| Step | Tool / artifact | What you look for |
|---|---|---|
| 1. Simulate realistic workloads | VCS/Xcelium → **SAIF / FSDB / VCD** | Real α per net (slide 22, method 2) |
| 2. Power analysis | **PrimeTime PX/PTPX**, Joules, PowerArtist, Spyglass Power | Power by hierarchy, by group (clock / register / combinational / memory / leakage) |
| 3. Clock-gating efficiency report | Synthesis / power tool | % of flops gated, **% of cycles the gate is actually off** |
| 4. "Wasted toggle" query | Script: toggles on a unit's inputs while its `valid`/`sel` = 0 | ⭐ This finds isolation candidates |
| 5. Glitch analysis | Timing-aware (delay-annotated) simulation | Nets with toggles ≫ 2 × functional toggles |
| 6. Idle-state residency | Performance counters, emulation (Palladium/Zebu) | Is the unit sitting in a shallow state when it could be deeper? |
| 7. Peak power / di/dt | Vector-based IR-drop analysis (RedHawk/Voltus) | Worst windows (power viruses) |

> 💡 The key metric: **"redundant toggle ratio"** = toggles while the output is unused ÷ total toggles. High ratio + large capacitance = your best target.

---

## 12. 🧮 Formula-based interview questions

<details>
<summary><b>F1.</b> A 64-bit bus, 2 mm long, wire cap 0.2 fF/µm, V = 0.8 V, f = 2 GHz, random data. Power?</summary>

C per bit = 0.2 fF/µm × 2000 µm = 400 fF. Random data: P(0→1 per cycle) = 0.25, so α = 0.25.
P = 64 × 0.25 × 400e-15 × 0.64 × 2e9 = **8.19 mW**.

Follow-up: with **bus-invert** coding, the maximum flips per transfer drop from 64 to 32 and average activity falls by ~15–20 % for random data. For sequential addresses, Gray code gives about 1 bit flip per increment instead of ~2 on average with binary.

</details>

<details>
<summary><b>F2.</b> The clock tree is 35 % of a core's 1 W. Clock gating stops the clock to 60 % of flops for 50 % of cycles. Leaf flops plus local buffers below the ICGs are 70 % of clock power. Savings?</summary>

Gatable clock power = 0.35 W × 0.70 = 0.245 W. Saved = 0.245 × 0.60 × 0.50 = **73.5 mW** (≈ 7.4 % of total).
**Insight:** the 30 % of clock power *above* the ICGs (the global tree) is untouched. That is why **hierarchical / coarse gating near the root** matters. Also subtract the ICG cells' own power.

</details>

<details>
<summary><b>F3.</b> Why does the clock have α = 1 while "maximum for glitch-free logic" is 0.5 (slide 10)?</summary>

The clock rises **every** cycle, so it makes one 0→1 per cycle: α = 1. A data signal is sampled once per cycle and can change at most once per cycle, so the fastest pattern is 0,1,0,1…, which is **one 0→1 every two cycles**: α = 0.5. With glitches, α can exceed 0.5, because there are multiple transitions inside one cycle.

</details>

<details>
<summary><b>F4.</b> Leakage doubles every 10 °C. A die at 85 °C leaks 300 mW. What does it leak at 105 °C? Why could this become unstable?</summary>

+20 °C means 2² = 4×, so **1.2 W**. The extra power raises temperature (θ<sub>JA</sub> × P), which raises leakage further: **thermal runaway** if d(P<sub>leak</sub>)/dT · θ > 1. This is why thermal throttling and leakage-aware DVFS exist.

</details>

<details>
<summary><b>F5.</b> You add a pipeline stage to a 1-stage MAC to reach higher frequency. Does energy per MAC go up or down? (slide 27)</summary>

At the **same voltage**, energy per op goes **up**: more flops and more clock load per op ("adding pipeline registers increases energy/op"). **But** if the shorter critical path lets you run the original throughput at a **lower V<sub>DD</sub>**, the V² saving can outweigh the register overhead. This is the classic **pipelining for low power** argument (Chandrakasan). An extra benefit is that the register also **stops glitch propagation**.

</details>

<details>
<summary><b>F6.</b> From the slide 19 table: a loop does one 32-bit MAC and one DRAM read per iteration. Where does the energy go, and what's your fix?</summary>

MAC ≈ 19 pJ, DRAM ≈ 4.8 nJ, so **DRAM is ~250× the compute**. Optimizing the MAC is pointless. Fix the **data movement**: tiling/blocking so data stays in SRAM (~100 pJ) or registers (~12 pJ), compression, and data reuse. This is the core argument behind every NPU design.

</details>

---

## 13. 💻 Small RTL coding questions

> Each one is deliberately **tiny**. The interviewer cares about the one or two lines that create or kill toggles.

### 🧩 C1 — Spot the waste (multiplier result path)

```verilog
// Find the power bug.
module mul_stage (input clk, input vld, input [31:0] a, b, output reg [63:0] p);
  wire [63:0] prod = a * b;
  always @(posedge clk)
    if (vld) p <= prod;
endmodule
```

<details>
<summary>✅ Solution & reasoning</summary>

The **flop** is enable-gated (good, it becomes an ICG), but the **multiplier** still evaluates every time `a`/`b` change, even when `vld = 0`. A 32×32 multiplier is huge and glitchy, so this is a large waste.

```verilog
module mul_stage (input clk, input vld, input [31:0] a, b, output reg [63:0] p);
  reg [31:0] a_q, b_q;  reg v_q;
  always @(posedge clk) begin
    v_q <= vld;
    if (vld) begin a_q <= a; b_q <= b; end    // freeze inputs (slide 26)
  end
  wire [63:0] prod = a_q * b_q;               // only moves when new valid data
  always @(posedge clk) if (v_q) p <= prod;
endmodule
```

**Trade-off to mention:** this adds a cycle of latency and 64 flops. If latency can't change, use **AND-isolation** on `a`,`b` with `vld` instead (no extra cycle, but costs the AND delay on the critical path and toggles when `vld` flips).

</details>

### 🧩 C2 — The flush that burns power

```verilog
always @(posedge clk)
  if (flush) begin valid <= 1'b0; data <= 64'd0; end
  else if (in_vld) begin valid <= 1'b1; data <= in_data; end
```

<details>
<summary>✅ Solution & reasoning</summary>

Clearing `data` on flush toggles up to 64 flops (and their fanout) for no functional reason: downstream logic must already qualify `data` with `valid`. It also adds a mux in front of 64 flops.

```verilog
always @(posedge clk) begin
  if (flush)       valid <= 1'b0;
  else if (in_vld) valid <= 1'b1;
  if (in_vld && !flush) data <= in_data;   // data only moves on real writes
end
```

**Caveat to mention:** if `data` is security-sensitive (for example, transient-execution side channels), clearing may be *intentional*. Ask before changing it.

</details>

### 🧩 C3 — Glitch-free clock gate

Write an RTL model of an ICG and explain why `assign gclk = clk & en;` is wrong.

<details>
<summary>✅ Solution & reasoning</summary>

```verilog
module icg (input clk, input en, input se, output gclk);
  reg en_l;
  always @(clk or en or se)        // latch, transparent when clk is LOW
    if (!clk) en_l = en | se;      // se = scan enable: clocks run during test
  assign gclk = clk & en_l;
endmodule
```

- EN is sampled while CLK is low and held while CLK is high, so GCLK can't glitch.
- **`se`** (test enable) forces the clock on during scan shift. Interviewers like this detail.
- **Timing:** `en` must arrive before the **rising** clock edge at the ICG, i.e. **within a half/full cycle earlier than a normal flop**. A clock-gating *setup check* exists, and a late enable is a classic critical path.
- In real flows you **instantiate the library ICG cell** (for example `CKLNQD*`) or let synthesis insert it. You don't write the behavioral model above in production RTL.

</details>

### 🧩 C4 — Counter encoding

An 8-bit address counter on a long bus increments every cycle. Make it lower power.

<details>
<summary>✅ Solution & reasoning</summary>

A binary increment flips **~2 bits on average** (1 + ½ + ¼ + …). A Gray counter flips **exactly 1**.

```verilog
reg [7:0] bin;
always @(posedge clk) if (inc) bin <= bin + 1'b1;
wire [7:0] gray = bin ^ (bin >> 1);   // drive the long bus with gray
```

The internal binary counter is short and local, and the **long, high-capacitance bus** carries Gray. That is where the saving matters. The receiver converts back if it needs binary (or uses Gray directly as a memory address order).

</details>

### 🧩 C5 — Register-file read-port gating (CPU-flavored)

```verilog
// rs1 read happens every cycle.
assign rs1_data = rf[rs1_addr];
```
The µ-op may (a) not use rs1, or (b) get rs1 from the bypass network. Add gating.

<details>
<summary>✅ Solution & reasoning</summary>

```verilog
wire rd_en = uop_vld & uses_rs1 & ~bypass_hit_rs1;
reg  [4:0] rs1_addr_q;
always @(posedge clk) if (rd_en) rs1_addr_q <= rs1_addr;   // address stays put
assign rs1_data = rf[rs1_addr_q];       // with an SRAM/latch RF: drive rd_en to the port
```

With an SRAM/latch-array RF, `rd_en` controls the **wordline/bitline precharge**, which is where the energy goes. Holding the address also stops the read decoder from toggling.
**Timing caution:** `bypass_hit` comes from a tag compare that may itself be late. If it isn't ready in time, gate only on `uses_rs1` (decoded earlier). Mention this trade-off.

</details>

### 🧩 C6 — Bus-invert encoding (advanced)

<details>
<summary>❓ Implement an 8-bit bus-invert encoder: if more than 4 bits would change vs the previous transmitted word, send the inverse and assert <code>inv</code>.</summary>

```verilog
module bus_invert (input clk, input [7:0] d, output reg [7:0] bus, output reg inv);
  wire [7:0] diff = d ^ bus;           // bits that would flip
  wire [3:0] hd   = $countones(diff);  // Hamming distance (SV)
  always @(posedge clk)
    if (hd > 4) begin bus <= ~d; inv <= 1'b1; end
    else        begin bus <=  d; inv <= 1'b0; end
endmodule
// Receiver: data = inv ? ~bus : bus;
```

Worst-case flips drop from 8 to 4 (+1 on `inv`). Only worth it on **high-capacitance** lines (off-chip, long global buses), because the popcount and comparator have their own power and delay.

</details>

---

## 14. 🐍 Scripting questions

### 🐍 S1 — Rank isolation candidates from a toggle dump

You have a CSV from simulation: `cycle,signal,value` for each module's inputs plus its `vld`. Find modules whose **inputs toggle while vld = 0**.

<details>
<summary>✅ Solution (Python)</summary>

```python
import csv
from collections import defaultdict

def wasted_toggles(path, vld_sig, input_sigs):
    last, vld = {}, 0
    wasted = useful = 0
    for cyc, sig, val in csv.reader(open(path)):
        if sig == vld_sig:
            vld = int(val); continue
        if sig in input_sigs:
            v = int(val, 16)
            flips = bin(v ^ last.get(sig, v)).count("1")   # Hamming distance
            last[sig] = v
            if vld: useful += flips
            else:   wasted += flips
    tot = wasted + useful
    return wasted / tot if tot else 0.0

print(f"redundant toggle ratio = {wasted_toggles('mul.csv','mul_vld',{'a','b'}):.1%}")
```

**What to say:** multiply the ratio by the module's switched capacitance (from the power report) to rank candidates by **wasted energy**, not just by toggle count. A high ratio on a tiny module doesn't matter.

</details>

### 🐍 S2 — Pick the best OPP

Given OPPs `[(V, f_GHz), ...]`, a task of `N` cycles, deadline `T`, `C_eff`, and `I_leak(V)`, choose the minimum-energy feasible OPP.

<details>
<summary>✅ Solution (Python)</summary>

```python
def best_opp(opps, N, T, Ceff, ileak):
    best = None
    for V, f in opps:
        t = N / (f * 1e9)
        if t > T: continue                      # misses deadline
        E = N * Ceff * V**2 + V * ileak(V) * T  # leakage over the WHOLE window
        if best is None or E < best[0]:
            best = (E, V, f)
    return best
```

⭐ **The subtle point:** leakage is charged over the **whole window T**, not just t<sub>run</sub>, unless you model a power-gated idle state after finishing. Add `+ P_idle*(T-t)` for that. This one line decides **race-to-idle vs pace**, and interviewers look for it.

</details>

### 🐍 S3 — Idle-state selection with break-even

<details>
<summary>❓ Given states <code>[(name, P_idle_mW, E_transition_uJ, wake_latency_us)]</code>, a predicted idle duration and a latency limit, return the best state.</summary>

```python
def pick_state(states, t_idle_us, lat_limit_us):
    best = None
    for name, p_mw, e_uj, lat in states:
        if lat > lat_limit_us or lat > t_idle_us: continue
        E = p_mw * 1e-3 * t_idle_us * 1e-6 + e_uj * 1e-6   # joules
        if best is None or E < best[0]:
            best = (E, name)
    return best[1] if best else "RUN"
```

This is essentially what the Linux **cpuidle menu/TEO governor** does, using `target_residency` (break-even) and `exit_latency`.

</details>

### 🐍 S4 (TCL) — Clock-gating report

<details>
<summary>❓ In a Synopsys flow, how would you report gating coverage and set gating style?</summary>

```tcl
set_clock_gating_style -sequential_cell latch \
    -positive_edge_logic {integrated} -control_point before \
    -control_signal scan_enable -minimum_bitwidth 4
compile_ultra -gate_clock
report_clock_gating -gating_elements -ungated
report_power -hierarchy -levels 3
```

`-minimum_bitwidth 4` means "don't gate a bank of fewer than 4 flops". A single ICG costs more than it saves on 1–2 flops.

</details>

---

## 15. ⚡ Rapid-fire round

| Question | Short answer |
|---|---|
| Biggest single power consumer in a typical CPU? | Clock network (20–40 %) and memory/caches |
| Clock gating saves what? | Dynamic power of the clock tree + flops below the ICG |
| Why does lower V reduce leakage too? | DIBL: lower V<sub>DS</sub> raises the effective V<sub>t</sub>, and P = V·I |
| What is a "power virus"? | A code sequence that maximizes α everywhere. It's used for peak power / PDN sign-off. |
| Short-circuit power when? | Slow input slew: both NMOS and PMOS conduct briefly. Keep slews sharp. |
| Why can't SRAM go as low as logic? | 6T bitcell read/write stability (static noise margin) fails at low V. Needs assists or a separate rail. |
| What's a retention flop? | A flop with a shadow latch on the always-on rail. It saves state while the main rail is off. |
| Why stagger power-switch turn-on? | Limit rush current and di/dt droop on the shared rail |
| Glitch power in multipliers? | Can be 20–60 %. Fix with path balancing or pipelining. |
| Why not power-gate every unit? | Wake latency, rush current, area, isolation/retention cost, break-even time |
| Gray code where? | Counters/pointers on long buses, async FIFO pointers |
| Energy-optimal V vs EDP-optimal V? | Energy min ≈ near V<sub>t</sub>. EDP optimum is higher (~0.6–0.8 V). |

---

[⬅ Study index](README.md) · [Timing guide ➡](timing.md)
