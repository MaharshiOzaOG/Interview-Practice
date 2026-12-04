# ⚡ CPU Low-Power Design — Interview Guide

> **Based on:** Dr. Paul Franzon, *Digital ASIC Design — Low Power Design* (27 slides)
> **Target role:** CPU Low-Power Design Engineer (Qualcomm-style interview)
> **How to use:** Read the 🧠 concept, then try the ❓ question **before** opening the ✅ solution.
> **Slides:** [LowPower.pdf](slides/LowPower.pdf). The matching 📊 **lecture slides** are shown at the start of each section, right next to the explanation.

[⬅ Study index](README.md) · [UPF guide ➡](upf.md) · [Timing guide ➡](timing.md)

> ## ⭐ Slides 22–26 → [§10](#10--slides-2226-every-topic-and-every-question): one section with every topic and every question
>
> | Slide | Topics (each one has its own heading) | Questions |
> |:--:|---|---|
> | **[22 · Estimating Power Through CAD](#101-slide-22--estimating-power-through-cad)** | [What the tool needs](#1011-what-the-cad-tool-needs-c_node-v_dd-f-and-n_switch) · [**Method 1**](#1012-method-1--assume-a-fixed-n_switch-for-each-node) · [**Method 2**](#1013-method-2--use-logic-simulation-to-calculate-n_switch) · [Method 1 vs 2](#1014-method-1-vs-method-2-side-by-side) · [Tool flow](#1015-method-2-in-practice--the-tool-flow-to-find-wasted-power) | [Q22.1](#-q221--method-1-vs-method-2-in-numbers) · [Q22.2](#-q222-optional--how-are-nodes-not-in-rtl-interpolated) · [S1](#-s1--wasted-toggle-monitor) |
> | **[23 · Reducing Power through Smart Design](#102-slide-23--reducing-power-through-smart-design)** | [**Point 1**](#1021-point-1--use-algorithms-that-require-fewer-high-energy-micro-operations) · [**Point 2**](#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design) · [**Point 3**](#1023-point-3--avoid-wasted-toggling) · [**Point 4**](#1024-point-4--use-synthesis-tools-that-focus-on-minimizing-power-not-area) | [Q23.1](#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go) · [Q23.2](#-q232-optional-coding--symmetric-fir-filter-with-half-the-multipliers) · [Q23.3](#-q233--multiply-by-1-2-4-or-8-without-a-multiplier) · [Q23.4](#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation) · [T4](#-t4--register-file-read-port-gating) · [Q23.5](#-q235-optional-coding--reuse-the-last-register-file-read) · [Q23.6](#-q236--the-units-flops-are-all-clock-gated-can-it-still-waste-power) · [Q23.7](#-q237--what-do-you-give-synthesis-so-it-minimizes-power) · [Q23.8](#-q238--which-point-is-it) |
> | **[24 · Reducing "Useless" toggling at logic level](#103-slide-24--reducing-useless-toggling-at-logic-level)** | [The example](#1031-the-example-an-adder-whose-result-is-used-only-when-c--1) · [Wasted power when C low](#1032-wasted-power-when-c-low) · [Possible ways to reduce power](#1033-possible-ways-to-reduce-power) | [Q24.1](#-q241--what-toggles-when-c--0-and-which-of-it-is-wasted) · [Q24.2](#-q242-optional--spot-the-useless-toggling) · [T2](#-t2--the-flush-that-burns-power) |
> | **[25 · Toggling Reduction](#104-slide-25--toggling-reduction)** | [If C is low a lot](#1041-if-c-is-low-a-lot--force-the-adder-inputs-to-0) · [Only useful if C low > 50 %](#1042-only-useful-if-c-is-low-more-than-50--of-the-time) | [Q25.1](#-q251--why-only-useful-if-c-is-low-more-than-50--of-the-time) · [Q25.2](#-q252-optional--when-isolation-makes-it-worse) |
> | **[26 · Other Alternatives](#105-slide-26--other-alternatives)** | [Store previous value](#1051-store-previous-value-of-a-and-b-in-a-register-used-instead-of-0-input-to-mux) · [Register overhead](#1052-must-consider-power-overhead-of-register-including-extra-c_load-on-clock) · [Adder vs multiplier](#1053-not-likely-to-be-beneficial-here-might-be-beneficial-for-a-larger-design-eg-multiplier) · [The two pictures](#1054-the-two-pictures--energy-wasted-in-mult-and-ffs-that-freeze-its-inputs) | [Q26.1](#-q261--why-not-for-the-adder-but-yes-for-the-multiplier) · [Q26.2](#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it) · [T1](#-t1--a-multiplier-that-works-for-nothing-) · [Q26.3](#-q263-optional-coding--same-freeze-with-one-latch-per-bit) |
>
> Also in §10: [slide 27 summary](#106-slide-27--summary) · [how a real CPU does it (T3, T5)](#107-beyond-the-slides--how-a-real-cpu-reduces-toggling) · [checklist](#108-how-to-decide--the-engineers-checklist) · [rapid-fire](#109--rapid-fire-on-slides-2226)
---

> 📊 **Lecture slides 1–2 (title and objectives)**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 1: Low Power Design](img/lp/s01.png)

![Slide 2: Objectives](img/lp/s02.png)

---

## 📑 Contents

1. [The one equation you must own](#1--the-one-equation-you-must-own)
2. [Slide-by-slide notes](#2--slide-by-slide-notes)
3. [Dynamic power — every knob explained](#3--dynamic-power--every-knob-explained)
4. [Static (leakage) power](#4--static-leakage-power)
5. [Power vs energy — the trap interviewers love](#5-️-power-vs-energy--the-trap-interviewers-love)
6. [Speed–energy trade-off](#6--speedenergy-trade-off)
7. [The 4 scenarios](#7-️-the-4-scenarios-slides-1317)
8. [DVFS deep dive](#8-️-dvfs-deep-dive)
9. [Clock gating, power gating, sleep transistors, idle states](#9--clock-gating-power-gating-sleep-transistors-idle-states) → and the [UPF guide](upf.md)
10. ⭐ **[Slides 22–26: every topic and every question](#10--slides-2226-every-topic-and-every-question)**
    - [🧭 Map: every slide, topic and question](#-map-of-this-section-every-slide-every-topic-every-question)
    - **[10.1 Slide 22 — Estimating Power Through CAD](#101-slide-22--estimating-power-through-cad)**
      - [10.1.1 What the CAD tool needs: C_node, V_DD, f and N_switch](#1011-what-the-cad-tool-needs-c_node-v_dd-f-and-n_switch)
      - [10.1.2 Method 1 — assume a fixed N_switch for each node](#1012-method-1--assume-a-fixed-n_switch-for-each-node)
      - [10.1.3 Method 2 — use logic simulation to calculate N_switch](#1013-method-2--use-logic-simulation-to-calculate-n_switch)
      - [10.1.4 Method 1 vs Method 2 side by side](#1014-method-1-vs-method-2-side-by-side)
      - [10.1.5 Method 2 in practice — the tool flow to find wasted power](#1015-method-2-in-practice--the-tool-flow-to-find-wasted-power)
      - ❓ Questions: [Q22.1 — Method 1 vs Method 2, in numbers](#-q221--method-1-vs-method-2-in-numbers) · [Q22.2 (optional) — How are "nodes not in RTL" interpolated?](#-q222-optional--how-are-nodes-not-in-rtl-interpolated) · [S1 — Wasted-toggle monitor](#-s1--wasted-toggle-monitor)
    - **[10.2 Slide 23 — Reducing Power through Smart Design](#102-slide-23--reducing-power-through-smart-design)**
      - [10.2.1 Point 1 — Use algorithms that require fewer high-energy micro-operations](#1021-point-1--use-algorithms-that-require-fewer-high-energy-micro-operations)
      - [10.2.2 Point 2 — Avoid high-energy micro-operations in detailed design](#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design)
      - [10.2.3 Point 3 — Avoid "wasted toggling"](#1023-point-3--avoid-wasted-toggling)
      - [10.2.4 Point 4 — Use synthesis tools that focus on minimizing power, not area](#1024-point-4--use-synthesis-tools-that-focus-on-minimizing-power-not-area)
      - ❓ Questions: [Q23.1 — A MAC and a DRAM read per loop: where does the energy go?](#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go) · [Q23.2 (optional coding) — Symmetric FIR filter with half the multipliers](#-q232-optional-coding--symmetric-fir-filter-with-half-the-multipliers) · [Q23.3 — Multiply by 1, 2, 4 or 8 without a multiplier](#-q233--multiply-by-1-2-4-or-8-without-a-multiplier) · [Q23.4 — Does an extra pipeline stage raise energy per operation?](#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation) · [T4 — Register-file read-port gating](#-t4--register-file-read-port-gating) · [Q23.5 (optional coding) — Reuse the last register-file read](#-q235-optional-coding--reuse-the-last-register-file-read) · [Q23.6 — The unit's flops are all clock-gated. Can it still waste power?](#-q236--the-units-flops-are-all-clock-gated-can-it-still-waste-power) · [Q23.7 — What do you give synthesis so it minimizes power?](#-q237--what-do-you-give-synthesis-so-it-minimizes-power) · [Q23.8 — Which point is it?](#-q238--which-point-is-it)
    - **[10.3 Slide 24 — Reducing "Useless" toggling at logic level](#103-slide-24--reducing-useless-toggling-at-logic-level)**
      - [10.3.1 The example: an adder whose result is used only when C = 1](#1031-the-example-an-adder-whose-result-is-used-only-when-c--1)
      - [10.3.2 Wasted power when C low](#1032-wasted-power-when-c-low)
      - [10.3.3 Possible ways to reduce power](#1033-possible-ways-to-reduce-power)
      - ❓ Questions: [Q24.1 — What toggles when C = 0, and which of it is wasted?](#-q241--what-toggles-when-c--0-and-which-of-it-is-wasted) · [Q24.2 (optional) — Spot the useless toggling](#-q242-optional--spot-the-useless-toggling) · [T2 — The flush that burns power](#-t2--the-flush-that-burns-power)
    - **[10.4 Slide 25 — Toggling Reduction](#104-slide-25--toggling-reduction)**
      - [10.4.1 If C is low a lot — force the adder inputs to 0](#1041-if-c-is-low-a-lot--force-the-adder-inputs-to-0)
      - [10.4.2 Only useful if C is low more than 50 % of the time](#1042-only-useful-if-c-is-low-more-than-50--of-the-time)
      - ❓ Questions: [Q25.1 — Why "only useful if C is low more than 50 % of the time"?](#-q251--why-only-useful-if-c-is-low-more-than-50--of-the-time) · [Q25.2 (optional) — When isolation makes it worse](#-q252-optional--when-isolation-makes-it-worse)
    - **[10.5 Slide 26 — Other Alternatives](#105-slide-26--other-alternatives)**
      - [10.5.1 Store previous value of A and B in a register, used instead of 0 input to mux](#1051-store-previous-value-of-a-and-b-in-a-register-used-instead-of-0-input-to-mux)
      - [10.5.2 Must consider power overhead of register (including extra C_load on clock)](#1052-must-consider-power-overhead-of-register-including-extra-c_load-on-clock)
      - [10.5.3 Not likely to be beneficial here, might be beneficial for a larger design (e.g. multiplier)](#1053-not-likely-to-be-beneficial-here-might-be-beneficial-for-a-larger-design-eg-multiplier)
      - [10.5.4 The two pictures — energy wasted in MULT, and FFs that freeze its inputs](#1054-the-two-pictures--energy-wasted-in-mult-and-ffs-that-freeze-its-inputs)
      - ❓ Questions: [Q26.1 — Why not for the adder, but yes for the multiplier?](#-q261--why-not-for-the-adder-but-yes-for-the-multiplier) · [Q26.2 — Build slide 26 on the slide-25 adder, and measure it](#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it) · [T1 — A multiplier that works for nothing ⭐](#-t1--a-multiplier-that-works-for-nothing-) · [Q26.3 (optional coding) — Same freeze with one latch per bit](#-q263-optional-coding--same-freeze-with-one-latch-per-bit)
    - **[10.6 Slide 27 — Summary](#106-slide-27--summary)**
    - **[10.7 Beyond the slides — how a real CPU reduces toggling](#107-beyond-the-slides--how-a-real-cpu-reduces-toggling)**
      - ❓ Questions: [T3 — 8-bit address counter on a long bus ⭐](#-t3--8-bit-address-counter-on-a-long-bus-) · [T5 (optional) — Bus-invert encoding](#-t5-optional--bus-invert-encoding)
    - **[10.8 How to decide — the engineer's checklist](#108-how-to-decide--the-engineers-checklist)**
    - **[10.9 ⚡ Rapid-fire on slides 22–26](#109--rapid-fire-on-slides-2226)**
11. [Formula-based interview questions](#11--formula-based-interview-questions)
12. [RTL coding questions: clock gating and power gating](#12--rtl-coding-questions)
13. [SystemVerilog "scripting" questions](#13--systemverilog-scripting-questions)
14. [Rapid-fire round](#14--rapid-fire-round)

---

## 1. 🎯 The one equation you must own

> 📊 **Lecture slides 8, 10, 11**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 8: Power Consumption](img/lp/s08.png)

![Slide 10: Minimizing Power Consumption](img/lp/s10.png)

![Slide 11: Minimizing Energy](img/lp/s11.png)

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

> 📊 **Lecture slides 3–6, 21**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 3: Power Consumption](img/lp/s03.png)

![Slide 4: Power Consumption](img/lp/s04.png)

![Slide 5: Power Consumption](img/lp/s05.png)

![Slide 6: Dark Silicon](img/lp/s06.png)

![Slide 21: 3DIC](img/lp/s21.png)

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
| 13–17 | **4 scenarios** | Idle, Off, energy-only, energy under a deadline. | ⭐ See [§7](#7-️-the-4-scenarios-slides-1317). |
| 15 | **Sleep transistors** | High-V<sub>t</sub> header/footer switches that cut the supply. | ⭐ See [§9](#9--clock-gating-power-gating-sleep-transistors-idle-states). |
| 19 | **Energy per µ-op table** | DRAM (nJ) ≫ SRAM ≫ ALU ≫ register. Moving data costs more than computing on it. | ⭐ *"Where would you optimize first?"* Memory traffic. |
| 20 | Power breakdown | **Clock 20–40 %**, interconnect 20–40 %, leakage is a large share of memory power. | Why clock gating is the first thing to do. |
| 21 | 3DIC | Shorter wires mean less capacitance and so less data-movement energy. | — |
| 22 | **CAD power estimation** | **Method 1:** fixed α (rough). **Method 2:** α from logic simulation (accurate, from SAIF/VCD/FSDB). | ⭐ See [10.1](#101-slide-22--estimating-power-through-cad) and [10.1.5](#1015-method-2-in-practice--the-tool-flow-to-find-wasted-power). |
| 23 | **Smart design 1–4** | (1) fewer expensive µ-ops in the algorithm, (2) muxes instead of arithmetic, fewer registers and memory accesses, (3) **avoid wasted toggling**, (4) power-driven synthesis. | ⭐ See [10.2](#102-slide-23--reducing-power-through-smart-design). |
| 24 | **Useless toggling** | A combinational unit switches on every input change, even when its result is thrown away. | ⭐ See [10.3](#103-slide-24--reducing-useless-toggling-at-logic-level). |
| 25 | **Toggling reduction** | **Operand isolation** (force inputs to 0). Only useful if the result is unused > 50 % of the time. | ⭐ See [10.4](#104-slide-25--toggling-reduction). |
| 26 | **Other alternatives** | **Input freezing**: hold the previous value in a register. Worth it for a multiplier, not a small adder. | ⭐ See [10.5](#105-slide-26--other-alternatives). |
| 27 | Summary | DRAM > SRAM > Arith > Reg. Off-chip > on-chip > 3DIC. **Adding pipeline registers increases energy per op.** | — |

### Slide 9: where the energy goes

> 📊 **Lecture slide 9**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 9: CMOS Circuit](img/lp/s09.png)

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

> 📊 **Lecture slide 7**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 7: Energy per Operation](img/lp/s07.png)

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

> 📊 **Lecture slide 12**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 12: Speed – Energy Tradeoff](img/lp/s12.png)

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

> 📊 **Lecture slides 13, 14, 16–18**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 13: Scenarios](img/lp/s13.png)

![Slide 14: .. Scenarios](img/lp/s14.png)

![Slide 16: Scenarios](img/lp/s16.png)

![Slide 17: … Scenarios](img/lp/s17.png)

![Slide 18: Summary – Sub-module 1](img/lp/s18.png)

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

> 🧭 **This section explains the *ideas*.** The RTL for each idea is in [§12](#12--rtl-coding-questions), and how you *describe* power gating to the tools (UPF) has its own guide: **[UPF guide ➡](upf.md)**.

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
> The CPU idle governor predicts idle time from timers and history and picks the deepest state whose break-even time and wake latency fit. (Coded in SystemVerilog in [§13 S3](#-s3--choose-the-idle-state).)

---

### 9.2 Clock gating: the complete picture

#### What problem does it solve?

A register bank with an enable is normally built as a **mux in front of every flop**. When `en = 0`, the mux feeds the old value back. The flop holds its value, **but its clock pin still toggles every cycle**, and so does the clock buffer tree that feeds it.

```
   WITHOUT clock gating                         WITH clock gating
                                                         ┌──────┐
        en                                    en ───────►│      │
         │                                               │ ICG  ├── gclk ──┬──► 32 flops
   d ──►[MUX]──►[32 flops]──► q               clk ──────►│      │          │    (clock pins
   q ───┘  ▲         ▲                                   └──────┘          │     stop when en=0)
        feedback    clk ← toggles EVERY cycle   d ─────────────────────────┘  (no mux needed)
                         even when en = 0
```

Clock pins have α = 1 and the clock tree is **20–40 % of chip power** (slide 20). Stopping the clock to idle flops is the **single biggest dynamic-power saving** in a CPU.

#### Why a special cell (ICG) and not an AND gate?

`gclk = clk & en` **glitches** if `en` changes while `clk` is high: you get a short "runt" pulse that can clock flops falsely. The **Integrated Clock Gating (ICG)** cell puts a **latch** in front of the AND gate: the latch freezes `en` while `clk` is high, so `gclk` can only ever produce **full-width** pulses.

```
            ┌───────────┐
   EN ─────►│D   LATCH Q├── en_lat ──┐
   TE ─(OR)►│ (open when│           ▼
            │  CLK = 0) │        ┌─────┐
   CLK ──┬─►│G          │        │ AND ├────► GCLK
         │  └───────────┘        └─────┘
         └──────────────────────────▲
```
The waveforms (why the AND glitches and why the latch fixes it) are worked out step by step in [§12 CG1–CG2](#-cg1--why-is-clk--en-not-a-clock-gate-).

#### Who does what (a very common interview question)

| Step | Who | What they actually do |
|---|---|---|
| 1 | **RTL designer (you)** | Write registers **with a clean enable**: `if (en) q <= d;`. Choose *where* enables exist (per pipeline stage, per unit). Make enables available **early** in the cycle. |
| 2 | **Synthesis tool** | Finds banks of flops sharing an enable and **replaces the mux with one ICG cell** (`set_clock_gating_style`, `-gate_clock`). Skips banks smaller than the minimum width (e.g. < 3–4 flops). |
| 3 | **Clock-tree (CTS) engineer** | Places ICGs in the clock tree, balances skew **through** the ICG, decides about cloning ICGs near their flops. Slide 14: *"Designed by clock tree designer, not inserted in RTL."* |
| 4 | **RTL designer (again)** | For **coarse** gating of a whole unit, you *do* instantiate the library ICG cell by hand (e.g. in a clock-control block), never a plain AND gate. |

#### The three levels of clock gating

```
                       ┌─ coarse ICG (whole core: WFI) ─┐
   PLL ──► clock root ─┤                                ├─► unit ICG (FPU, SIMD) ─► stage ICGs ─► flops
                       └────── global buffers ──────────┘
   Gating near the ROOT saves the buffers too.   Gating near the LEAVES is finer (more often off).
```

| Level | Example | Saves | Enable comes from |
|---|---|---|---|
| **Fine (register level)** | A pipeline stage register | Leaf flops + local clock wires | `valid`, `stall`, write enables (inferred by synthesis) |
| **Coarse (unit level)** | Whole FPU, SIMD unit, predictor | That unit's whole clock subtree | "Unit idle for N cycles" logic ([§12 CG7](#-cg7--auto-clock-gate-a-unit-after-n-idle-cycles-)) |
| **Architectural** | Core in WFI, cluster idle | Big buffers near the root | Software instruction (WFI) + power controller |

#### Things that make clock gating hard

| Issue | Why it happens | What you do |
|---|---|---|
| **Clock-gating setup check** | The ICG latch must capture `en` before the **rising** edge. A late enable = a timing violation on the clock path. | Make enables come straight from flops; avoid deep logic on `en`. |
| **Skew** | The ICG adds delay on the clock path, so gated flops see their clock later. | CTS balances through ICGs. |
| **Enable made on the gated clock** | If the logic that decides "wake up" runs on the clock it is gating, it can never wake ([§12 CG7](#-cg7--auto-clock-gate-a-unit-after-n-idle-cycles-)). | Wake/enable logic always runs on the **free-running** clock. |
| **Scan test** | During scan shift, every flop must be clocked. | ICG has a **TE** (test enable) input ORed into the latch. |
| **Low gating efficiency** | Enable is almost always 1. | Measure "% cycles gated" ([§13 S4](#-s4--clock-gate-efficiency-and-glitch-monitor)); remove ICGs that don't pay. |

> 📊 **Lecture slides 14, 20**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 14: .. Scenarios](img/lp/s14.png)

![Slide 20: Typical Power Distribution](img/lp/s20.png)

---

### 9.3 Power gating: the complete picture

#### What problem does it solve?

Clock gating stops **switching**, but transistors still **leak** as long as they have power. Leakage is a big share of power in advanced nodes, especially in memories (slide 20). **Power gating** removes the supply from an idle block, so its leakage goes to ~0.

#### The sleep transistor (header / footer switch), slide 15

```
         VDD (always-on rail)
          │
      ┌───┴───┐
SLEEP─┤ HEADER│  big, HIGH-Vt PMOS: leaks very little when OFF
      └───┬───┘
          │  VVDD  ("virtual VDD": collapses to ~0 V when sleeping)
   ┌──────┴────────────┐
   │   Gated logic     │──► outputs ──► [ISOLATION cell] ──► always-on logic
   │   (low-Vt, fast)  │                 clamps to 0/1 when off
   └──────┬────────────┘
          │ (optional NMOS FOOTER to GND → "virtual ground")
         GND
```

| | Header (PMOS on VDD) | Footer (NMOS on GND) |
|---|---|---|
| Switch type | PMOS | NMOS |
| Size for same IR drop | Larger (PMOS is weaker) | Smaller |
| What collapses when off | VDD inside the block | GND inside the block rises |
| Used most in industry | ✅ Headers (simpler with multiple VDD rails) | Less common |

#### The special cells at a power-domain boundary

```
     ALWAYS-ON domain (PD_TOP)                     SWITCHABLE domain (PD_CPU)
  ┌──────────────────────────────┐   VDD   ┌──────────────────────────────────────┐
  │                              │────►[SW]─VVDD►                                  │
  │  power controller (PMU) ─────┼─ pwr_en ──┘ │   normal flops     (lose state)   │
  │        │  │  │  │            │             │   RETENTION flops  (keep state)◄──┼─ save/restore
  │        │  │  │  └─ save/restore ───────────┼──►                               │
  │        │  │  └──── iso_en ─────┐           │                                   │
  │        │  └──────── clk_en     │           │                                   │
  │  ◄── [ISO] ◄───────────────────┴───────────┼── cpu outputs                     │
  │  ──► [LS] ─────────────────────────────────┼─► cpu inputs (if voltages differ) │
  └──────────────────────────────┘             └──────────────────────────────────────┘
```

| Cell | What it does | Why it's needed | Where it lives |
|---|---|---|---|
| **Power switch** | Connects VDD → VVDD when on | It *is* the power gate | Spread across the gated domain |
| **Isolation (ISO)** | Forces a **known 0 or 1** on outputs of an OFF domain | An OFF output floats to an unknown voltage: the receiver may see garbage or draw crowbar current | Usually on the **always-on (receiving)** side, powered by the always-on supply |
| **Retention flop** | Normal flop + a small **shadow latch on the always-on supply** | Keep key state (PC, config, mode bits) without saving to memory | Inside the gated domain |
| **Level shifter (LS)** | Translates a signal between two **different voltages** | A 0.6 V "1" may not fully turn on a 0.9 V gate | At the boundary between voltage domains |
| **Always-on buffer** | Buffer powered by the always-on rail, placed inside the gated area | Control signals (iso_en, save) must pass *through* an OFF region | Inside the gated region |

#### Choosing the isolation clamp value

The clamp must be the value that means **"nothing is happening"** to the receiver:

| Output of the OFF domain | Clamp | Why |
|---|---|---|
| `req`, `valid`, `wr_en` (active-high) | **0** | "No request." A 1 would start a fake transaction. |
| `rst_n`, `ready_n` (active-low) | **1** | A 0 would reset or stall the receiver. |
| `irq` | **0** | No fake interrupts. |
| Data bus | 0 (or hold the last value) | Don't care: qualified by `valid`. 0 is simplest. |

#### Rush current and switch daisy-chains

Turning on **all** the power switches at once charges the whole block's capacitance instantly, producing a huge current spike (**rush / in-rush current**) that makes the shared VDD droop and can upset **neighboring** logic. So switches are turned on **one group after another** (a daisy chain), and the last one returns an **ack**:

```
 pwr_en ──►[SW grp 1]──►[SW grp 2]──►[SW grp 3]── ... ──►[SW grp N]──► pwr_ack
             weak/slow first (limit current)             strong last    "domain is up"
```
The controller waits for `pwr_ack` before restoring state. That is the `SWITCH_ON → RESTORE` wait in [§12 PG3](#-pg3--the-power-controller-sequence-fsm-).

> 📊 **Lecture slide 15**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 15: Sleep transistors](img/lp/s15.png)

---

### 9.4 Power-down and power-up sequence ⭐ (frequently asked)

```
  POWER DOWN                          POWER UP
  1. Drain pipeline / stop new work   1. Turn on switches (staggered), hold domain reset
  2. Gate the clock                   2. Wait for VVDD good (ack chain)
  3. Assert ISOLATION                 3. RESTORE retention state
  4. SAVE retention state             4. Release reset, de-assert ISOLATION
  5. Turn OFF sleep switches          5. Ungate the clock
```

**Timeline** (one column per controller state; this is exactly what the [§12 PG3](#-pg3--the-power-controller-sequence-fsm-) FSM produces in simulation):

| Signal | RUN | STOP_CLK | ISOLATE | SAVE | SWITCH_OFF | OFF | SWITCH_ON | RESTORE | RELEASE_ISO | RUN |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `clk_en` | **1** | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **1** |
| `iso_en` | 0 | 0 | **1** | **1** | **1** | **1** | **1** | **1** | 0 | 0 |
| `save` | 0 | 0 | 0 | **1** | 0 | 0 | 0 | 0 | 0 | 0 |
| `pwr_en` | 1 | 1 | 1 | 1 | **0** | **0** | 1 | 1 | 1 | 1 |
| `dom_rst_n` | 1 | 1 | 1 | 1 | 1 | 1 | **0** | **0** | 1 | 1 |
| `restore` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **1** | 0 | 0 |
| retained flop | ok | ok | ok | ok | ok | X | X | **ok** | ok | ok |
| normal flop | ok | ok | ok | ok | ok | X | **0** (reset) | 0 | 0 | ok |
| isolated output | live | live | **clamped** | clamped | clamped | clamped | clamped | clamped | live | live |

> 🎯 **Mnemonic:** **"C-I-S-O down, O-R-I-C up"**: Clock, Isolate, Save, Off… then On, Restore, de-Isolate, Clock. Restore happens *before* isolation is released, so garbage never escapes.
>
> ⚠️ **Lesson found in simulation:** without `dom_rst_n`, the **non-retained** flops wake up as **X**, and the X escapes the moment isolation is released. Every power-up must **reset (or restore) every flop** in the domain before de-isolating.

### 9.5 How the tools learn about all this → UPF

RTL has no idea which block is switchable or where isolation goes. That information lives in a separate **UPF** (IEEE 1801) file that simulation, synthesis, place-and-route and checkers all read:

| Idea in this section | UPF command | Explained in |
|---|---|---|
| A block that can be switched off | `create_power_domain` | [UPF §3](upf.md#3--power-domains) |
| VDD, VVDD, GND | `create_supply_port / create_supply_net / connect_supply_net` | [UPF §4](upf.md#4--supplies-ports-nets-and-supply-sets) |
| The header switch | `create_power_switch` | [UPF §5](upf.md#5--power-switches) |
| Isolation cells + clamp value | `set_isolation` | [UPF §6](upf.md#6--isolation) |
| Retention flops + save/restore | `set_retention` | [UPF §7](upf.md#7--retention) |
| Level shifters | `set_level_shifter` | [UPF §8](upf.md#8--level-shifters) |
| Legal on/off combinations | `add_power_state` / PST | [UPF §9](upf.md#9--power-states) |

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

## 10. ⭐ Slides 22–26: every topic and every question

> ⭐ **This section is the one place for slides 22–26.** Each slide has its own subsection, **every bullet of the slide is its own heading**, and **every question about that slide sits right under it**: concept questions, numericals and RTL coding questions (T1–T5 and S1 live here too).
>
> How each slide is laid out: 📊 the slide → 📌 one heading per slide bullet, in plain words → ❓ the questions for that slide (🏋️ = optional: skip it and you lose nothing essential).
>
> Every piece of RTL in this section was run in Icarus Verilog (`iverilog -g2012`), and every measured number comes from those runs.

### 🧭 Map of this section: every slide, every topic, every question

| Slide | Topics (one heading per slide bullet) | Questions |
|---|---|---|
| **[10.1 Slide 22 — Estimating Power Through CAD](#101-slide-22--estimating-power-through-cad)** | [10.1.1 What the CAD tool needs: C_node, V_DD, f and N_switch](#1011-what-the-cad-tool-needs-c_node-v_dd-f-and-n_switch)<br>[10.1.2 Method 1 — assume a fixed N_switch for each node](#1012-method-1--assume-a-fixed-n_switch-for-each-node)<br>[10.1.3 Method 2 — use logic simulation to calculate N_switch](#1013-method-2--use-logic-simulation-to-calculate-n_switch)<br>[10.1.4 Method 1 vs Method 2 side by side](#1014-method-1-vs-method-2-side-by-side)<br>[10.1.5 Method 2 in practice — the tool flow to find wasted power](#1015-method-2-in-practice--the-tool-flow-to-find-wasted-power) | [Q22.1 — Method 1 vs Method 2, in numbers](#-q221--method-1-vs-method-2-in-numbers)<br>[Q22.2 (optional) — How are "nodes not in RTL" interpolated?](#-q222-optional--how-are-nodes-not-in-rtl-interpolated)<br>[S1 — Wasted-toggle monitor](#-s1--wasted-toggle-monitor) |
| **[10.2 Slide 23 — Reducing Power through Smart Design](#102-slide-23--reducing-power-through-smart-design)** | [10.2.1 Point 1 — Use algorithms that require fewer high-energy micro-operations](#1021-point-1--use-algorithms-that-require-fewer-high-energy-micro-operations)<br>[10.2.2 Point 2 — Avoid high-energy micro-operations in detailed design](#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design)<br>[10.2.3 Point 3 — Avoid "wasted toggling"](#1023-point-3--avoid-wasted-toggling)<br>[10.2.4 Point 4 — Use synthesis tools that focus on minimizing power, not area](#1024-point-4--use-synthesis-tools-that-focus-on-minimizing-power-not-area) | [Q23.1 — A MAC and a DRAM read per loop: where does the energy go?](#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go)<br>[Q23.2 (optional coding) — Symmetric FIR filter with half the multipliers](#-q232-optional-coding--symmetric-fir-filter-with-half-the-multipliers)<br>[Q23.3 — Multiply by 1, 2, 4 or 8 without a multiplier](#-q233--multiply-by-1-2-4-or-8-without-a-multiplier)<br>[Q23.4 — Does an extra pipeline stage raise energy per operation?](#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation)<br>[T4 — Register-file read-port gating](#-t4--register-file-read-port-gating)<br>[Q23.5 (optional coding) — Reuse the last register-file read](#-q235-optional-coding--reuse-the-last-register-file-read)<br>[Q23.6 — The unit's flops are all clock-gated. Can it still waste power?](#-q236--the-units-flops-are-all-clock-gated-can-it-still-waste-power)<br>[Q23.7 — What do you give synthesis so it minimizes power?](#-q237--what-do-you-give-synthesis-so-it-minimizes-power)<br>[Q23.8 — Which point is it?](#-q238--which-point-is-it) |
| **[10.3 Slide 24 — Reducing "Useless" toggling at logic level](#103-slide-24--reducing-useless-toggling-at-logic-level)** | [10.3.1 The example: an adder whose result is used only when C = 1](#1031-the-example-an-adder-whose-result-is-used-only-when-c--1)<br>[10.3.2 Wasted power when C low](#1032-wasted-power-when-c-low)<br>[10.3.3 Possible ways to reduce power](#1033-possible-ways-to-reduce-power) | [Q24.1 — What toggles when C = 0, and which of it is wasted?](#-q241--what-toggles-when-c--0-and-which-of-it-is-wasted)<br>[Q24.2 (optional) — Spot the useless toggling](#-q242-optional--spot-the-useless-toggling)<br>[T2 — The flush that burns power](#-t2--the-flush-that-burns-power) |
| **[10.4 Slide 25 — Toggling Reduction](#104-slide-25--toggling-reduction)** | [10.4.1 If C is low a lot — force the adder inputs to 0](#1041-if-c-is-low-a-lot--force-the-adder-inputs-to-0)<br>[10.4.2 Only useful if C is low more than 50 % of the time](#1042-only-useful-if-c-is-low-more-than-50--of-the-time) | [Q25.1 — Why "only useful if C is low more than 50 % of the time"?](#-q251--why-only-useful-if-c-is-low-more-than-50--of-the-time)<br>[Q25.2 (optional) — When isolation makes it worse](#-q252-optional--when-isolation-makes-it-worse) |
| **[10.5 Slide 26 — Other Alternatives](#105-slide-26--other-alternatives)** | [10.5.1 Store previous value of A and B in a register, used instead of 0 input to mux](#1051-store-previous-value-of-a-and-b-in-a-register-used-instead-of-0-input-to-mux)<br>[10.5.2 Must consider power overhead of register (including extra C_load on clock)](#1052-must-consider-power-overhead-of-register-including-extra-c_load-on-clock)<br>[10.5.3 Not likely to be beneficial here, might be beneficial for a larger design (e.g. multiplier)](#1053-not-likely-to-be-beneficial-here-might-be-beneficial-for-a-larger-design-eg-multiplier)<br>[10.5.4 The two pictures — energy wasted in MULT, and FFs that freeze its inputs](#1054-the-two-pictures--energy-wasted-in-mult-and-ffs-that-freeze-its-inputs) | [Q26.1 — Why not for the adder, but yes for the multiplier?](#-q261--why-not-for-the-adder-but-yes-for-the-multiplier)<br>[Q26.2 — Build slide 26 on the slide-25 adder, and measure it](#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it)<br>[T1 — A multiplier that works for nothing ⭐](#-t1--a-multiplier-that-works-for-nothing-)<br>[Q26.3 (optional coding) — Same freeze with one latch per bit](#-q263-optional-coding--same-freeze-with-one-latch-per-bit) |
| **[10.6 Slide 27 — Summary](#106-slide-27--summary)** | — | — |
| **[10.7 Beyond the slides — how a real CPU reduces toggling](#107-beyond-the-slides--how-a-real-cpu-reduces-toggling)** | — | [T3 — 8-bit address counter on a long bus ⭐](#-t3--8-bit-address-counter-on-a-long-bus-)<br>[T5 (optional) — Bus-invert encoding](#-t5-optional--bus-invert-encoding) |
| **[10.8 How to decide — the engineer's checklist](#108-how-to-decide--the-engineers-checklist)** | — | — |
| **[10.9 ⚡ Rapid-fire on slides 22–26](#109--rapid-fire-on-slides-2226)** | — | — |

---

### 10.1 Slide 22 — Estimating Power Through CAD

> 📊 **Lecture slide 22**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 22: Estimating Power Through CAD](img/lp/s22.png)

#### 10.1.1 What the CAD tool needs: C_node, V_DD, f and N_switch

The tool computes the slide-10 equation for **every node** of the design:

$$ P = \sum_{\text{nodes}} N_{switch} \cdot f \cdot V_{DD}^2 \cdot C_{node} \;+\; P_{leak} $$

| Slide bullet | Where the tool gets it |
|---|---|
| "After place and route, know C<sub>node</sub> for each node" | Extracted parasitics: wire + pin capacitance of every net |
| "Know V<sub>dd</sub>, f" | You set them (operating point) |
| "**What is N<sub>switch</sub> for each node?**" | **The hard part.** The two methods below are two answers to this question. |

#### 10.1.2 Method 1 — assume a fixed N_switch for each node

- One activity number for every node, e.g. α = 0.1 for logic and α = 1 for the clock. The tool may also propagate it through the gates statistically.
- **Good for:** a **rough** estimate early in the project (architecture, floorplan, power-grid sizing). No testbench needed, fast.
- **Weakness:** every node looks equally busy. An idle multiplier and a busy pipeline get the same α, so it **can't show where power is wasted**.

#### 10.1.3 Method 2 — use logic simulation to calculate N_switch

- Simulate **real workloads**, record how often each node toggles (VCD / FSDB / SAIF file), and give that to the power tool.
- **Good for:** an **accurate** number for that workload, and it shows **exactly which nodes toggle for nothing**. Used for sign-off and optimization.
- **"Interpolate for nodes not in RTL if using RTL simulation":** RTL simulation only knows registers and ports. Gates created by synthesis aren't in the RTL, so the tool **propagates** activity from the known nodes through the logic to estimate them (details in Q22.2).

#### 10.1.4 Method 1 vs Method 2 side by side

| | **Method 1: fixed N<sub>switch</sub>** | **Method 2: N<sub>switch</sub> from logic simulation** |
|---|---|---|
| Also called | Vectorless / statistical estimate | Vector-based / activity-annotated estimate |
| Input | One α for all nodes | VCD / FSDB / SAIF from simulation |
| Speed | Fast | Slow: needs good tests and long simulations |
| Accuracy | **Rough**: idle units over-estimated, busy ones under-estimated | **Accurate for that workload** |
| Sees wasted toggling? | ❌ | ✅ |
| When | Early in the project | Sign-off and optimization |

#### 10.1.5 Method 2 in practice — the tool flow to find wasted power

| Step | Tool / artifact | What you look for |
|---|---|---|
| 1. Simulate realistic workloads | VCS/Xcelium → **SAIF / FSDB / VCD** | Real α per net (Method 2) |
| 2. Power analysis | **PrimeTime PX/PTPX**, Joules, PowerArtist, Spyglass Power | Power by hierarchy and by group (clock / register / combinational / memory / leakage) |
| 3. Clock-gating efficiency report | Synthesis / power tool | % of flops gated, **% of cycles the gate is actually off** |
| 4. "Wasted toggle" query | A monitor: toggles on a unit's inputs while its `valid`/`sel` = 0 ([S1](#-s1--wasted-toggle-monitor)) | ⭐ This finds candidates for slides 24–26 |
| 5. Glitch analysis | Timing-aware (delay-annotated) simulation | Nets with toggles ≫ 2 × functional toggles |
| 6. Idle-state residency | Performance counters, emulation (Palladium/Zebu) | Is the unit sitting in a shallow state when it could be deeper? |
| 7. Peak power / di/dt | Vector-based IR-drop analysis (RedHawk/Voltus) | Worst windows (power viruses) |

> 💡 The key metric: **"redundant toggle ratio"** = toggles while the output is unused ÷ total toggles. High ratio + large capacitance = your best target.

#### 10.1.6 ❓ Questions on slide 22

##### ❓ Q22.1 — Method 1 vs Method 2, in numbers

<details>
<summary>A block has 50 000 nodes, average C<sub>node</sub> = 2 fF, V<sub>DD</sub> = 0.8 V, f = 1 GHz. (a) Method 1 with α = 0.1? (b) Simulation shows 10 000 nodes toggle with α = 0.3 and the other 40 000 with α = 0.02. Method 2 power? (c) What does Method 2 tell you that Method 1 can't?</summary>

Power if every node toggled every cycle: 50 000 × 2 fF × 0.8² × 1 GHz = **64 mW**. Multiply by the activity.

**(a) Method 1:** 64 mW × 0.1 = **6.4 mW**.

**(b) Method 2:** average α = (10 000 × 0.3 + 40 000 × 0.02) / 50 000 = 0.06 + 0.016 = 0.076, so 64 mW × 0.076 = **4.9 mW**. Method 1 was 31 % too high.

**(c)** Where the power is: the busy 20 % of nodes burn 0.06 / 0.076 = **79 %** of the power. That's where to optimize. Method 1 gives every node the same α, so it can't point at anything.

</details>

##### ❓ Q22.2 (optional) — How are "nodes not in RTL" interpolated?

<details>
<summary>You run Method 2 using <b>RTL</b> simulation. The slide says to "interpolate for nodes not in RTL". How does the tool do that, why can it be wrong, and how do you get a more accurate number?</summary>

**How:** the RTL simulation gives the activity of every **register output and port** (the SAIF file). The power tool maps those names onto the netlist, then **propagates** activity through each gate using its logic function. For example, for an AND gate, P(out = 1) = P(a = 1) · P(b = 1). Nodes it can't map get a **default** activity, which is Method 1 again.

**Why it can be wrong:**
- The propagation assumes the inputs are **independent**, which is often false (e.g. the same signal reaching a gate on two paths).
- RTL simulation has **zero delay**, so there are **no glitches**. In multipliers and adders, glitches can be 20–60 % of the power.
- Registers renamed by synthesis may not map, and silently get the default activity.

**More accurate:** gate-level simulation with timing (SDF), which includes glitches, on the important blocks. Also check the **annotation coverage** report: what % of nodes got real activity versus a default.

</details>

##### 🧪 S1 — Wasted-toggle monitor

> Method 2 in miniature: measure, in simulation, how much of a unit's input activity is wasted.

🎯 **The question:** *"Write something that tells me how much of a unit's input activity is wasted, i.e. happens while `vld = 0`."*

```text
   cycle         1    2    3    4    5    6
   vld           0    0    1    0    0    0
   input flips  12    9   14   11   10   13      useful = 14
                ──wasted──     ──── wasted ────   wasted = 55   → redundant toggle ratio = 55 / 69 = 80 %
```

<details>
<summary>✅ Code and explanation</summary>

```systemverilog
module wasted_toggle_mon #(parameter int W = 32, parameter string NAME = "unit") (
  input logic         clk,
  input logic         vld,          // 1 = the unit's result is used this cycle
  input logic [W-1:0] bus           // the unit's inputs
);
  logic [W-1:0] prev;
  longint useful = 0, wasted = 0;

  function automatic int flips(input logic [W-1:0] a, b);   // how many bits differ
    flips = 0;
    for (int i = 0; i < W; i++) flips += (a[i] !== b[i]);
  endfunction

  always @(posedge clk) begin
    if (vld) useful += flips(bus, prev);
    else     wasted += flips(bus, prev);
    prev <= bus;
  end

  final $display("[%s] useful=%0d wasted=%0d  redundant toggle ratio=%0.1f%%",
                 NAME, useful, wasted, 100.0 * wasted / (useful + wasted));
endmodule
```

**Use it** by instantiating one per unit in the testbench (in commercial simulators you can `bind` it into the design without touching the RTL):

```systemverilog
wasted_toggle_mon #(.W(64), .NAME("multiplier")) u_mon (.clk(clk), .vld(mul_vld), .bus({a, b}));
```

**Output** (operands random, `vld` = 1 in 10 % of cycles):

```text
[multiplier] useful=632 wasted=5774  redundant toggle ratio=90.1%
```

**Why it's written this way**

| Choice | Why |
|---|---|
| `!==` in `flips` | Counts X/Z changes too, and avoids `X` results from `^` on unknown bits. |
| Loop instead of `$countones(a ^ b)` | Works in every simulator, including older or free ones. |
| `final` block | Prints once at the end of the simulation, like a report. |
| `longint` counters | Long workloads overflow 32-bit counters. |

**How to read the number:** a high ratio **plus** a big unit (multiplier, divider, FPU) = your best operand-isolation candidate ([T1](#-t1--a-multiplier-that-works-for-nothing-)).

</details>

---

### 10.2 Slide 23 — Reducing Power through Smart Design

> 📊 **Lecture slide 23**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 23: Reducing Power through Smart Design](img/lp/s23.png)

**Why these four points:** the slide 19 table says **DRAM access ≫ SRAM access ≫ arithmetic > register**. So *which* operations you do, and how many, matters far more than small logic tweaks. **Order of impact:** point 1 (algorithm) usually saves the most, then 2, then 3, then 4. A better algorithm can save 10× by avoiding DRAM; a synthesis switch saves a few %.

#### 10.2.1 Point 1 — Use algorithms that require fewer high-energy micro-operations

| Slide example | What it means | CPU / SoC example |
|---|---|---|
| "Signal processing algorithms that require fewer multiplications" | Same result, fewer multiplies | Symmetric FIR filters (Q23.2), FFT instead of a direct DFT |
| "Integer multiply instead of floating point if appropriate" | An integer multiplier is much smaller than an FP one (no alignment, normalization, rounding) | int8 instead of fp32 for neural-network inference |
| "Algorithms that compress data into SRAMs to reduce number of off-chip DRAM operations" | Keep data on chip: a DRAM access costs far more than an SRAM access | Loop tiling so data stays in cache; compressed weights in an NPU |

##### ❓ Q23.1 — A MAC and a DRAM read per loop: where does the energy go?

<details>
<summary>From the slide 19 table: a loop does one 32-bit MAC and one DRAM read per iteration. Where does the energy go, and what's your fix?</summary>

MAC ≈ 19 pJ, DRAM ≈ 4.8 nJ, so **DRAM is ~250× the compute**. Optimizing the MAC is pointless. Fix the **data movement** (point 1): tiling/blocking so data stays in SRAM (~100 pJ) or registers (~12 pJ), compression, and data reuse. This is the core argument behind every NPU design.

</details>

##### ❓ Q23.2 (optional coding) — Symmetric FIR filter with half the multipliers

<details>
<summary>A 4-tap FIR filter computes y = h0·x[n] + h1·x[n−1] + h1·x[n−2] + h0·x[n−3] (the coefficients are symmetric, as in every linear-phase filter). It uses 4 multipliers. Rewrite it with fewer.</summary>

**Step 1: spot the repeated coefficients.** h0 multiplies x[n] and x[n−3]; h1 multiplies x[n−1] and x[n−2]. So **add first, then multiply**:

y = h0 · (x[n] + x[n−3]) + h1 · (x[n−1] + x[n−2])

```systemverilog
module fir4_sym (
  input  logic               clk,
  input  logic signed [15:0] x, h0, h1,
  output logic signed [33:0] y
);
  logic signed [15:0] x1, x2, x3;                      // x[n-1], x[n-2], x[n-3]
  always_ff @(posedge clk) begin x1 <= x; x2 <= x1; x3 <= x2; end

  assign y = h0*(x + x3) + h1*(x1 + x2);               // 2 multiplications instead of 4
endmodule
```

**Checked:** 5 000 random inputs and coefficients, output identical to the 4-multiplier version.

| | Direct | Symmetric |
|---|:-:|:-:|
| Multipliers | 4 | **2** |
| Adders | 3 | 3 (2 pre-adders + 1) |

**Why it saves energy:** a 16×16 multiplier costs far more energy than a 17-bit adder, so the arithmetic energy roughly halves. The math is the same; only the **algorithm** changed. That is exactly point 1.

**Detail to mention:** the pre-adder result needs **one extra bit** (17 bits), or the sum can overflow. Here the whole expression is sized to `y`, so the sum is computed wide enough.

</details>

#### 10.2.2 Point 2 — Avoid high-energy micro-operations in detailed design

| Slide example | What it means | Question |
|---|---|---|
| "Uses muxes instead of arithmetic units, shift units etc." | If the possible results are few and known, compute them with wires and **select** with a mux | Q23.3 |
| "Reduce number of registers" | Every flop costs clock power **every cycle**, plus its own internal power | Q23.4 |
| "Reduce number of memory accesses" | An SRAM/RF read (decoder, wordline, bitlines, sense amps) costs much more than logic | T4, Q23.5 |

##### ❓ Q23.3 — Multiply by 1, 2, 4 or 8 without a multiplier

<details>
<summary>A unit computes <code>y = x * (1 &lt;&lt; sel)</code>, with sel = 0…3 (×1, ×2, ×4, ×8). Synthesis builds a multiplier or a barrel shifter. Write a lower-power version.</summary>

Shifting by a **constant** is just wiring. There are only 4 possible results, so build all 4 for free and **pick one with a mux**:

```systemverilog
module scale_mux (input logic [1:0] sel, input logic [31:0] x, output logic [34:0] y);
  always_comb
    case (sel)                                  // the four results are just wires
      2'd0:    y = {3'b000, x};                 // x * 1
      2'd1:    y = {2'b00,  x, 1'b0};           // x * 2
      2'd2:    y = {1'b0,   x, 2'b00};          // x * 4
      default: y = {        x, 3'b000};         // x * 8
    endcase
endmodule
```

**Checked:** 5 000 random values, identical to `x * (1 << sel)`.

**What `x` is, and why the "shift" is free (step by step)**

`x` is just the **input number** (32 bits). We are not computing `x` anything: each `case` line only **re-wires** the bits of `x` to different output positions.

Example with a small 4-bit `x = 0101` (= 5):

| sel | Multiply by | `y` built as | Bits of `y` | Value |
|:-:|:-:|---|---|:-:|
| 0 | ×1 | `{000, x}` | `000 0101` | 5 |
| 1 | ×2 | `{00, x, 0}` | `00 0101 0` | 10 |
| 2 | ×4 | `{0, x, 00}` | `0 0101 00` | 20 |
| 3 | ×8 | `{x, 000}` | `0101 000` | 40 |

Appending one 0 on the right moves every bit one place to the left, which doubles the value (same as adding a 0 in decimal multiplies by 10).

```text
   x[3] x[2] x[1] x[0]                          (the input wires)
     │    │    │    │
     │    │    │    └──────► y[1]   for ×2:  y[1]=x[0], y[2]=x[1], ...   y[0] = 0 (tied low)
     │    │    └───────────► y[2]
     │    └────────────────► y[3]               no gates at all: just WIRES connected one place over
     └─────────────────────► y[4]
```

So the four results (`x`, `x·2`, `x·4`, `x·8`) **already exist as wires**, for free. The only real logic is the **4:1 mux** that picks one of them with `sel`. That is why it is low power:

| | What switches when `x` changes |
|---|---|
| `x * (1 << sel)` (multiplier) | Thousands of partial-product and adder gates, plus glitches |
| Barrel shifter | log₂(32) = 5 layers of muxes |
| **`scale_mux`** | **One layer of 4:1 muxes** (the shifts are wires) |

**Only works because the multiplier is a power of 2.** To multiply by a general number, e.g. ×10 = ×8 + ×2, you add two wired shifts: `y = {x,3'b0} + {x,1'b0}` (one adder, still much cheaper than a multiplier).

| Version | Hardware | Energy per operation |
|---|---|---|
| `x * (1 << sel)` | A multiplier (thousands of gates), or a general barrel shifter (log₂ stages of muxes) | High |
| `scale_mux` | **One 4:1 mux per output bit** | Low |

This is slide 23's "uses muxes instead of arithmetic units, shift units".

</details>

##### ❓ Q23.4 — Does an extra pipeline stage raise energy per operation?

<details>
<summary>You add a pipeline stage to a 1-stage MAC to reach a higher frequency. Does energy per MAC go up or down? (slide 27)</summary>

At the **same voltage**, energy per op goes **up**: more flops and more clock load per op ("adding pipeline registers increases energy/op", slide 27). That is why point 2 says "reduce number of registers". **But** if the shorter critical path lets you run the original throughput at a **lower V<sub>DD</sub>**, the V² saving can outweigh the register overhead. This is the classic **pipelining for low power** argument (Chandrakasan). An extra benefit is that the register also **stops glitch propagation**.

</details>

##### 🧩 T4 — Register-file read-port gating

🎯 **The question:** *"The register file is read every cycle for rs1. Often the value isn't needed. Add gating."*

```text
     DECODE stage                          │   REGISTER-READ stage
     rs1_addr ──────────►[ pipeline reg ]──┼──► RF read decoder ──► 32 × 64 array ──► rs1_data
                          loads EVERY cycle│     ▲ decoder, wordlines and bitlines switch
                                           │       even when nobody uses rs1_data
```

When is the read wasted?

| Case | Example | Read needed? |
|---|---|:-:|
| No valid µ-op (bubble or stall) | pipeline bubble | ✘ |
| The op doesn't use rs1 | `lui`, `jal` | ✘ |
| The value comes from the bypass network | result of the previous instruction | ✘ |
| Otherwise | `add x3, x1, x2` | ✔ |

🧠 **Think first:** build one `rd_en` from the three "not needed" cases, then use it to stop the read address from moving.

<details>
<summary>✅ Answer, step by step</summary>

```systemverilog
module rf_read (
  input  logic        clk,
  input  logic        uop_vld,       // a real micro-op is in decode
  input  logic        uses_rs1,      // this op reads rs1
  input  logic        bypass_rs1,    // rs1 will come from the bypass network
  input  logic [4:0]  rs1_addr,
  output logic [63:0] rs1_data
);
  logic [63:0] rf [32];
  logic [4:0]  rs1_addr_q;
  logic        rd_en;

  assign rd_en = uop_vld & uses_rs1 & ~bypass_rs1;   // do we really need the array?

  always_ff @(posedge clk)
    if (rd_en) rs1_addr_q <= rs1_addr;               // otherwise the address stays put

  assign rs1_data = rf[rs1_addr_q];
endmodule
```

**Why it works:** if the address doesn't change, the read decoder doesn't switch. With an SRAM or latch-array register file, `rd_en` also goes to the **read port enable**, which stops the wordline and bitline precharge, and that is where most of the read energy is.

**Measured** (2000 random µ-ops; the data was correct every time it was needed): read-address bit flips went from **5 056 → 1 629 (−68 %)**.

**⚠️ Timing caution (good to say in the interview):** `bypass_rs1` comes from a tag compare that may arrive late. If it doesn't fit in time, gate only on `uop_vld & uses_rs1`, which are known early from decode. You lose a bit of saving but keep the timing.

</details>

##### ❓ Q23.5 (optional coding) — Reuse the last register-file read

<details>
<summary>A register file is often read at the same address several cycles in a row (e.g. a loop counter). Add a one-entry "last read" copy so that a repeated read of the same address does <b>not</b> access the array. Data must always be correct, also when that address is written.</summary>

```systemverilog
module rf_read_reuse (
  input  logic        clk, rst_n,
  input  logic        rd_req,          // read request (data returned next cycle)
  input  logic [4:0]  rd_addr,
  input  logic        wr_en,
  input  logic [4:0]  wr_addr,
  input  logic [31:0] wr_data,
  output logic [31:0] rd_data,
  output logic        array_rd         // 1 = the big array is really read this cycle
);
  logic [31:0] rf [32];
  logic [4:0]  last_addr;
  logic [31:0] last_data;
  logic        last_vld;
  logic        hit;
  logic [4:0]  kept_addr;

  assign hit       = last_vld && (rd_addr == last_addr);  // same word as last time?
  assign array_rd  = rd_req && !hit;                      // only touch the array on a miss
  assign kept_addr = array_rd ? rd_addr : last_addr;      // address the copy holds after this cycle

  always_ff @(posedge clk)
    if (wr_en) rf[wr_addr] <= wr_data;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) last_vld <= 1'b0;
    else begin
      if (array_rd) begin
        last_addr <= rd_addr;
        last_data <= rf[rd_addr];
      end
      // a write to the kept address makes the copy stale
      last_vld <= (last_vld | array_rd) & ~(wr_en && wr_addr == kept_addr);
    end

  assign rd_data = last_data;
endmodule
```

**Measured** (5 000 random cycles, reads often repeating an address, writes often hitting it; checked against a reference model): **55 % of array reads skipped, 0 data errors**.

**Why each piece**

| Piece | Why |
|---|---|
| `hit = last_vld && rd_addr == last_addr` | One 5-bit compare is far cheaper than an array read (decoder, wordline, 32 bitlines). |
| `array_rd = rd_req && !hit` | This is the enable that would go to the SRAM/latch-array read port. |
| Invalidate on a write to `kept_addr` | Without it, the copy would return **stale** data after a write. This is the classic bug in any cache-like structure. |
| `kept_addr` instead of `last_addr` | Covers a miss and a write to the same address in the **same** cycle (the new copy would already be stale). |

**Trade-off to mention:** 38 extra flops and a comparator. Worth it only if repeats are common and the array is big. This is the same idea as **way memoization** and **loop buffers** in CPU front ends.

</details>

#### 10.2.3 Point 3 — Avoid "wasted toggling"

| Slide bullet | What it means |
|---|---|
| "Designs where high energy units operate with data changes that are not needed" | A big unit (adder, multiplier, comparator) keeps switching on new inputs while **nobody uses its result** |
| "Remember: Combinational Logic Evaluates whenever inputs change" | There is no "off" for combinational logic: **any** input change ripples through it, used or not |

Slides 24–26 are the detailed version of this point: [10.3](#103-slide-24--reducing-useless-toggling-at-logic-level) (the problem), [10.4](#104-slide-25--toggling-reduction) (force inputs to 0), [10.5](#105-slide-26--other-alternatives) (hold the previous value).

##### ❓ Q23.6 — The unit's flops are all clock-gated. Can it still waste power?

<details>
<summary>All flops inside a multiply unit are clock-gated whenever it has no valid work. A colleague says: "so the unit burns no dynamic power when idle". Is that right?</summary>

**No.** Clock gating stops the **flops** from changing, so logic fed **only** by those flops goes quiet. But:

| Still toggling | Why |
|---|---|
| Logic fed from **outside** the gated flops | E.g. the multiplier reads its operands straight from a shared operand/bypass bus that changes every cycle for other units. "Combinational logic evaluates whenever inputs change" (point 3). |
| The clock tree **above** the clock gate | Clock gating only saves the part of the tree below the gate. |
| Glitches | Any input change can cause several transitions inside the logic. |

**Fix:** freeze the unit's inputs at its boundary when its result won't be used (slides 25–26). And leakage is still there; only power gating removes it.

</details>

#### 10.2.4 Point 4 — Use synthesis tools that focus on minimizing power, not area

By default, synthesis meets timing with the **smallest area**. Small area is not the same as low power: the tool doesn't know which nets toggle a lot unless you tell it.

##### ❓ Q23.7 — What do you give synthesis so it minimizes power?

<details>
<summary>What inputs and options make a synthesis run minimize power instead of area?</summary>

| What you give / turn on | What the tool does with it |
|---|---|
| **Switching activity** (SAIF from real workloads, Method 2 of slide 22) | Optimizes where nets actually toggle: puts high-activity nets on low-capacitance pins, sizes and restructures by power |
| **Power as an optimization goal** (dynamic and leakage), not just area | Trades a little area for less power |
| **Automatic clock-gating insertion** | Turns `if (en) q <= d;` into an ICG for a whole bank of flops |
| **Automatic operand isolation** (where the tool supports it) | Adds slide-25 style input gating in front of big units |
| **Multi-V<sub>t</sub> libraries** | High-V<sub>t</sub> (low-leakage) cells on paths with slack, low-V<sub>t</sub> only on critical paths |
| **Multi-bit flops** | Several flops share one clock pin and clock buffer: less clock capacitance |
| **Realistic timing constraints** | An over-tight clock makes the tool upsize and duplicate cells, which costs power |

</details>

#### 10.2.5 ❓ Review question on points 1–4

##### ❓ Q23.8 — Which point is it?

<details>
<summary>Classify each change as slide-23 point 1, 2, 3 or 4: (a) a 32-bit barrel shifter that is only ever used for ×2, ×4 or ×8 is replaced by a 4:1 mux of pre-wired shifts; (b) a 4 KB lookup table is kept in on-chip SRAM instead of re-reading it from DRAM; (c) the multiplier's inputs are frozen when its result is not used; (d) synthesis is run with a workload SAIF file and clock gating enabled; (e) a pipeline register stage that isn't needed for timing is removed; (f) a neural network runs with int8 MACs instead of fp32.</summary>

| Change | Point | Why |
|---|:-:|---|
| (a) Shifter → mux of fixed shifts | **2** | "Muxes instead of arithmetic units, shift units". Wires + a small mux replace a log-depth shifter. |
| (b) Table in SRAM, not DRAM | **1** | Fewer DRAM operations (≈ 100× more energy each than SRAM). |
| (c) Freeze multiplier inputs | **3** | Wasted toggling: the multiplier would switch for results nobody uses. |
| (d) SAIF + clock gating in synthesis | **4** | A power-driven tool flow. |
| (e) Remove an unneeded pipeline stage | **2** | "Reduce number of registers": every flop costs clock power, every cycle (slide 27 says it too). |
| (f) int8 instead of fp32 | **1** | "Integer multiply instead of floating point if appropriate": a much cheaper micro-op. |

</details>

---

### 10.3 Slide 24 — Reducing "Useless" toggling at logic level

> 📊 **Lecture slide 24**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 24: Reducing “Useless” toggling at logic level](img/lp/s24.png)

#### 10.3.1 The example: an adder whose result is used only when C = 1

```verilog
reg [31:0] A, B, D;
always @(posedge clock)
  begin
    if (C) D <= A + B;   // C = 1: use the sum
    else   D <= A;       // C = 0: ignore the sum
  end
```

```text
   A ──┬────────────────────►│0
       │   ┌─────┐           │   MUX ──► D (flop)
       └──►│     │           │
   B ─────►│  +  ├──────────►│1
           └─────┘            ▲ sel = C
```

#### 10.3.2 Wasted power when C low

The adder is **combinational**: it recomputes every time A or B changes. When C = 0 its result goes into the mux input that is **not selected**, so all of its switching (32 sum bits, the carry chain, and their glitches) is **wasted**.

```text
   cycle        1     2     3     4     5
   C            0     0     1     0     0
   A, B change  yes   yes   yes   yes   yes
   sum used?    no    no    YES   no    no     → 4 of 5 adder evaluations are wasted
```

#### 10.3.3 Possible ways to reduce power

The bottom picture on the slide: put a **2:1 mux with a constant 0** in front of **each** adder input, selected by C.

```text
   A ──┬─────────────────────────────────────────►│0
       │                                          │  MUX ──► D (flop)
       │      ┌───────┐                           │
       └─────►│1      │                           │
              │  MUX  ├── E ──►┌─────┐            │
        0 ───►│0      │        │     │            │
              └───▲───┘        │  +  ├───────────►│1
                  C            │     │            ▲ C
              ┌───────┐        │     │
   B ────────►│1      │        │     │
              │  MUX  ├── F ──►└─────┘
        0 ───►│0      │
              └───▲───┘
                  C
```

When C = 0, both adder inputs are 0 and stay 0, so the adder **stops switching** however much A and B change. Slide 25 writes this in Verilog, and slide 26 gives a better alternative.

#### 10.3.4 ❓ Questions on slide 24

##### ❓ Q24.1 — What toggles when C = 0, and which of it is wasted?

<details>
<summary>In a cycle where C = 0 and both A and B change, list everything that toggles in the slide's circuit, and say which of it is wasted.</summary>

| What toggles | Needed? | Why |
|---|:-:|---|
| A input wires | ✅ | A is stored into D |
| B input wires | ❌ | B is not used when C = 0 (but it comes from elsewhere, so you can't stop it here) |
| **Adder: all sum bits, carry chain, glitches** | ❌ | **This is the waste the slide is about.** The result goes into the mux's unused input. |
| Mux input from the adder | ❌ | Follows the adder |
| D flop and its clock | ✅ | D gets the new A |

**Key point:** the waste is not "the adder exists". It is that **its inputs change while its output is unused**. If A and B didn't change, the adder wouldn't toggle at all, even with C = 0.

</details>

##### ❓ Q24.2 (optional) — Spot the useless toggling

<details>
<summary>For each snippet, is there useless toggling? If yes, is it worth fixing, and how? (a) <code>assign prod = a * b; always_ff @(posedge clk) if (vld) p &lt;= prod;</code> (b) <code>assign hit = (tag_q == lookup_tag);</code>, used only when <code>lookup = 1</code>, while <code>lookup_tag</code> comes from an address bus that changes every cycle (c) <code>always_ff @(posedge clk) sh_q &lt;= data &gt;&gt; amt;</code>, but <code>sh_q</code> is only read when <code>use_sh = 1</code> (d) <code>always_ff @(posedge clk) q &lt;= en ? d : q;</code></summary>

| | Useless toggling? | Worth fixing? | Fix |
|---|---|---|---|
| (a) | ✅ The 32×32 multiplier switches on every change of `a`/`b` | ✅ **Yes**: huge and glitchy | Freeze the operands ([T1](#-t1--a-multiplier-that-works-for-nothing-), [Q26.2](#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it)) |
| (b) | ✅ A 20-bit comparator evaluates every cycle | Maybe: medium-sized | Load `lookup_tag` into its pipeline register only when `lookup = 1` (`if (lookup) tag_in_q <= lookup_tag;`). Often the register already exists, so only an enable is added. |
| (c) | ✅ Twice: the barrel shifter **and** the 32 flops of `sh_q` toggle every cycle | ✅ Yes | `if (use_sh) sh_q <= data >> amt;` stops the flops (and lets synthesis clock-gate them). To also stop the shifter, freeze `data`/`amt` the same way. |
| (d) | ❌ No: the flop only **holds** when `en = 0` | — | Nothing wasted. Synthesis turns it into a clock-gated register ([CG8](#-cg8--from-an-rtl-enable-to-an-icg)). |

**Lesson:** every piece of logic toggles when its inputs change. Fix it only where the unit is **big** and **often unused**; small logic costs more to gate than it wastes.

</details>

##### 🧩 T2 — The flush that burns power

🎯 **The question:** *"This pipeline register clears its payload on a flush. What's wrong with that?"*

```systemverilog
always_ff @(posedge clk or negedge rst_n)
  if (!rst_n)      begin valid <= 1'b0; data <= '0;       end
  else if (flush)  begin valid <= 1'b0; data <= '0;       end   // clear everything
  else if (in_vld) begin valid <= 1'b1; data <= in_data;  end
```

What a flush does to the 64 data flops:

| Cycle | Event | `valid` | `data` | Data bits that flip |
|---|---|:-:|---|:-:|
| 1 | write | 1 | `0xA5A5_...` | ~32 |
| 2 | **flush** | 0 | `0x0000_...` | **~32 (for nothing)** |
| 3 | write | 1 | `0x5A5A_...` | ~32 (from 0 again) |

🧠 **Think first:** does anyone read `data` when `valid = 0`?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1:** downstream logic must already ignore `data` when `valid = 0` (that's what `valid` is for). So clearing `data` changes nothing functionally, but it flips up to 64 flops **plus everything they fan out to**, and puts a clear-mux in front of 64 flops.

**Step 2: clear only the valid bit**

```systemverilog
always_ff @(posedge clk or negedge rst_n)        // control: needs reset and flush
  if (!rst_n)      valid <= 1'b0;
  else if (flush)  valid <= 1'b0;
  else if (in_vld) valid <= 1'b1;

always_ff @(posedge clk)                         // payload: no reset, no clear
  if (in_vld && !flush) data <= in_data;         // moves only on real writes → clock-gated
```

**Why split into two blocks:** the control bit needs reset and flush. The payload needs neither, so it becomes a plain enabled register, which synthesis clock-gates ([CG8](#-cg8--from-an-rtl-enable-to-an-icg)). No-reset flops are also smaller.

**Step 3: measured** (1000 cycles, 50 % writes, 20 % flushes; `valid` and valid `data` identical): data-flop flips went from **16 528 → 12 682 (−23 %)**.

**🔁 Follow-up / caveat:** sometimes clearing is **intentional**, for security (stale secrets visible to speculative execution) or to make debugging easier. Ask before removing it.

</details>

---

### 10.4 Slide 25 — Toggling Reduction

> 📊 **Lecture slide 25**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 25: Toggling Reduction](img/lp/s25.png)

#### 10.4.1 If C is low a lot — force the adder inputs to 0

This is slide 24's bottom picture, written in Verilog (**operand isolation**):

```verilog
assign E = C ? A : 0;        // the mux with 0 in front of the adder's A input
assign F = C ? B : 0;        // the mux with 0 in front of the adder's B input
always @(posedge clock)
  if (C) D <= E + F;         // C = 0: the adder sees 0 + 0 and stops switching
  else   D <= A;
```

| Line | Why |
|---|---|
| `E = C ? A : 0` | When the sum won't be used (C = 0), the adder input is held at a constant 0. Synthesis builds it as 32 AND gates (`A & {32{C}}`). |
| `if (C) D <= E + F` | When C = 1, E = A and F = B, so D gets A + B exactly as before. **Function unchanged.** |
| `else D <= A` | Uses the original A, not E, so this path is not affected. |

#### 10.4.2 Only useful if C is low more than 50 % of the time

The isolation has **costs that are paid all the time**, and it only saves power in cycles where C **stays** 0:

| Cost | Why |
|---|---|
| 64 AND gates switch | A and B still change every cycle and now also drive the AND gates |
| **Jumps to and from 0** | Each time C changes, the adder inputs jump between real data and 0. Those are **extra** toggles the original circuit never had. |
| Timing | The AND gate sits in front of the adder: the critical path gets longer |
| Area | 64 gates plus the routing of C to all of them |

If C is mostly 1, there is almost nothing to save, but you still pay all of the above. Q25.1 measures exactly this.

#### 10.4.3 ❓ Questions on slide 25

##### ❓ Q25.1 — Why "only useful if C is low more than 50 % of the time"?

<details>
<summary>Explain the 50 % rule with numbers. When does isolation save a lot, and when does it save nothing at all?</summary>

**Measured** (simulation, 1 000 cycles, random 32-bit A and B; bit flips at the adder inputs, which drive all of the adder's switching):

| How C behaves | Original | With isolation | Saving |
|---|--:|--:|--:|
| C low 90 % of cycles | 31 949 | 6 409 | **−80 %** ✅ |
| C low 50 %, in runs of 8 cycles | 32 361 | 17 994 | −44 % |
| C low 50 %, changing **every** cycle | 31 967 | 32 126 | **0 %** ❌ |
| C low 10 % of cycles | 32 177 | 32 127 | 0 % ❌ |

**Reading the table:**
- When C is low **most** of the time, the adder is quiet most of the time: big saving.
- When C changes every cycle, every cycle is a jump 0 → data or data → 0. For random data that flips ~16 bits, the same as data → data. **The saving disappears**, and the AND gates' own power makes it a loss.
- When C is mostly high, there is almost nothing to save, but the costs ([10.4.2](#1042-only-useful-if-c-is-low-more-than-50--of-the-time)) are still paid.

So **50 % is a rule of thumb**: the real break-even depends on how big the unit is, how often C changes, and the data. Check it with Method 2 ([10.1.3](#1013-method-2--use-logic-simulation-to-calculate-n_switch)).

</details>

##### ❓ Q25.2 (optional) — When isolation makes it worse

<details>
<summary>Same circuit, but A and B are <b>counters</b> (they increase by 1 each cycle, starting near <code>0x7FFF_FF00</code>). Predict, then check: does operand isolation still help?</summary>

**Predict:** a counter changes only ~2 bits per step. But the value itself has ~24 ones. Forcing it to 0 and back flips **all** of those ~24 bits, twice.

**Measured** (same test, counter data):

| How C behaves | Original | With isolation | Result |
|---|--:|--:|---|
| C low 90 % | 4 031 | 4 371 | **8 % worse** |
| C low 50 %, runs of 8 | 4 031 | 4 616 | 15 % worse |
| C low 50 %, changing every cycle | 4 031 | 22 002 | **5.5× worse** |
| C low 10 % | 4 031 | 7 606 | 89 % worse |

**Why:** with **correlated** data (counters, addresses, slowly changing values, small numbers), consecutive values differ by only a few bits. Isolation replaces those small changes with big jumps to 0 and back. The fix is to **hold the previous value** instead of forcing 0, which is exactly slide 26.

</details>

---

### 10.5 Slide 26 — Other Alternatives

> 📊 **Lecture slide 26**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 26: Other Alternatives](img/lp/s26.png)

#### 10.5.1 Store previous value of A and B in a register, used instead of 0 input to mux

Take slide 25's circuit and replace the **constant 0** on each input mux with a **register holding the last value the adder used**:

```text
   slide 25:   E = C ? A : 0          slide 26:   E = C ? A : A_q     (A_q = last A used)

          A ──┬──────────────►│1
              │               │ MUX ── E ──► adder
              └──►[FF, en=C]─►│0
                     A_q      ▲ C
```

```verilog
always @(posedge clock)
  if (C) begin A_q <= A; B_q <= B; end   // remember the values the adder just used
assign E = C ? A : A_q;                   // C = 0: the adder sees the SAME values as last time
assign F = C ? B : B_q;
```

When C = 0 the adder's inputs **don't change at all**. When C goes back to 1, they move only by the real difference between the old and new data, **never through 0**. There is **no extra cycle**: when C = 1 the live value goes straight through the mux.

#### 10.5.2 Must consider power overhead of register (including extra C_load on clock)

| Overhead | Why |
|---|---|
| 64 new flops | Area, plus each flop's own internal power when it loads |
| **Extra C<sub>load</sub> on the clock** | 64 more clock pins on the clock tree. They are enabled by C, so synthesis can clock-gate them; the ICG and the flops below it still see the clock whenever C = 1. |
| 64 muxes | Same cost and timing as slide 25's AND gates |

#### 10.5.3 Not likely to be beneficial here, might be beneficial for a larger design (e.g. multiplier)

The saving is "energy the unit wastes on unused inputs". The cost is "64 flops + their clock load". So the bigger and glitchier the unit, the better the deal:

- **32-bit adder:** a few hundred gates. The 64 flops cost about as much as the adder wastes → "not likely to be beneficial here".
- **32×32 multiplier:** thousands of gates (grows with N²) and lots of glitching → "might be beneficial", and in practice usually is ([T1](#-t1--a-multiplier-that-works-for-nothing-): −90 % input toggles).

#### 10.5.4 The two pictures — energy wasted in MULT, and FFs that freeze its inputs

| Picture | What it shows |
|---|---|
| Left: MULT → mux selected by B. "**Energy in MULT wasted if B does not select new mult output and inputs change**" | Same problem as slide 24, with a multiplier: when B doesn't pick the multiplier's output, its switching is wasted |
| Right: each MULT input = mux of (live input, FF). "**Overhead of FF acceptable here if B does not change a lot**" | The 10.5.1 circuit in front of a multiplier |
| "**FFs freezes logic inputs to MULT to prevent useless toggling**" | The FFs hold the inputs still while B = 0, so the multiplier doesn't switch |

#### 10.5.5 ❓ Questions on slide 26

##### ❓ Q26.1 — Why not for the adder, but yes for the multiplier?

<details>
<summary>Why does the slide say storing the previous value is "not likely to be beneficial" for the adder, but "might be beneficial" for a multiplier?</summary>

Compare what you **pay** with what you **save**:

| | 32-bit adder | 32×32 multiplier |
|---|---|---|
| Size | A few hundred gates (grows with N) | Thousands of gates (grows with N²) |
| Glitching | Moderate | Heavy: often 20–60 % of its power |
| Energy wasted per unused input change | Small | **Large** |
| Cost of 64 flops + clock load | About the same as the adder's waste | Small compared with the multiplier's waste |
| Timing | A mux in front of a fast adder hurts | Often hidden: multipliers are already pipelined |

So the same 64 flops are a bad deal for the adder and a good deal for the multiplier. Measured on a multiplier in [T1](#-t1--a-multiplier-that-works-for-nothing-): with valid data 10 % of the time, holding the operands removed **90 %** of input toggles, and AND-isolation **82 %**.

</details>

##### ❓ Q26.2 — Build slide 26 on the slide-25 adder, and measure it

<details>
<summary>Write slide 26's circuit (register + mux) for the slide-25 adder. Compare its adder-input toggles with the original and with slide 25's isolation, for random data and for counter data.</summary>

```systemverilog
module add_hold (
  input  logic        clock, C,
  input  logic [31:0] A, B,
  output logic [31:0] D
);
  logic [31:0] A_q, B_q, E, F;

  always_ff @(posedge clock)
    if (C) begin A_q <= A; B_q <= B; end   // remember the values the adder just used

  assign E = C ? A : A_q;                   // slide 26: previous value instead of slide 25's 0
  assign F = C ? B : B_q;

  always_ff @(posedge clock)
    if (C) D <= E + F;
    else   D <= A;
endmodule
```

**Measured** (1 000 cycles each; bit flips at the adder inputs; D identical in all three versions):

| Data | How C behaves | Original | Slide 25: force 0 | **Slide 26: hold** |
|---|---|--:|--:|--:|
| random | low 90 % | 31 949 | 6 409 | **3 146** |
| random | low 50 %, every cycle | 31 967 | 32 126 | **15 827** |
| random | low 50 %, runs of 8 | 32 361 | 17 994 | **15 907** |
| random | low 10 % | 32 177 | 32 127 | **29 058** |
| counter | low 90 % | 4 031 | 4 371 | **728** |
| counter | low 50 %, every cycle | 4 031 | 22 002 | **2 089** |
| counter | low 50 %, runs of 8 | 4 031 | 4 616 | **2 318** |
| counter | low 10 % | 4 031 | 7 606 | **3 686** |

**What the table shows:**
- Holding the previous value is **never worse than the original**, for any data and any C pattern. Forcing 0 often is.
- It helps even when C changes every cycle (−50 %), where slide 25 saved nothing.
- These counts are only the adder side. You still have to subtract the flops' own power and clock load (10.5.2), which is why the slide says it's not likely worth it **for an adder**.

</details>

##### 🧩 T1 — A multiplier that works for nothing ⭐

🎯 **The question:** *"Valid data arrives in about 10 % of cycles. Find the power bug and fix it."*

```systemverilog
module mul_stage (input logic clk, vld, input logic [31:0] a, b, output logic [63:0] p);
  logic [63:0] prod;
  assign prod = a * b;
  always_ff @(posedge clk)
    if (vld) p <= prod;
endmodule
```

What is happening, cycle by cycle:

| Cycle | 1 | 2 | 3 | 4 | 5 | 6 |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| `vld` | 0 | 0 | **1** | 0 | 0 | 0 |
| `a`, `b` (whatever is on the bus) | 7, 3 | 9, 4 | **5, 6** | 2, 8 | 1, 1 | 6, 6 |
| Multiplier computes | 21 | 36 | **30** | 16 | 1 | 36 |
| Result stored in `p`? | ✘ | ✘ | ✔ | ✘ | ✘ | ✘ |

```text
   a ──┐   ┌──────────────┐
       ├──►│  32×32 MULT  ├── prod ──►[ FF, en = vld ]──► p
   b ──┘   └──────────────┘
           huge + glitchy;          the flop is enabled (fine),
           switches EVERY cycle     but the multiplier is not
```

🧠 **Think first:** the flop is already enable-gated. What still switches when `vld = 0`?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: find the waste.** The multiplier is combinational, so it recomputes every time `a` or `b` move, even when nobody stores the result. A 32×32 multiplier is one of the biggest, most glitchy blocks in a datapath.

**Step 2, fix A: AND-isolation** (same latency):

```systemverilog
module mul_stage_iso (input logic clk, vld, input logic [31:0] a, b, output logic [63:0] p);
  logic [31:0] a_iso, b_iso;
  assign a_iso = a & {32{vld}};        // vld = 0 → multiplier inputs held at 0
  assign b_iso = b & {32{vld}};
  always_ff @(posedge clk)
    if (vld) p <= a_iso * b_iso;
endmodule
```

**Step 3, fix B: hold the operands in enabled flops** (one more cycle of latency):

```systemverilog
module mul_stage_hold (input  logic clk, vld, input logic [31:0] a, b,
                       output logic [63:0] p, output logic p_vld);
  logic [31:0] a_q, b_q;
  logic        v_q;
  always_ff @(posedge clk) begin
    v_q <= vld;
    if (vld) begin a_q <= a; b_q <= b; end   // operands move ONLY for real work
  end
  always_ff @(posedge clk) begin
    p_vld <= v_q;
    if (v_q) p <= a_q * b_q;
  end
endmodule
```

**Step 4: measured** (2000 cycles, `vld` = 1 in 10 % of cycles, same results checked for all three):

| Version | Bit flips at the multiplier inputs | |
|---|--:|--:|
| Original | 64 484 | — |
| Fix A: AND-isolation | 11 556 | **−82 %** |
| Fix B: hold operands | 6 201 | **−90 %** |

**Why fix B saves more:** with AND-isolation the inputs jump **0 → data → 0** around every valid cycle. Holding the last value means the inputs move only by the change between two real operands.

**Which one to choose**

| | Fix A: AND-isolation | Fix B: hold operands |
|---|---|---|
| Latency | Same | **+1 cycle** |
| Area | 64 AND gates | 64 flops (become clock-gated) |
| Timing | AND gate **on the critical path** into the multiplier | Clean: the multiplier starts from flops |
| Good when | Latency is fixed | A pipeline stage is acceptable or already exists |

Slide 25's warning applies to both: only worth it if the unit is **idle most of the time** (`vld` low more than ~50 %).

</details>

> 💡 Fix B costs one cycle. Slide 26's own picture (register **plus a mux**, [Q26.2](#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it)) gives the same saving with **no** extra cycle.

##### ❓ Q26.3 (optional coding) — Same freeze with one latch per bit

<details>
<summary>Slide 26 uses a flop <b>and</b> a mux per bit. Can you get exactly the same behaviour with a single latch per bit? What do you have to watch out for?</summary>

A latch that is **transparent while C = 1** passes the live value when the result is needed, and **holds** the last value when C = 0. That is exactly the flop + mux behaviour:

```systemverilog
module add_latch (
  input  logic        clock, C,
  input  logic [31:0] A, B,
  output logic [31:0] D
);
  logic [31:0] add_a, add_b;

  always_latch
    if (C) begin add_a <= A; add_b <= B; end   // transparent when C = 1, HOLDS when C = 0

  always_ff @(posedge clock)
    if (C) D <= add_a + add_b;
    else   D <= A;
endmodule
```

**Measured:** the adder-input toggle counts are **identical** to the slide-26 column in Q26.2 for all 8 cases (the adder sees the same values), and D is identical.

**What to watch out for:**
- **Glitches on C:** C drives 64 latch enables. A glitch could let a changing value through. That's only a power issue, not a functional one (the result is unused when C = 0), but C should come straight from a flop.
- **Timing:** the path goes through a transparent latch, so the latch delay is added to the adder's path, and STA must handle latches (time borrowing).
- **Gain:** one latch instead of a flop + mux per bit, and no clock pins. This is known as **guarded evaluation** / latch-based operand isolation.

</details>

---

### 10.6 Slide 27 — Summary

> 📊 **Lecture slide 27**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 27: Summary – Low Power Sub-module 2](img/lp/s27.png)

| Summary point | Where it's covered |
|---|---|
| Energy per micro-op: DRAM > SRAM > Arithmetic > Register; off-chip > on-chip > 3DIC | Slide 19 table, [Q23.1](#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go) |
| Algorithms that minimize high-energy micro-ops | [10.2.1 Point 1](#1021-point-1--use-algorithms-that-require-fewer-high-energy-micro-operations) |
| Logic that minimizes extra micro-ops ("adding pipeline registers increases energy/op") | [10.2.2 Point 2](#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design), [Q23.4](#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation) |
| Minimize wasted toggling: freeze the inputs of large combinational units when not needed | [10.3](#103-slide-24--reducing-useless-toggling-at-logic-level) – [10.5](#105-slide-26--other-alternatives), [T1](#-t1--a-multiplier-that-works-for-nothing-) |

---

### 10.7 Beyond the slides — how a real CPU reduces toggling

| Technique | Where in a CPU | Idea |
|---|---|---|
| **Operand isolation / data gating** | Integer multiplier, divider, FP units, AGUs | Hold operands when the issue slot has no valid µ-op of that type |
| **Valid-qualified pipeline enables** | Every pipeline register | `if (valid_in && !stall) stage_q <= ...`. Bubbles and stalls don't move the datapath, and synthesis turns this into clock gating. |
| **Don't clear what's invalid** | Payload of flushed µ-ops | On flush, clear only the **valid bit**, not the 64-bit payload ([T2](#-t2--the-flush-that-burns-power)) |
| **Read-port enables** | Register file, caches, BTB, TLB | Don't read the RF for an operand obtained through bypass ([T4](#-t4--register-file-read-port-gating)). Don't read BTB/predictors for non-branches (pre-decode filter). |
| **Way prediction / way memoization** | L1 I-cache and D-cache | Read 1 way instead of 4–8 in parallel. This saves a lot of SRAM read energy. |
| **Filter caches / L0 loop buffer** | Front end | Tight loops replay from a small buffer, so the I-cache and decoders are clock-gated |
| **Narrow-width detection** | ALU, RF | If the upper 32 bits are zero or sign-extension, gate the upper half |
| **Glitch reduction** | Adders, multipliers | Balance path delays and add pipeline flops in the Wallace tree (glitches can be 20–60 % of multiplier power) |
| **Bus encoding** | Long buses, memory interfaces | Gray-code addresses for sequential access ([T3](#-t3--8-bit-address-counter-on-a-long-bus-)). Bus-invert coding ([T5](#-t5-optional--bus-invert-encoding)). |
| **Hierarchical clock gating** | Whole design | Gating near the root saves the clock-tree buffers too, not just the leaf flops |
| **Avoid wasted speculation** | Front end / LSU | Throttle fetch when branch confidence is low. Each wrong-path µ-op is pure wasted energy. |

#### 10.7.1 ❓ Questions: fewer toggles on data that IS needed (buses)

Slides 24–26 remove toggles nobody needs. T3 and T5 go one step further: the data on a long bus **is** needed, but you can encode it so **fewer bits flip** per transfer.

##### 🧩 T3 — 8-bit address counter on a long bus ⭐

🎯 **The question:** *"An 8-bit address counter drives a long bus to a memory and increments every cycle. Make it lower power."*

What is being asked: **where does the power go?**

```text
   ┌──────────┐      8 long, high-capacitance wires (e.g. 3 mm across the chip)      ┌──────────┐
   │ counter  ├═════════════════════════════════════════════════════════════════════►│  memory  │
   └──────────┘      every bit that flips charges or discharges a big wire           └──────────┘
   Power on this bus  ∝  number of wires that flip per cycle
```

So the question really is: **can we count while flipping fewer wires per step?**

🧠 **Think first:** write the binary numbers 0 to 8 and count how many bits change at each step. Is there a code where only **one** bit changes per step?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: count the flips.** Binary vs Gray code:

| Step | Binary | Bits flipped | Gray | Bits flipped |
|---|---|:-:|---|:-:|
| 0 → 1 | `0000_0001` | 1 | `0000_0001` | 1 |
| 1 → 2 | `0000_0010` | **2** | `0000_0011` | 1 |
| 2 → 3 | `0000_0011` | 1 | `0000_0010` | 1 |
| 3 → 4 | `0000_0100` | **3** | `0000_0110` | 1 |
| 4 → 5 | `0000_0101` | 1 | `0000_0111` | 1 |
| 5 → 6 | `0000_0110` | **2** | `0000_0101` | 1 |
| 6 → 7 | `0000_0111` | 1 | `0000_0100` | 1 |
| 7 → 8 | `0000_1000` | **4** | `0000_1100` | 1 |

Binary: bit 0 flips every step, bit 1 every 2 steps, bit 2 every 4 steps… so on average 1 + ½ + ¼ + … ≈ **2 flips per step**. Gray: **always exactly 1**.

**Step 2: the code.** Keep a cheap binary counter locally, and send **Gray** on the long bus:

```systemverilog
module gray_counter (
  input  logic       clk, rst_n, inc,
  output logic [7:0] g                    // drives the long bus
);
  logic [7:0] b, b_next;
  assign b_next = b + 1'b1;               // the +1 is easy in binary

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)   begin b <= '0;  g <= '0; end
    else if (inc) begin b <= b_next;
                        g <= b_next ^ (b_next >> 1);   // binary → Gray, then REGISTER it
                  end
endmodule
```

**Why each choice**

| Choice | Why |
|---|---|
| Binary counter inside | `+1` is simple and small in binary. It is **local**, so its flips are cheap. |
| `b ^ (b >> 1)` | Standard binary → Gray conversion: each Gray bit = this binary bit XOR the bit above it. |
| **Register** `g` | The XOR conversion could glitch. A flop drives the long bus, so each wire switches **once, cleanly** per step. |
| Gray only on the **long** wires | That's where the capacitance (and so the power) is. On a short local bus the extra flops would cost more than they save. |

**Step 3: the receiver converts back** (if it needs binary):

```systemverilog
function automatic logic [7:0] gray2bin(input logic [7:0] g);
  for (int i = 0; i < 8; i++)
    gray2bin[i] = ^(g >> i);              // bin[i] = XOR of g[7:i]
endfunction
```

**Step 4: measured.** 256 increments: binary bus **510 flips**, Gray bus **256 flips**, so **~50 % less bus switching**. `gray2bin` was checked for all 256 codes.

**🔁 Follow-ups**
- *"When does Gray NOT help?"* Random (non-sequential) addresses: Gray only guarantees 1 flip for **+1** steps. Also on short buses, or when the conversion lands on a critical path.
- *"Where else do you see Gray counters?"* **Async FIFO pointers**: only one bit changes per step, so a synchronizer in the other clock domain can never see a mix of old and new bits.

</details>

##### 🧩 T5 (optional) — Bus-invert encoding

🎯 **The question:** *"On an 8-bit off-chip bus, if more than 4 bits would change compared with the previous word, send the inverted word and set an extra `inv` wire. Implement the encoder."*

A worked example of what is being asked:

```text
   previous bus : 0000_0000
   new data d   : 1111_1110     → sending d flips 7 wires
   send ~d      : 0000_0001     → flips 1 data wire, plus inv: 0 → 1  = 2 flips
   receiver     : inv = 1, so data = ~bus = 1111_1110 ✔
```

<details>
<summary>✅ Answer, step by step</summary>

```systemverilog
module bus_invert (
  input  logic       clk, rst_n,
  input  logic [7:0] d,          // data we want to send
  output logic [7:0] bus,        // what actually goes on the wires
  output logic       inv         // 1 = bus holds ~d
);
  function automatic int ones(input logic [7:0] x);   // popcount
    ones = 0;
    for (int i = 0; i < 8; i++) ones += x[i];
  endfunction

  logic [7:0] flips;
  assign flips = d ^ bus;        // 1 = this wire would change if we sent d

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)                begin bus <= '0;  inv <= 1'b0; end
    else if (ones(flips) > 4)  begin bus <= ~d;  inv <= 1'b1; end   // cheaper to send the inverse
    else                       begin bus <=  d;  inv <= 1'b0; end
endmodule
// receiver: data = inv ? ~bus : bus;
```

**Why each part**

| Part | Why |
|---|---|
| `d ^ bus` | Compare with what is **on the wires now**, not with the previous `d`. |
| Loop popcount | Works in every simulator and synthesizes to a small adder tree. (`$countones` also works in most tools.) |
| `> 4` | If more than half the wires would flip, the inverse flips fewer than half. |
| Registered outputs | The wires switch once per cycle, cleanly. |

**Measured** (400 random words, decode checked every cycle): **1 601 flips → 1 349** including the `inv` wire (**−16 %**). The worst case drops from 8 flips to 4 + 1.

**When it's worth it:** only on **very high-capacitance** wires (off-chip pins, long global buses). The popcount and compare logic cost power and delay of their own.

</details>

---

### 10.8 How to decide — the engineer's checklist

```
For a candidate block X:
 1. What fraction of cycles is X's output actually USED?        (utilization u)
 2. When unused, do X's inputs still change?                    (wasted activity)
 3. Energy of X per evaluation  vs  overhead of gating logic     (big X => worth it)
 4. Is the enable available EARLY enough? (timing!)
 5. Does gating change function? (equivalence check / LEC must pass)
 6. Is the data correlated? Then HOLD the old value, don't force 0.
 Gate if:  (1-u) * E_wasted  >  E_overhead_per_cycle    and timing closes.
```

---

### 10.9 ⚡ Rapid-fire on slides 22–26

| Question | Short answer |
|---|---|
| Method 1 vs Method 2 (slide 22)? | Method 1: one fixed N<sub>switch</sub> for every node (rough, early). Method 2: N<sub>switch</sub> from logic simulation (accurate, finds waste). |
| What does "interpolate for nodes not in RTL" mean? | RTL simulation only knows registers/ports; the tool propagates activity through the synthesized gates to estimate the rest |
| Why can RTL-based power miss glitch power? | RTL simulation has zero delay, so it has no glitches |
| Slide 23 point 1 in one line? | Pick algorithms with fewer expensive operations (fewer multiplies, integer not FP, fewer DRAM accesses) |
| Slide 23 point 2 in one line? | In the RTL: muxes instead of arithmetic/shifters, fewer registers, fewer memory accesses |
| Slide 23 point 3 in one line? | Don't let big units switch on data nobody uses: combinational logic evaluates whenever inputs change |
| Slide 23 point 4 in one line? | Let synthesis optimize for power (activity file, clock gating, multi-V<sub>t</sub>), not just area |
| Operand isolation is only useful if…? | The unit's result is unused most of the time (slide 25: C low > 50 %) |
| Why can forcing inputs to 0 make power worse? | Every 0 ↔ data jump flips many bits; with correlated data that is more than the original small changes |
| Hold the previous value vs force 0? | Hold is never worse than the original, but costs flops (or latches) and clock load |
| Why freeze a multiplier but not an adder? | Multiplier waste (N², glitchy) ≫ cost of the freeze flops; adder waste ≈ cost |
| Glitch power in multipliers? | Can be 20–60 %. Fix with path balancing or pipelining. |
| Gray code where? | Counters/pointers on long buses, async FIFO pointers |

---

## 11. 🧮 Formula-based interview questions

> 📊 **Lecture slides 19–20**, Dr. Paul Franzon, *Low Power Design* ([full deck](slides/LowPower.pdf))

![Slide 19: Energy / Micro-operation Examples](img/lp/s19.png)

![Slide 20: Typical Power Distribution](img/lp/s20.png)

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

> ⭐ The slide 23 / 27 numericals (pipeline registers and energy per op, MAC vs DRAM) are in §10 under their slide: [Q23.4](#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation) and [Q23.1](#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go).

---

## 12. 💻 RTL coding questions

> **How every question is laid out**
> 1. 🎯 **The question**: what the interviewer says, plus a **picture of what is being asked** (block diagram, waveform or table).
> 2. 🧠 **Think first**: a hint. Try to sketch your own answer before opening the solution.
> 3. ✅ **Answer**: built step by step, with **why** each line is written the way it is.
> 4. 🔁 **Follow-ups**: what the interviewer usually asks next.
>
> ⭐ = asked very often. *(optional)* = you can skip it without losing anything important; doing it gives a deeper understanding.
> Every piece of code and every waveform below came from simulation (Icarus Verilog, `iverilog -g2012`).

| Part | Questions | Concept behind them |
|---|---|---|
| **A. Clock gating** | [CG1](#-cg1--why-is-clk--en-not-a-clock-gate-) · [CG2](#-cg2--write-a-glitch-free-clock-gate-icg-) · [CG3](#-cg3--latch-based-vs-negedge-flop-based-gating) · [CG4](#-cg4--clock-gate-for-negative-edge-flops-or-type) · [CG5](#-cg5--add-a-test-scan-enable) · [CG6](#-cg6--glitch-free-clock-mux-) · [CG7](#-cg7--auto-clock-gate-a-unit-after-n-idle-cycles-) · [CG8](#-cg8--from-an-rtl-enable-to-an-icg) · [CG9](#-cg9-optional--divide-by-2-generated-clock-or-clock-enable) | [§9.2](#92-clock-gating-the-complete-picture) |
| **B. Power gating** | [PG1](#-pg1--isolation-cells-and-the-clamp-value-) · [PG2](#-pg2--retention-flop-) · [PG3](#-pg3--the-power-controller-sequence-fsm-) · [PG4](#-pg4-optional--daisy-chained-power-switches-with-ack) | [§9.3](#93-power-gating-the-complete-picture), [§9.4](#94-power-down-and-power-up-sequence--frequently-asked), [UPF guide](upf.md) |
| **C. Toggle reduction** (⭐ now inside §10) | [T1](#-t1--a-multiplier-that-works-for-nothing-) · [T2](#-t2--the-flush-that-burns-power) · [T3](#-t3--8-bit-address-counter-on-a-long-bus-) · [T4](#-t4--register-file-read-port-gating) · [T5](#-t5-optional--bus-invert-encoding) | [§10](#10--slides-2226-every-topic-and-every-question), under slides 23, 24, 26 |

---

### Part A — Clock gating

#### 🧩 CG1 — Why is `clk & en` not a clock gate? ⭐

🎯 **The question:** *"A junior engineer wants to stop the clock to a block and writes `assign gclk = clk & en;`. Is that OK? Draw the waveform."*

```text
   en  ──────┐
             ├──[AND]──► gclk ──► 32 flops
   clk ──────┘
```

What is really being tested: do you know that `en` is made by **logic**, so it can change **at any moment inside a cycle**, including while `clk` is HIGH?

🧠 **Think first:** draw `clk`, then draw an `en` that rises in the **middle of a HIGH phase**. What does the AND output look like at that moment?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: when does `en` change?** `en` comes from flops that update on the rising edge, plus some logic after them. So it settles a little **after** the rising edge, which is while `clk` is still HIGH.

**Step 2: AND the two waveforms** (from simulation):

```text
  clk         ____┌───┐___┌───┐___┌───┐___┌───┐___┌───
  en          ______________┌───────────────┐_________
  clk&en      ______________┌─┐___┌───┐___┌─┐_________
                            ▲               ▲
                 en rose while clk HIGH     en fell while clk HIGH
                 → half-width pulse         → half-width pulse
```

**Step 3: why those short ("runt") pulses are a disaster**

| Problem | What happens |
|---|---|
| Too narrow for the flops | A pulse shorter than the flop's minimum pulse width may clock some flops and not others, or make them metastable. |
| Extra clock edge | The block sees a rising edge at a time that is **not** a real clock edge, so it captures half-computed data. |
| Logic glitches pass straight through | If `en` comes from combinational logic, every hazard on `en` while `clk` is high becomes a clock pulse. |
| STA cannot time it | The timing tool assumes clock edges only happen at clock edges. |

In the testbench, `en` was changed in the middle of high phases 4 times: `clk & en` produced **4 runt pulses**.

**One-line answer for the interview:** *"The AND gate passes changes of `en` straight onto the clock while `clk` is high, so you get pulses shorter than half a period. You need a latch (an ICG cell) to freeze `en` during the high phase."*

**🔁 Follow-ups**
- *"Is `clk & en` ever safe?"* Only if `en` is guaranteed to change while `clk` is LOW, for example from a negative-edge flop. That is [CG3](#-cg3--latch-based-vs-negedge-flop-based-gating).
- *"What about `clk | ~en`?"* Same problem, mirrored: it glitches when `en` changes while `clk` is LOW. See [CG4](#-cg4--clock-gate-for-negative-edge-flops-or-type).

</details>

---

#### 🧩 CG2 — Write a glitch-free clock gate (ICG) ⭐

🎯 **The question:** *"Fix CG1. Write an RTL model of a glitch-free clock gate for positive-edge flops."*

What the box must do:

```text
   en  (may change ANY time) ──►┌─────────┐
                                │    ?    ├──► gclk : only FULL pulses,
   clk ────────────────────────►└─────────┘          exact copies of clk pulses
```

Requirement in plain words: **once a clock pulse has started, the on/off decision must not change until that pulse ends.**

🧠 **Think first:** you need something that **listens to `en` only while `clk` is LOW** and **holds it while `clk` is HIGH**. Which storage element is "open" for half a cycle?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: choose the storage element.** A **latch that is transparent while `clk` is LOW**:
- While `clk` is LOW, `gclk = clk & anything = 0`, so `en` can change freely: nobody sees it.
- While `clk` is HIGH, the latch is **closed**, so its output cannot change. The AND gate gives either a **whole** pulse or **nothing**.

**Step 2: the code**

```systemverilog
module icg (
  input  logic clk,
  input  logic en,     // functional enable from your RTL
  input  logic te,     // test enable for scan (see CG5)
  output logic gclk
);
  logic en_lat;

  always_latch
    if (!clk) en_lat <= en | te;   // transparent while clk is LOW, holds while HIGH

  assign gclk = clk & en_lat;      // AND type: gclk rests LOW when gated off
endmodule
```

**Step 3: the waveform** (simulation, same `en` as CG1):

```text
  clk         ____┌───┐___┌───┐___┌───┐___┌───┐___┌───
  en          ______________┌───────────────┐_________
  en_lat      ________________┌───────────────┐_______   ← follows en only while clk is LOW
  gclk        ____________________┌───┐___┌───┐_______   ← only full pulses
```

`en` rose in the middle of a high phase. The latch was closed, so it waited until `clk` went low, and the first gated pulse is the next **complete** one. Simulation: **0 runt pulses**.

**Why each line is written this way**

| Line | Why |
|---|---|
| `always_latch if (!clk)` | The latch is open only while `clk` is LOW, which is exactly when changes are invisible at the AND output. |
| `en \| te` | `te` forces the clock on during scan test. It goes **before** the latch so it is also glitch-free ([CG5](#-cg5--add-a-test-scan-enable)). |
| `<=` in the latch | Recommended style for latches (same rule as flops: storage elements use non-blocking). |
| `clk & en_lat` (AND) | Positive-edge flops expect a stopped clock to rest **LOW**. An AND gate outputs 0 when disabled. |

**Step 4: timing (what makes ICGs hard in real chips).** `en` must reach the latch **before the next rising edge** (minus the ICG setup time). The tools call this the **clock-gating setup check**. A late enable is a classic critical path. That is why enables should come straight from flops, with little logic.

**Step 5: in a real project you don't write this module.** You instantiate the **library ICG cell** (the name depends on the library, e.g. `CKLNQD*`, `*ICG*`), or more often you just write `if (en) q <= d;` and let synthesis insert the cell ([CG8](#-cg8--from-an-rtl-enable-to-an-icg)). The latch and AND are inside **one cell**, so CTS can't put delay between them.

**🔁 Follow-ups**
- *"Why is it called *integrated* clock gate?"* Because latch + AND are one characterized cell. Built from separate gates, the clock could arrive at the latch and the AND at different times, which reopens the glitch window.
- *"Could you use a flop instead of a latch?"* Next question.

</details>

---

#### 🧩 CG3 — Latch-based vs negedge-flop-based gating

🎯 **The question:** *"Could you replace the latch with a negative-edge flop? Both look glitch-free. What is the difference?"*

```text
   (a) latch ICG                                (b) negedge-flop gate
   en ─►[LATCH, open while clk=0]─┐              en ─►[FF @negedge clk]─┐
                                  [AND]─► gclk                          [AND]─► gclk
   clk ───────────────────────────┘              clk ───────────────────┘
```

🧠 **Think first:** both only change the enable while `clk` is LOW, so both are glitch-free. The difference must be **timing**: by **when** does `en` have to arrive?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: give both circuits an `en` that arrives late**, in the low phase *after* the falling edge (simulation):

```text
  clk         ____┌───┐___┌───┐___┌───┐___┌───┐___┌───
  en          __________┌───────────────────────┐_____
  latch gclk  ____________┌───┐___┌───┐___┌───┐_______   ← en got in: the very next pulse passes
  flop gclk   ____________________┌───┐___┌───┐___┌───   ← flop sampled en at the falling edge
                        ▲                                   (before en arrived): one cycle LATE
                   en arrives here
```

**Step 2: compare**

| | (a) Latch ICG | (b) Negedge flop |
|---|---|---|
| Glitch-free? | ✅ | ✅ |
| `en` must arrive before… | the next **rising** edge | the **falling** edge, half a cycle earlier |
| Time budget for the enable logic | ≈ 1 full cycle | ≈ ½ cycle |
| If `en` is late | still fine up to the rising edge | gating is one cycle late, so the function changes |

**Why industry uses the latch:** the enable is launched by a rising-edge flop and usually goes through some logic. The latch gives it almost a **full cycle**. The flop gives only **half**, which is much harder to close at speed.

**🔁 Follow-up:** *"When would you see the flop version?"* In flows that forbid latches (some FPGA or DFT methodologies). Then the enable must meet half-cycle timing.

</details>

---

#### 🧩 CG4 — Clock gate for negative-edge flops (OR type)

🎯 **The question:** *"Part of your design uses `always_ff @(negedge clk)`. Design a clock gate for those flops."*

What negative-edge flops need from a gated clock:

```text
   active edge = FALLING edge  ──┐__
   so a STOPPED clock must rest HIGH (no falling edges), and every low pulse must be full width
```

🧠 **Think first:** take the AND-type ICG and mirror everything: the resting level, the gate type and when the latch is open.

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: what goes wrong without a latch** (`clk | ~en`, simulation). It glitches when `en` changes while `clk` is LOW:

```text
  clk         ____┌───┐___┌───┐___┌───┐___┌───┐___┌───
  en          __________┌───────────────┐_____________
  clk|~en     ──────────┐_┌───┐___┌───┐_┌─────────────
                        ▲ falling edge at a random time ▲ runt LOW pulse
```

**Step 2: mirror the ICG.** The latch is open while `clk` is HIGH (when the OR output is forced to 1 anyway), and the gate is an OR:

```systemverilog
module icg_or (
  input  logic clk, en, te,
  output logic gclk
);
  logic en_lat;

  always_latch
    if (clk) en_lat <= en | te;    // transparent while clk is HIGH, holds while LOW

  assign gclk = clk | ~en_lat;     // OR type: gclk rests HIGH when gated off
endmodule
```

```text
  clk         ____┌───┐___┌───┐___┌───┐___┌───┐___┌───
  en          __________┌───────────────┐_____________
  en_lat      ____________┌───────────────┐___________
  gclk        ────────────────┐___┌───┐___┌───────────   ← only full LOW pulses, rests HIGH
```

Simulation: **0 runt pulses**.

**Step 3: the rule to remember**

| Flops use | Stopped clock rests | Gate | Latch transparent while |
|---|---|---|---|
| `posedge clk` | LOW | AND: `clk & en_lat` | `clk` LOW |
| `negedge clk` | HIGH | OR: `clk \| ~en_lat` | `clk` HIGH |

**Memory trick:** *the latch is open exactly when `clk` already forces the gate output to its resting value*, so changes on `en` can never be seen.

</details>

---

#### 🧩 CG5 — Add a test (scan) enable

🎯 **The question:** *"During scan test, every flop is chained into a shift register. What happens to flops behind an ICG, and how do you fix it?"*

```text
   scan shift: all flops form one long shift register
   scan_in ─►[FF]─►[FF]─►[FF]─►[FF]─► ... ─► scan_out
                    ▲     ▲     ▲
                    └─────┴─────┴── these flops sit behind an ICG.
                                    In test mode "en" is random (its flops hold scan data),
                                    so gclk may be STOPPED → the chain is broken.
```

🧠 **Think first:** you need a way to **force** the clock on in test mode, without making it glitch.

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: the fix is the `te` input already in CG2:**

```systemverilog
always_latch
  if (!clk) en_lat <= en | te;     // te = 1 → clock always on

// usage
icg u_icg (.clk(clk), .en(stage_en), .te(scan_en), .gclk(stage_gclk));
```

Simulation: with `en = 0`, holding `te = 1` for 5 cycles gave **5 gated pulses**, and 0 after `te` dropped.

**Step 2: why `te` goes *before* the latch, not after the AND**

| Option | Problem |
|---|---|
| `gclk = (clk & en_lat) \| (clk & te)` | `te` changing while `clk` is high would glitch the clock again |
| Mux the clock: `test_mode ? clk : gclk` | A clock mux adds skew and is its own glitch problem ([CG6](#-cg6--glitch-free-clock-mux-)) |
| ✅ `en \| te` into the latch | `te` gets the same glitch protection as `en`, costs one OR gate |

**Step 3: which test signal to connect** (good detail for interviews):
- **`te = scan_enable`**: the clock is forced on only while **shifting**. During the **capture** cycle the real `en` logic controls the clock, so the gating logic itself gets tested. ✅ Most common.
- **`te = test_mode`**: the clock is always on in test. Simpler, but the enable logic is never tested, so you lose fault coverage.

</details>

---

#### 🧩 CG6 — Glitch-free clock mux ⭐

🎯 **The question:** *"A block must switch between `clk0` (fast PLL clock) and `clk1` (slow, unrelated clock) while running, for example when entering a low-power mode. `assign clk_out = sel ? clk1 : clk0;` is not allowed. Design a glitch-free clock mux."*

What goes wrong with the plain mux (simulation, `sel` changes at a random moment):

```text
  clk0            __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─
  clk1            __┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____
  sel             _____________┌──────────────────────────────────────────────────────────
  sel?clk1:clk0   __┌─┐_┌─┐_┌─┐┌───┐____┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____
                              ▲▲ runt LOW, then a shortened HIGH: two bad edges
```

What we want instead:

```text
   clk_out:  clk0 pulses ... │ clk0 stopped (LOW) │ clk1 starts cleanly │ clk1 pulses ...
             1) turn clk0 OFF during a clk0 LOW phase
             2) only AFTER that, turn clk1 ON during a clk1 LOW phase   ("break before make")
```

🧠 **Think first:** each clock needs its own ICG-like gate, plus a rule that **one side may turn on only after the other side is off**. And `sel` is asynchronous to both clocks, so what do you need?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: the structure**

```text
              ┌──────────────── feedback: "the clk1 side is OFF" ─────────────┐
              │                                                               │
  ~sel ─►(AND)┴►[FF ↑clk0]─►[FF ↓clk0]── en0 ──►(AND)──┐                      │
          ▲                                clk0 ┘      ├─(OR)──► clk_out      │
          └─ ~en1                                      │                      │
   sel ─►(AND)─►[FF ↑clk1]─►[FF ↓clk1]── en1 ──►(AND)──┘                      │
          ▲                                clk1 ┘                             │
          └─ ~en0 ◄───────────────────────────────────────────────────────────┘
```

**Step 2: the code**

```systemverilog
module clk_mux (
  input  logic clk0, clk1, rst_n,
  input  logic sel,                  // 0 = clk0, 1 = clk1 (asynchronous)
  output logic clk_out
);
  logic en0_sync, en0;               // clk0 side
  logic en1_sync, en1;               // clk1 side

  // clk0 side: may be ON only if we want clk0 AND the clk1 side is already OFF
  always_ff @(posedge clk0 or negedge rst_n)
    if (!rst_n) en0_sync <= 1'b1;    // clk0 is selected after reset
    else        en0_sync <= ~sel & ~en1;
  always_ff @(negedge clk0 or negedge rst_n)   // enable changes only while clk0 is LOW
    if (!rst_n) en0 <= 1'b1;
    else        en0 <= en0_sync;

  // clk1 side: mirror image
  always_ff @(posedge clk1 or negedge rst_n)
    if (!rst_n) en1_sync <= 1'b0;
    else        en1_sync <= sel & ~en0;
  always_ff @(negedge clk1 or negedge rst_n)
    if (!rst_n) en1 <= 1'b0;
    else        en1 <= en1_sync;

  assign clk_out = (clk0 & en0) | (clk1 & en1);
endmodule
```

**Step 3: the waveform** (simulation, same `sel` change):

```text
  clk0            __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─
  clk1            __┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____┌────┐____
  sel             _____________┌──────────────────────────────────────────────────────────
  en0             ────────────────┐_______________________________________________________
  en1             ___________________________┌────────────────────────────────────────────
  clk_out         __┌─┐_┌─┐_┌─┐_┌─┐_______________┌────┐____┌────┐____┌────┐____┌────┐____
                                  ▲ clk0 off      ▲ en1 turns on only after en0 is off
                                    (at a clk0 falling edge)   (at a clk1 falling edge)
```

In a longer test with 6 random switches: **0 runt pulses**, and `en0`/`en1` were **never both 1**.

**Why each piece is there**

| Piece | Why |
|---|---|
| `& ~en1` / `& ~en0` cross-feedback | **Break before make**: a side may turn on only after the other is fully off, so two clocks are never ORed together. |
| Posedge flop (`en0_sync`) | `sel` and the other side's enable are **asynchronous** to this clock. The flop synchronizes them. Production designs use **2 flops** here to reduce metastability risk. |
| Negedge flop (`en0`) | The enable changes only while that clock is LOW, so `clk0 & en0` can't glitch (same idea as [CG3](#-cg3--latch-based-vs-negedge-flop-based-gating)). |
| Reset values `en0 = 1`, `en1 = 0` | Exactly one clock is running right after reset. |
| Gap with no clock | Normal. The block sees a few missing edges, never a short one. |

**🔁 Follow-ups**
- *"What if the clock you are switching **away** from has stopped (PLL died)?"* Its flops never clock, so `en0` never clears and the mux hangs. Real designs add a **clock-presence detector** or a forced switch under reset.
- *"How long does a switch take?"* About 2–3 cycles of the old clock plus 2–3 of the new one.

</details>

---

#### 🧩 CG7 — Auto clock-gate a unit after N idle cycles ⭐

🎯 **The question:** *"The FPU is used in bursts. Add logic so its clock turns off after 4 idle cycles and turns back on as soon as a new FPU operation arrives. There is one classic bug: avoid it."*

What is being asked (the behaviour we want):

```text
   req (FPU op)  ────────┐______________________________┌────┐______
   FPU clock     running  │ keeps running 4 idle cycles │ OFF ... │ ON again at once
                          └──── hysteresis: short gaps don't toggle the clock ────┘
```

🧠 **Think first:** you need an idle counter and an enable for an ICG. Ask yourself the key question: **which clock does the counter run on?**

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: the code**

```systemverilog
module auto_cg #(parameter int N = 4) (
  input  logic clk, rst_n,      // clk = FREE-RUNNING clock (never gated)
  input  logic req,             // a new operation for the unit
  output logic gclk             // gated clock for the unit
);
  logic [2:0] idle_cnt;
  logic       cg_en;

  always_ff @(posedge clk or negedge rst_n)      // runs on the UNGATED clock
    if (!rst_n)              idle_cnt <= '0;
    else if (req)            idle_cnt <= '0;      // busy: restart the count
    else if (idle_cnt != N)  idle_cnt <= idle_cnt + 1'b1;   // stop at N

  assign cg_en = req | (idle_cnt != N);           // on at once, off after N idle cycles

  icg u_icg (.clk, .en(cg_en), .te(1'b0), .gclk);
endmodule
```

**Step 2: the waveform** (simulation, N = 4):

```text
  clk          __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─
  req          ───────────────┐_______________________________________┌───────┐________________
  idle_cnt     0   0   0   0   1   2   3   4   4   4   4   4   4   4   0   0   1   2   3   4
  cg_en        ──────────────────────────────┐________________________┌──────────────────────┐_
  gclk         __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_________________________┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─
                                               ▲ 4 idle cycles → off    ▲ req → on at the next edge
```

**Why each line is written this way**

| Line | Why |
|---|---|
| Counter on the **free-running** `clk` | It must keep counting, and must **see the next `req`**, while the FPU clock is off. |
| `req` term in `cg_en` | Wake up in the **same cycle** the op arrives, so no operation is lost or delayed. |
| Counter **saturates** at N | An idle counter that keeps running would burn power, and if it wrapped it would turn the clock back on. |
| N cycles of hysteresis | Turning the clock tree on and off costs energy. Short gaps between ops are common, so don't react to them. |
| Uses the ICG from CG2 | Never `clk & cg_en` ([CG1](#-cg1--why-is-clk--en-not-a-clock-gate-)). |

**Step 3: the classic bug.** The "busy" flop is clocked by the gated clock it controls:

```systemverilog
module auto_cg_bug (input logic clk, rst_n, req, output logic gclk);
  logic busy_q;
  always_ff @(posedge gclk or negedge rst_n)     // ✘ clocked by its OWN gated clock
    if (!rst_n) busy_q <= 1'b1;
    else        busy_q <= req;
  icg u_icg (.clk, .en(busy_q), .te(1'b0), .gclk);
endmodule
```

```text
     ┌──────────────── gclk ◄──────────────┐
     ▼                                     │
   req ─►[busy_q FF]── en ──►[ICG]─────────┘    once gclk stops, busy_q can never change again
```

```text
  req          ───────────────┐_______________________________________┌───────┐________________
  busy_q (bug) ──────────────────┐_____________________________________________________________
  gclk (bug)   __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐___________________________________________________________
                                                                       ▲ new req: NOTHING happens
```

Simulation: on the new request the correct unit woke with 5 pulses; the buggy unit got **0** and stays asleep forever.

> 📌 **Rule:** the logic that decides to **wake** a clock must never run on **that** clock.

</details>

---

#### 🧩 CG8 — From an RTL enable to an ICG

🎯 **The question:** *"Here is a 32-bit config register written by software. Show how it becomes clock-gated. Which coding styles are NOT clock-gatable?"*

```text
   BEFORE: what you write                        AFTER: what synthesis builds
   wdata ─►[MUX]─►[32 FF]─► cfg_q                wdata ─────────────►[32 FF]─► cfg_q   (no mux)
   cfg_q ──┘  ▲      ▲                                                  ▲
            wr_en   clk: toggles EVERY cycle      clk ─►[ICG en=wr_en]─ cfg_clk: only on writes
```

🧠 **Think first:** what must be true about a register for its clock to be stopped safely when the enable is 0?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: write the RTL with a clean enable** (this is all you normally do):

```systemverilog
module cfg_reg (
  input  logic        clk, wr_en,
  input  logic [31:0] wdata,
  output logic [31:0] cfg_q
);
  always_ff @(posedge clk)
    if (wr_en) cfg_q <= wdata;     // no else → the register HOLDS when wr_en = 0
endmodule
```

**Step 2: what synthesis turns it into** (written out by hand to show the idea):

```systemverilog
module cfg_reg_gated (
  input  logic        clk, wr_en, scan_en,
  input  logic [31:0] wdata,
  output logic [31:0] cfg_q
);
  logic cfg_clk;
  icg u_icg (.clk, .en(wr_en), .te(scan_en), .gclk(cfg_clk));

  always_ff @(posedge cfg_clk)
    cfg_q <= wdata;                // no mux: the clock only arrives when wr_en = 1
endmodule
```

Simulation: 100 cycles with 5 writes. Both versions held **identical values**, but the 32 flops received **~100 clock pulses** in the first version and **5** in the gated one.

**Step 3: what is and is not clock-gatable**

| RTL | Gatable? | Why |
|---|:-:|---|
| `if (wr_en) q <= d;` | ✅ | When `wr_en = 0` the flop holds, so it doesn't need the clock. |
| `q <= wr_en ? d : q;` | ✅ | Same thing with an explicit hold. |
| `if (a) q <= d1; else if (b) q <= d2;` | ✅ | Enable = `a \| b`. |
| `if (wr_en) q <= d; else q <= '0;` | ❌ | When `wr_en = 0` the flop still **changes** (clears), so it needs the clock every cycle. |
| `cnt <= cnt + 1;` every cycle | ❌ | It changes every cycle: nothing to gate. |
| A 1- or 2-bit register | Usually ❌ | The ICG costs more than the muxes it removes. Tools use a minimum bank width (often 3–4 flops). |

**Why this matters:** your **coding style decides how much clock gating synthesis can find**. Write explicit enables, avoid needless `else` branches, and group flops that share an enable.

**🔁 Follow-up:** *"How do you know it was gated?"* Look at the synthesis clock-gating report (e.g. `report_clock_gating`): number of gated flops, and **why** each ungated bank was skipped ("no enable found", "bank too small").

</details>

---

#### 🧩 CG9 (optional) — Divide-by-2: generated clock or clock enable?

🎯 **The question:** *"A slow peripheral should run at half rate. Option (a): a divide-by-2 flop whose output is used as the clock. Option (b): an enable that is 1 every other cycle, plus an ICG. Which do you pick, and why?"*

```text
   (a) clk ─►[toggle FF]── clk_div2 ──► peripheral flops      ← a NEW clock, made by a flop
   (b) clk ─►[ICG, en = tick]── gclk_half ──► peripheral      ← the SAME clock, skipping every other edge
```

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: the enable version**

```systemverilog
module half_rate_en (
  input  logic clk, rst_n,
  output logic gclk_half, tick
);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) tick <= 1'b0;
    else        tick <= ~tick;            // 1, 0, 1, 0 ...

  icg u_icg (.clk, .en(tick), .te(1'b0), .gclk(gclk_half));
endmodule
```

**Step 2: compare the waveforms** (simulation):

```text
  clk           __┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─
  clk_div2 (a)  ___┌───┐___┌───┐___┌───┐___┌───┐___┌───┐    ← edges are LATE by the flop's clk→Q delay
  tick          __┌───┐___┌───┐___┌───┐___┌───┐___┌───┐_
  gclk_half (b) ______┌─┐_____┌─┐_____┌─┐_____┌─┐_____┌─    ← edges line up exactly with clk edges
```

Simulation: 101 `clk` edges → 51 `gclk_half` edges.

| | (a) Divided clock | (b) Enable + ICG ✅ |
|---|---|---|
| Clock relationship | A **new generated clock**, shifted by clk→Q and its own tree. Needs `create_generated_clock`. | The **same clock**. Edges are aligned. |
| Paths between fast and slow logic | Skewed clock-to-clock paths, hard to close | Normal paths (can be relaxed as **multicycle** paths) |
| Power | ≈ same | ≈ same |
| Even simpler | — | Skip the ICG and write `if (tick) q <= d;`: synthesis infers the ICG ([CG8](#-cg8--from-an-rtl-enable-to-an-icg)) |

**Why (b):** it saves the same power without creating a new clock domain. Rule of thumb: **use clock enables, not derived clocks, unless the frequency must really change (e.g. a different PLL)**.

</details>

---

### Part B — Power gating

> In a real chip, isolation cells, retention flops and power switches are **inserted by the tools from the UPF file**: you don't write them in RTL ([UPF guide](upf.md)). Interviewers still ask you to model them, because the model shows you understand what each one does. The **power controller FSM** ([PG3](#-pg3--the-power-controller-sequence-fsm-)) *is* real RTL that you write.

The example used in all four questions:

```text
     PD_TOP (always on)                               PD_CPU (can be switched off)
  ┌─────────────────────────────┐   VDD ──►[switch]──► VVDD
  │  PMU (power controller) ────┼── pwr_en ──┘  ▲ pwr_ack
  │     │ clk_en, save, restore ┼──────────────►│  normal flops     (lost when off)
  │     │ dom_rst_n             │               │  retention flops  (kept)
  │     └ iso_en ──┐            │               │
  │  ◄────────[ISO]◄────────────┼───────────────┤  outputs: req, stall_n, wdata
  └─────────────────────────────┘               └──────────────────────────────
```

#### 🧩 PG1 — Isolation cells and the clamp value ⭐

🎯 **The question:** *"PD_CPU drives three signals into the always-on bus: `req` (active-high request), `stall_n` (active-low: 0 stalls the bus) and `wdata[31:0]`. When PD_CPU is off, what must each signal be? Write the isolation cells."*

```text
   PD_CPU (OFF → its outputs float ≈ X)        PD_TOP (always on)
   req      ─────────────────────►[ISO ?]────► bus.req
   stall_n  ─────────────────────►[ISO ?]────► bus.stall_n
   wdata    ─────────────────────►[ISO ?]────► bus.wdata
                                     ▲ iso_en (from the PMU, always on)
```

🧠 **Think first:** for each signal, ask: *"which value means **nothing is happening** for the receiver?"*

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: pick the clamp value per signal**

| Signal | Clamp | Why this value |
|---|:-:|---|
| `req` (active-high) | **0** | 0 = "no request". A 1 would start a fake transaction. |
| `stall_n` (active-low) | **1** | 1 = "not stalling". A 0 would freeze the always-on bus. |
| `wdata` | **0** | Data is ignored when `req = 0`. 0 is the simplest. |

**Step 2: the two cells**

```systemverilog
// clamp to 0: an AND gate
module iso_clamp0 (input logic d, iso_en, output logic q);
  assign q = d & ~iso_en;          // iso_en = 1 → q = 0 whatever d is (even X)
endmodule

// clamp to 1: an OR gate
module iso_clamp1 (input logic d, iso_en, output logic q);
  assign q = d | iso_en;           // iso_en = 1 → q = 1 whatever d is (even X)
endmodule
```

Why they block X: `X & 0 = 0` and `X | 1 = 1` in both silicon and simulation. In the PG3 simulation, the normal flop went to `X` during OFF while the isolated output stayed **0**.

**Step 3: where the cell lives and who drives `iso_en`**

| Question | Answer | Why |
|---|---|---|
| Which supply powers the ISO cell? | The **always-on** supply (usually placed on the receiving side) | It must work while PD_CPU is off. |
| Who drives `iso_en`? | The PMU, in the **always-on** domain | A control signal from the domain being turned off would itself be X. |
| When is `iso_en` asserted? | **Before** power goes off, released **after** power and state are back | Otherwise X leaks out during the transition ([PG3](#-pg3--the-power-controller-sequence-fsm-)). |

**🔁 Follow-ups**
- *"Who inserts these cells?"* The tools, from `set_isolation ... -clamp_value 0/1` in UPF ([UPF §6](upf.md#6--isolation)).
- *"Can you hold the last value instead?"* Yes: **latch-based isolation** (clamp "latch"). Used when the receiver must keep seeing the last valid value. Costs a latch per bit.
- *"Do inputs **into** an OFF domain need isolation?"* No. The receiving gates are off anyway. But signals into a domain at a **different voltage** need level shifters.

</details>

---

#### 🧩 PG2 — Retention flop ⭐

🎯 **The question:** *"Model a flop that keeps its value while its domain is off, controlled by `save` and `restore`."*

```text
   ┌──────────────────── retention flop ──────────────────────┐
   │  d ──►[ main flop ]──┬──► q      main flop: SWITCHED supply (VVDD) → lost when OFF
   │         ▲    ▲       │
   │        clk restore   ▼ save
   │              └───[ shadow latch ]   shadow:    ALWAYS-ON supply (VDD) → survives
   └──────────────────────────────────────────────────────────┘
   run ──► SAVE (q → shadow) ──► power OFF (q = X, shadow keeps) ──► power ON ──► RESTORE (shadow → q)
```

🧠 **Think first:** two storage elements on two different supplies, and two control pulses to copy between them.

<details>
<summary>✅ Answer, step by step</summary>

```systemverilog
module ret_ff (
  input  logic clk, rst_n, d,
  input  logic save, restore,       // from the PMU (always-on)
  input  logic pwr_on,              // for the model only: domain power
  output logic q
);
  logic shadow;                                       // on the ALWAYS-ON supply

  always_ff @(posedge save)                           // 1) copy q → shadow
    shadow <= q;

  always_ff @(posedge clk or negedge rst_n or posedge restore)
    if      (restore) q <= shadow;                    // 2) copy shadow → q (wins over reset)
    else if (!rst_n)  q <= 1'b0;
    else              q <= d;

  always @(negedge pwr_on) q <= 1'bx;                 // MODEL ONLY: power off corrupts q
endmodule
```

Simulation (inside the PG3 test): the retained flop was **1** before sleep, **X** while OFF, and **1** again right after RESTORE.

**Why each line is written this way**

| Line | Why |
|---|---|
| Separate `save` pulse | Save happens once, at a known moment, **with the clock stopped**, so `q` is stable. |
| `restore` beats reset | During power-up the domain reset may be active. The saved value must win for retained flops. |
| `always @(negedge pwr_on) q <= 1'bx` | Only for this model. In a real flow, the **power-aware simulator** corrupts every flop in an OFF domain automatically, using the UPF ([UPF §11](upf.md#11--power-aware-simulation-what-happens-to-your-rtl)). |

**🔁 Follow-up:** *"Why not make every flop a retention flop?"* Each one is ~20–30 % bigger, the shadow latch **leaks** (it is always on), and `save`/`restore` need always-on routing to every flop. Retain only state that is expensive to rebuild (config registers, mode bits, PC); reset everything else.

</details>

---

#### 🧩 PG3 — The power controller (sequence) FSM ⭐

🎯 **The question:** *"Write the FSM that powers PD_CPU down on `sleep_req` and back up on `wake_req`. The power switches answer with `pwr_ack`. Outputs: `clk_en`, `iso_en`, `save`, `restore`, `pwr_en`."*

What the outputs must look like over time (this table **is** the question):

| Signal | RUN | STOP_CLK | ISOLATE | SAVE | SWITCH_OFF | OFF | SWITCH_ON | RESTORE | RELEASE_ISO | RUN |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `clk_en` | 1 | **0** | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **1** |
| `iso_en` | 0 | 0 | **1** | 1 | 1 | 1 | 1 | 1 | **0** | 0 |
| `save` | 0 | 0 | 0 | **1** | 0 | 0 | 0 | 0 | 0 | 0 |
| `pwr_en` | 1 | 1 | 1 | 1 | **0** | 0 | **1** | 1 | 1 | 1 |
| `restore` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **1** | 0 | 0 |

```text
   RUN ──sleep_req──► STOP_CLK ──► ISOLATE ──► SAVE ──► SWITCH_OFF ──(pwr_ack=0)──► OFF
    ▲                                                                               │ wake_req
    └── RELEASE_ISO ◄── RESTORE ◄──(pwr_ack=1)── SWITCH_ON ◄────────────────────────┘
```

🧠 **Think first:** one state per step of "C-I-S-O down, O-R-I-C up" ([§9.4](#94-power-down-and-power-up-sequence--frequently-asked)). Which states must **wait** for the switches?

<details>
<summary>✅ Answer, step by step</summary>

**Step 1: one state per step.** Each output is then a simple decode of the state. That is easy to review and easy to check against the table above.

**Step 2: the code**

```systemverilog
module pmu (
  input  logic clk, rst_n,                      // always-on clock and reset
  input  logic sleep_req, wake_req,
  input  logic pwr_ack,                         // from the power switches
  output logic clk_en, iso_en, save, restore, pwr_en,
  output logic dom_rst_n                        // reset for the domain's normal flops
);
  typedef enum logic [3:0] {RUN, STOP_CLK, ISOLATE, SAVE, SWITCH_OFF, OFF,
                            SWITCH_ON, RESTORE, RELEASE_ISO} state_t;
  state_t st;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) st <= RUN;
    else case (st)
      RUN:         if (sleep_req) st <= STOP_CLK;
      STOP_CLK:    st <= ISOLATE;
      ISOLATE:     st <= SAVE;
      SAVE:        st <= SWITCH_OFF;
      SWITCH_OFF:  if (!pwr_ack)  st <= OFF;        // wait until the switches are really off
      OFF:         if (wake_req)  st <= SWITCH_ON;
      SWITCH_ON:   if (pwr_ack)   st <= RESTORE;    // wait until VVDD is good
      RESTORE:     st <= RELEASE_ISO;
      RELEASE_ISO: st <= RUN;
      default:     st <= RUN;
    endcase

  assign clk_en    = (st == RUN);
  assign iso_en    = (st != RUN) && (st != STOP_CLK) && (st != RELEASE_ISO);
  assign save      = (st == SAVE);
  assign restore   = (st == RESTORE);
  assign pwr_en    = (st != SWITCH_OFF) && (st != OFF);
  assign dom_rst_n = (st != SWITCH_ON) && (st != RESTORE);   // reset non-retained flops on power-up
endmodule
```

**Step 3: why each output is decoded this way**

| Output | On in | Why |
|---|---|---|
| `clk_en` | RUN only | The clock stops **first** (nothing may change while isolating/saving) and starts **last**. |
| `iso_en` | ISOLATE … RESTORE | Covers the whole time the outputs could be X: before power-off until state is back. |
| `save` | SAVE | One clean pulse, with the clock already stopped. |
| `pwr_en` | everything except SWITCH_OFF, OFF | The switches are off only in those two states. |
| `restore` | RESTORE | Only after `pwr_ack` says VVDD is good. Restoring into an unpowered flop does nothing. |
| `dom_rst_n` | low in SWITCH_ON, RESTORE | Puts every **non-retained** flop in a known state (see Step 4). |

**Step 4: the bug simulation found.** The first version had **no `dom_rst_n`**. Non-retained flops woke up as **X**, and the moment isolation was released the X went straight into the always-on logic:

```text
  time  state        retained normal iso_out
   185  SWITCH_ON       x       x      0
   225  RESTORE         1       x      0
   235  RELEASE_ISO     1       x      x     ← FAIL: X escaped through isolation!
```

Adding the domain reset during power-up fixed it. **Lesson:** on power-up, every flop must be either **restored** or **reset** before isolation is released.

**Step 5: the final simulation trace** (the test's switch model raises `pwr_ack` 3 cycles after `pwr_en`):

```text
  time  state        retained normal iso_out
    55  STOP_CLK        1       1      1
    65  ISOLATE         1       1      0     ← clamped from here
    75  SAVE            1       1      0
    85  SWITCH_OFF      1       1      0
   125  OFF             x       x      0     ← power gone; the X is blocked by isolation
   185  SWITCH_ON       x       0      0     ← dom_rst_n puts the normal flop to 0
   225  RESTORE         1       0      0     ← retained value is back
   235  RELEASE_ISO     1       0      0     ← de-isolate: output is a real 0, not X
   245  RUN             1       1      1     ← clock on, the domain runs again
```

**🔁 Follow-ups**
- *"Are combinational outputs from state OK?"* For a review question, yes. In production, `iso_en`, `pwr_en` and the others are **registered**, because they drive huge nets and a decode glitch on `iso_en` could pass garbage.
- *"What if `wake_req` arrives during SWITCH_OFF?"* This FSM finishes powering down, then wakes. Aborting mid-sequence is possible but must still go through restore and de-isolate.
- *"What if `pwr_ack` never comes?"* Add a **timeout** and an error flag. Never hang silently.
- *"Which clock runs the PMU?"* An **always-on** clock, never the domain's gated clock (same rule as [CG7](#-cg7--auto-clock-gate-a-unit-after-n-idle-cycles-)).

</details>

---

#### 🧩 PG4 (optional) — Daisy-chained power switches with ack

🎯 **The question:** *"Turning all power switches on at once causes a big rush current. Model a 4-group switch chain that turns on one group per cycle, raises `pwr_ack` when the last group is on, and drops it when the last group is off."*

```text
   pwr_en ─►[group 0]─►[group 1]─►[group 2]─►[group 3]─► pwr_ack ─► PMU
   current:   ▂ ▂ ▂ ▂    (four small steps)     instead of   █  (one huge spike)
```

<details>
<summary>✅ Answer, step by step</summary>

```systemverilog
module pwr_switch_chain #(parameter int N = 4) (
  input  logic         clk, rst_n,
  input  logic         pwr_en,        // from the PMU
  output logic [N-1:0] sw_on,         // one bit per switch group
  output logic         pwr_ack        // to the PMU: the whole chain has followed pwr_en
);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) sw_on <= '1;                         // domain is powered after reset
    else        sw_on <= {sw_on[N-2:0], pwr_en};     // pass the request one group per cycle

  assign pwr_ack = sw_on[N-1];
endmodule
```

Simulation:

```text
  power off: sw_on = 1110 → 1100 → 1000 → 0000   ack drops when the LAST group is off
  power on : sw_on = 0001 → 0011 → 0111 → 1111   ack rises when the LAST group is on
```

**Why a shift register:** one line handles both directions, and `pwr_ack` changes only when the **whole** chain has followed `pwr_en`. That is exactly what the PMU waits for in SWITCH_OFF and SWITCH_ON ([PG3](#-pg3--the-power-controller-sequence-fsm-)).

**In real silicon** the chain is inside the switch cells: each cell buffers its enable to the next one, so the delay is analog, not one clock per group. Often a few **weak** switches turn on first (slow trickle charge), then the **strong** ones. In UPF this is `create_power_switch ... -ack_port` ([UPF §5](upf.md#5--power-switches)).

</details>

---

### Part C — Toggle reduction → moved to §10

> ⭐ The toggle-reduction coding questions now sit in [§10](#10--slides-2226-every-topic-and-every-question), right under the slide they belong to:
>
> | Question | Now under |
> |---|---|
> | [T1 — A multiplier that works for nothing](#-t1--a-multiplier-that-works-for-nothing-) | [10.5 Slide 26 — Other Alternatives](#105-slide-26--other-alternatives) |
> | [T2 — The flush that burns power](#-t2--the-flush-that-burns-power) | [10.3 Slide 24 — Reducing "Useless" toggling](#103-slide-24--reducing-useless-toggling-at-logic-level) |
> | [T4 — Register-file read-port gating](#-t4--register-file-read-port-gating) | [10.2.2 Slide 23, point 2](#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design) |
> | [T3 — Address counter on a long bus](#-t3--8-bit-address-counter-on-a-long-bus-), [T5 — Bus-invert encoding](#-t5-optional--bus-invert-encoding) | [10.7 Beyond the slides](#107-beyond-the-slides--how-a-real-cpu-reduces-toggling) |

---

## 13. 🧪 SystemVerilog "scripting" questions

> When an interviewer asks an RTL engineer to "write a quick script", they usually mean: **measure something in simulation**, or **do the power math**. Everything here is plain SystemVerilog that you drop into a testbench: **monitors** that count activity, **checkers** that catch wrong power sequences, and **functions** that compute power numbers.
>
> Every block below was run in Icarus Verilog (`-g2012`). The outputs shown are real.

| # | What it does | Connects to |
|---|---|---|
| [S1](#-s1--wasted-toggle-monitor) | Counts bit flips on a unit's inputs while its result is **not used** | ⭐ **Moved to [§10.1.6](#1016--questions-on-slide-22)**, under slide 22 (Method 2) |
| [S2](#-s2--pick-the-best-operating-point-opp) | Picks the **minimum-energy** voltage/frequency that meets a deadline | [§8](#8-️-dvfs-deep-dive) |
| [S3](#-s3--choose-the-idle-state) | Picks the **deepest idle state** that pays off | [§9.1](#91-the-ladder-of-idle-states-deeper--more-savings-slower-wake) |
| [S4](#-s4--clock-gate-efficiency-and-glitch-monitor) | Measures **% of cycles gated** and catches **clock glitches** | [CG1–CG2](#-cg1--why-is-clk--en-not-a-clock-gate-) |
| [S5](#-s5--power-sequence-checker) | Flags a **wrong power-down/up order** | [PG3](#-pg3--the-power-controller-sequence-fsm-) |

---

### 🧪 S2 — Pick the best operating point (OPP)

🎯 **The question:** *"Given a table of voltage/frequency points, write a function that returns the OPP with the lowest total energy that still finishes `cycles` of work before `deadline`."*

```text
   OPP   V      f        leakage          energy for the job = switching + leakage while running + idle until deadline
    0   0.60   0.8 GHz   0.10 A                        C·V²·cycles    + V·I_leak·t_run          + P_idle·(deadline − t_run)
    1   0.70   1.2 GHz   0.13 A
    2   0.80   1.6 GHz   0.17 A           too slow  → skip it
    3   0.90   2.0 GHz   0.22 A           fast enough → compute energy, keep the smallest
```

<details>
<summary>✅ Code and explanation</summary>

```systemverilog
module opp_picker;
  localparam int N_OPP = 4;
  real v_opp [N_OPP], f_opp [N_OPP], ileak_a [N_OPP];

  task automatic set_opp(input int i, input real v, f_ghz, ileak);
    v_opp[i] = v;  f_opp[i] = f_ghz;  ileak_a[i] = ileak;
  endtask

  initial begin
    //      #   volts  GHz   leakage (A)
    set_opp(0,  0.60,  0.8,  0.10);
    set_opp(1,  0.70,  1.2,  0.13);
    set_opp(2,  0.80,  1.6,  0.17);
    set_opp(3,  0.90,  2.0,  0.22);
  end

  // returns the index of the best OPP, or -1 if none meets the deadline
  function automatic int best_opp(input real cycles, deadline_s, ceff_f, p_idle_w);
    real e, e_best, t_run;
    best_opp = -1;
    for (int i = 0; i < N_OPP; i++) begin
      t_run = cycles / (f_opp[i] * 1e9);
      if (t_run <= deadline_s) begin                          // skip OPPs that are too slow
        e = cycles * ceff_f * v_opp[i] * v_opp[i]            // switching energy
          + v_opp[i] * ileak_a[i] * t_run                     // leakage while running
          + p_idle_w * (deadline_s - t_run);                  // idle until the deadline
        if (best_opp < 0 || e < e_best) begin best_opp = i; e_best = e; end
      end
    end
  endfunction
endmodule
```

**Output** (10⁹ cycles, C<sub>eff</sub> = 1 nF, idle power 10 mW):

```text
best OPP for 1e9 cycles in 1 s:   index 1     (0.70 V, 1.2 GHz: slowest one that fits)
best OPP for 1e9 cycles in 0.6 s: index 3     (only 2.0 GHz is fast enough)
```

Worked numbers for the 1 s case, so you can check the code by hand:

| OPP | t<sub>run</sub> | Switching C·V²·N | Leakage V·I·t | Idle | **Total** |
|:-:|--:|--:|--:|--:|--:|
| 0 | 1.25 s | — | — | — | too slow |
| 1 | 0.833 s | 0.490 J | 0.076 J | 0.002 J | **0.568 J** ✅ |
| 2 | 0.625 s | 0.640 J | 0.085 J | 0.004 J | 0.729 J |
| 3 | 0.500 s | 0.810 J | 0.099 J | 0.005 J | 0.914 J |

**Why it's written this way**

| Choice | Why |
|---|---|
| Three energy terms | Running fast and then idling is **not** free: you still pay idle power. Leakage while running also matters at high V. This is the "race to idle vs. run slow" trade-off. |
| `if (t_run <= deadline_s)` | Too-slow OPPs are skipped (written as `if` rather than `continue`, which some simulators don't support). |
| Table filled by a task | Array literals `'{...}` aren't supported everywhere. A small `set_opp` task works in every simulator and reads like a table. |

</details>

---

### 🧪 S3 — Choose the idle state

🎯 **The question:** *"The core will be idle for `t_idle`. Each idle state has a power, an enter+exit energy cost and a wake latency. Return the state with the lowest energy that wakes fast enough."*

```text
   state       power    enter+exit cost   wake latency      energy(t_idle) = power × t_idle + cost
   WFI         30 mW    0 µJ              0.05 µs           ← best for very short idles
   RETENTION    5 mW    1 µJ              10 µs
   POWER_OFF  0.2 mW    6 µJ              80 µs             ← best for long idles, slow to wake
```

<details>
<summary>✅ Code and explanation</summary>

```systemverilog
module idle_picker;
  localparam int N_ST = 3;
  string name [N_ST];
  real   p_mw [N_ST], e_uj [N_ST], lat_us [N_ST];

  task automatic set_state(input int i, input string n, input real p, e, lat);
    name[i] = n;  p_mw[i] = p;  e_uj[i] = e;  lat_us[i] = lat;
  endtask

  initial begin
    //        #  name         power(mW)  enter+exit(uJ)  wake latency(us)
    set_state(0, "WFI",        30.0,      0.0,            0.05);
    set_state(1, "RETENTION",   5.0,      1.0,           10.0 );
    set_state(2, "POWER_OFF",   0.2,      6.0,           80.0 );
  end

  function automatic string pick(input real t_idle_us, lat_limit_us);
    real e, e_best; int best = -1;
    for (int i = 0; i < N_ST; i++) begin
      if (lat_us[i] <= lat_limit_us && lat_us[i] <= t_idle_us) begin   // wakes fast enough
        e = p_mw[i] * t_idle_us * 1e-3 + e_uj[i];      // mW × µs = nJ → ×1e-3 = µJ
        if (best < 0 || e < e_best) begin best = i; e_best = e; end
      end
    end
    if (best < 0) return "RUN";        // nothing fits: stay awake
    return name[best];
  endfunction
endmodule
```

**Output**

```text
idle 5 us -> WFI | 500 us -> RETENTION | 5000 us -> POWER_OFF | 5000 us with 20 us latency limit -> RETENTION
```

| Idle time | WFI | RETENTION | POWER_OFF | Pick |
|--:|--:|--:|--:|---|
| 5 µs | 0.15 µJ | wakes too slowly | wakes too slowly | **WFI** |
| 500 µs | 15 µJ | **3.5 µJ** | 6.1 µJ | **RETENTION** |
| 5000 µs | 150 µJ | 26 µJ | **7 µJ** | **POWER_OFF** |
| 5000 µs, latency ≤ 20 µs | 150 µJ | **26 µJ** | not allowed | **RETENTION** |

**Why it's written this way:** this is the break-even rule from [§9.1](#91-the-ladder-of-idle-states-deeper--more-savings-slower-wake) as code. A deep state wins only when the idle time is long enough to pay back its entry and exit cost, **and** its wake latency is acceptable (an interrupt deadline, an audio buffer…).

</details>

---

### 🧪 S4 — Clock-gate efficiency and glitch monitor

🎯 **The question:** *"Write a monitor for a clock gate that reports (1) the % of cycles the clock was gated off and (2) any glitches on the gated clock."*

```text
   clk    _┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_┌─┐_
   en     ─────┐___________┌──────    gated off 3 of 6 cycles → efficiency 50 %
   gclk   _┌─┐_┌─┐_________┌─┐_┌─┐_   any HIGH pulse shorter than MIN_HIGH → GLITCH
```

<details>
<summary>✅ Code and explanation</summary>

```systemverilog
module cg_monitor #(parameter string NAME = "icg", parameter realtime MIN_HIGH = 4) (
  input logic clk, en, gclk
);
  longint  total = 0, gated = 0;
  int      glitches = 0;
  realtime t_rise;

  always @(posedge clk)  begin total++; if (!en) gated++; end      // efficiency
  always @(posedge gclk) t_rise = $realtime;                       // pulse start
  always @(negedge gclk)
    if ($realtime - t_rise < MIN_HIGH) begin                       // pulse too short?
      glitches++;
      $display("[%s] GLITCH: gclk high for only %0t", NAME, $realtime - t_rise);
    end

  final $display("[%s] clock gated off %0.1f%% of cycles, glitches=%0d",
                 NAME, 100.0 * gated / total, glitches);
endmodule
```

**Output** (period 10, so a correct high pulse is 5; `en` deliberately changed while `clk` was high):

```text
[core_icg] clock gated off 66.3% of cycles, glitches=0      ← proper latch-based ICG
[bad_and]  clock gated off 66.3% of cycles, glitches=203    ← assign gclk = clk & en
```

**Why both numbers:**
- **Efficiency** tells you whether an ICG is worth keeping. An ICG whose enable is almost always 1 costs area and power and saves nothing.
- **Glitch count** catches someone building a clock gate from plain logic ([CG1](#-cg1--why-is-clk--en-not-a-clock-gate-)), which normal functional tests often miss.

</details>

---

### 🧪 S5 — Power-sequence checker

🎯 **The question:** *"Write a checker that flags a wrong power-down or power-up order from the PMU."*

The rules it must check (from [§9.4](#94-power-down-and-power-up-sequence--frequently-asked)):

| Rule | Bad situation it catches |
|---|---|
| Save only with the clock stopped | `save && clk_en` |
| Never power off without isolation | `!pwr_en && !iso_en` |
| Never run the clock while isolated | `clk_en && iso_en` |
| Restore only after power is good | `restore && !pwr_ack` |

<details>
<summary>✅ Code and explanation</summary>

```systemverilog
module pwr_seq_checker (
  input logic clk,                                   // always-on clock
  input logic clk_en, iso_en, save, restore, pwr_en, pwr_ack
);
  int errors = 0;

  always @(posedge clk) begin
    if (save && clk_en)      begin errors++; $display("SEQ ERROR @%0t: save while clock running", $time); end
    if (!pwr_en && !iso_en)  begin errors++; $display("SEQ ERROR @%0t: power off but NOT isolated", $time); end
    if (clk_en && iso_en)    begin errors++; $display("SEQ ERROR @%0t: clock on while still isolated", $time); end
    if (restore && !pwr_ack) begin errors++; $display("SEQ ERROR @%0t: restore before power is good", $time); end
  end

  final $display("power-sequence checker: %0d errors", errors);
endmodule
```

**Output.** Connected to the correct PMU from [PG3](#-pg3--the-power-controller-sequence-fsm-), it reports 0 errors. Connected to a deliberately wrong sequence that switches power off **without isolating first**:

```text
SEQ ERROR @4035: power off but NOT isolated
SEQ ERROR @4045: power off but NOT isolated
power-sequence checker: 2 errors
```

**The same rules as SVA assertions** (what you'd write in a real project; needs a simulator with SVA support such as VCS, Xcelium or Questa, so not Icarus):

```systemverilog
a_save_clk_off : assert property (@(posedge clk) save     |-> !clk_en);
a_iso_before_off: assert property (@(posedge clk) !pwr_en |-> iso_en);
a_no_clk_iso   : assert property (@(posedge clk) iso_en   |-> !clk_en);
a_restore_pwr  : assert property (@(posedge clk) restore  |-> pwr_ack);
```

**Why a checker at all:** a wrong order often still "works" in a normal RTL simulation, because nothing is really powered off there. The checker (or a power-aware simulation with UPF, [UPF §11](upf.md#11--power-aware-simulation-what-happens-to-your-rtl)) is what catches it before silicon.

</details>

---

## 14. ⚡ Rapid-fire round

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
| Why not power-gate every unit? | Wake latency, rush current, area, isolation/retention cost, break-even time |
| Energy-optimal V vs EDP-optimal V? | Energy min ≈ near V<sub>t</sub>. EDP optimum is higher (~0.6–0.8 V). |

---

[⬅ Study index](README.md) · [UPF guide ➡](upf.md) · [Timing guide ➡](timing.md)
