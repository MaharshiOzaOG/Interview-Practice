# 09 · Power-Performance Trade-offs in an OOO Core: Width, IQ, ROB

> **Data:** my ECE 563 Project 3 simulator (OOO superscalar, perfect caches and branch prediction). It matches all 8 validation runs.
> Swept **1,448 configs**: WIDTH 1–8 × IQ 4–256 × ROB 16–512, on the gcc and perl traces (10k instructions each). Scripts and raw CSV are in [`ppa/`](ppa/).
> Caches will be added in a later note.

[← 08](08_Cache_Performance_AAT.md) · [Index](README.md)

| Marker | Means |
|---|---|
| ❓ **Why?** (green) | question + answer |
| 🛑 **Takeaway** (purple) | the point to remember |

**The machine** (from the spec): 9 stages FE→DE→RN→RR→DI→IS→EX→WB→RT, each WIDTH wide. WIDTH universal FUs. Latency: type 0 = 1 cycle, type 1 = 2, type 2 = 5. A bundle moves only if the **whole** bundle fits in the next stage, IQ or ROB.

---

## 1 · Performance: IQ size (ROB = 512, so the ROB is never the limit)

![](img/ppa/g01_ipc_vs_iq.png)

Dotted line = peak IPC (= WIDTH). Bold lines = the widths from the report.

**Minimum IQ_SIZE within 5 % of IQ = 256 (from the report sweep 8…256):**

| WIDTH | gcc | perl |
|---|---|---|
| 1 | 8 | 8 |
| 2 | 16 | 32 |
| 4 | 32 | 64 |
| 8 | **128*** | 128 |

\* The report says 64, but gcc W8 at IQ 64 = 7.34 vs 7.73 → **94.9 %**, just outside 5 %. Strictly it's 128; 64 is a reasonable engineering pick.

> [!TIP]
> **❓ Why does a wider machine need a bigger IQ?**
> To fill W lanes each cycle you need W **ready** instructions. Most instructions depend on recent ones, so the scheduler has to look **farther ahead** to find W independent ones. Roughly, IQ ∝ WIDTH: the optimum doubles every time the width doubles.

> [!TIP]
> **❓ Why does perl need a bigger IQ than gcc?** (the report's answer "c": both reasons)
> Measured from the traces (graph below):
> - perl has **more 5-cycle ops**: 24.9 % vs 19.3 %. Long-latency instructions sit in the IQ longer.
> - perl has **fewer far-away dependences**: 8 % of operands come from 65+ instructions back, vs 14 % for gcc. So its **dataflow-limit IPC** is much lower at every window size (64-instr window: 5.5 vs 7.7).

![](img/ppa/g06_trace_ilp.png)

📍 Left: IPC with infinite width but a limited window. This is the ILP that **exists** in the program. At window 64, perl only has 5.5 to give, so an 8-wide core needs a bigger window to get close to 8.

---

## 2 · The dispatch cliff: tiny IQ + wide machine

![](img/ppa/g05_dispatch_cliff.png)

| gcc, ROB 512 | IQ 8 | IQ 12 | IQ 16 |
|---|---|---|---|
| W4 | 2.28 | 3.06 | 3.43 |
| **W8** | **1.33** | 2.73 | 3.78 |

> [!TIP]
> **❓ Why is W8/IQ8 *slower* than W4/IQ8?**
> Spec rule: Dispatch moves a bundle only if **all W** instructions fit in the IQ. With IQ = 8 and W = 8 the IQ must be **completely empty** before anything dispatches. So the machine alternates "drain the IQ" and "refill it": basically no overlap.
> **Rule of thumb: IQ ≥ 2 × WIDTH** (the dashed lines), or the bundle-fit rule throttles you.

---

## 3 · Performance: ROB size (IQ = optimized per width)

![](img/ppa/g02_ipc_vs_rob.png)

| ROB → | 64 | 128 | 256 | 512 |
|---|---|---|---|---|
| gcc W4 | 3.43 | **3.87** | 3.87 | 3.87 |
| gcc W8 | – | 6.18 | **7.63** | 7.73 |
| perl W8 | – | 5.36 | 7.05 | **7.44** |

> [!TIP]
> **❓ How big must the ROB be? (Little's law)**
> In-flight instructions = throughput × time in flight → **ROB ≥ IPC × (cycles from Rename to Retire)**.
> Rename→Retire is ~7 cycles minimum, plus IQ waiting, plus up to 5 cycles of execution, plus waiting at the head behind a slow older instruction: about 25–35 cycles here.
> - W4: 3.9 × ~30 ≈ 120 → the knee at **128** ✅
> - W8: 7.7 × ~30 ≈ 230 → the knee at **256** ✅
> The ROB must also be **several times the IQ**: it holds everything that's waiting *plus* everything finished but not yet retired.

### The whole IQ × ROB space at once

![](img/ppa/g03_heatmap_iq_rob.png)

📍 The bright region (near peak) is a band along the **upper right**. Making only the IQ or only the ROB big doesn't help. You're limited by whichever one is too small.

### Scroll through every width (animated: one frame per width, IPC/WIDTH in %)

| gcc | perl |
|---|---|
| ![](img/ppa/g04_anim_util_gcc.gif) | ![](img/ppa/g04_anim_util_perl.gif) |

> Static version with all widths stacked, for scrolling: [g04_scroll_util_all_widths.png](img/ppa/g04_scroll_util_all_widths.png)

📍 As WIDTH grows, the green (≥ 90 % utilization) region **shrinks toward the top-right corner**: every extra lane costs more IQ/ROB to feed.

---

## 4 · Power: a first-order model

> [!IMPORTANT]
> ⚠ **Modeled, not measured.** The simulator gives only cycles. Power is a **relative** model built on standard scaling rules, and only the shapes and ratios are meaningful. Coefficients are in [`ppa/analyze.py`](ppa/analyze.py), calibrated so the baseline (W4/IQ32/ROB128) breakdown looks like published cores.

| Structure | Energy per instruction scales with | Why |
|---|---|---|
| ROB (RAM) | entries × (1 + 3W/4) | 2W read + W write ports make every cell, and so every wire, longer |
| IQ wakeup (CAM) | **2 × IQ × tag bits** × (1 + W/4) | every result is compared against both sources of **every** entry |
| IQ write/select | IQ × (1 + W/4) | |
| Rename (RMT) | 67 regs × (1 + 3W/4) | 2W read + W write ports |
| Bypass | W × (W+1) | W buses, each spanning W lanes, into (W+1):1 muxes |
| Leakage | area ∝ entries × (ports)² | area grows with the **square** of the port count |
| Fetch/decode/FUs | constant per instruction | |

Power = Σ(energy/instr) × IPC + leakage. Baseline breakdown: fixed 33 % · ROB 19 % · IQ 15 % · leakage 19 % · bypass 9 % · rename 5 %.

![](img/ppa/g07_power_breakdown.png)

| Config (gcc) | IPC | Power (rel.) | IPC / Power |
|---|---|---|---|
| W4 / IQ32 / ROB128 | 3.87 | 1.00 | 3.9 |
| W8 / IQ64 / ROB256 | 7.34 | 4.3 | 1.7 |
| W8 / IQ256 / ROB512 | 7.73 | 9.9 | 0.8 |

> [!IMPORTANT]
> 🛑 **Takeaway: width is the expensive knob.**
> Going 4 → 8 wide gives **1.9× IPC** for **~4× power**. Ports grow with W, and port area grows with W², so the ROB, RMT and bypass all blow up together. Then going IQ 64 → 256 / ROB 256 → 512 buys **+5 % IPC** for **~2.3× power**.

---

## 5 · Putting it together: Pareto frontier

![](img/ppa/g08_pareto.png)

Each dot = one simulated config. The black line = configs where **nothing else is both faster and cheaper**. Everything below the line is wasted design.

**Best config by metric** (whole sweep):

| Goal | gcc | perl |
|---|---|---|
| Max IPC | W8 / IQ128 / ROB384 (7.73) | W8 / IQ256 / ROB512 (7.55) |
| Perf/W (battery) | W2 / IQ8 / ROB32 | W2 / IQ8 / ROB24 |
| **EDP** (balanced) | **W5 / IQ24 / ROB96** (4.36) | **W4 / IQ32 / ROB96** (3.59) |
| ED²P (performance-leaning) | W8 / IQ64 / ROB192 (7.17) | W8 / IQ64 / ROB256 (6.72) |

![](img/ppa/g09_perf_per_watt_edp.png)

> [!TIP]
> **❓ Why do different metrics pick different machines?**
> - **Perf/W** ignores speed, so the smallest working core wins.
> - **EDP** (energy × time) weights them equally → a mid-size **4–5 wide** core, which is where most real big cores sit.
> - **ED²P** weights speed more → 8-wide, but with a **modest IQ (64) and ROB (192–256)**, never the max sizes.
> On the Pareto frontier, the jump from ED²P's choice to max IPC costs **~1.7× power for ~8 % IPC**.

---

## 6 · If the IQ sets the clock

![](img/ppa/g10_ipc_times_freq.png)

Wakeup + select is a classic critical loop: its delay grows with IQ size × width. Assume clock period ∝ 1 + 0.0009·IQ·(1 + W/2) + 0.03·log₂IQ *(illustrative)*. Then **performance = IPC × frequency**, and it peaks at a **smaller IQ** than IPC alone suggests:

| | best IQ for IPC | best IQ for IPC × f |
|---|---|---|
| gcc W8 | 128 | **64** |
| perl W8 | 128 | **64** |
| gcc W6 | 64 | **32** |

> [!IMPORTANT]
> 🛑 **Takeaway:** "within 5 % of max IPC" (the project's metric) still **over-sizes** the IQ once power or frequency counts. That's why real cores split the scheduler into clusters or reservation stations per FU type, or pipeline wakeup/select.

---

## 7 · Simulator note: the Retire → RegRead hazard (from the professor's forum answer)

There's one vulnerable cycle: the producer **retires** at the same moment its consumer is in **RegRead**, reading the producer's ROB ready bit.

| ROB pop implementation | Consumer reads… | Need a Retire→RegRead bypass? |
|---|---|---|
| Entry literally deleted (e.g. a container `pop`) | nothing / garbage | **yes** |
| Head pointer++ **and** fields cleared | ready = 0 ✗ | **yes** |
| **Head pointer++ only** (like hardware) | ready = 1 ✅ (the entry is overwritten only at the next clock edge) | **no** |

If the bypass is missing, the symptom is a **deadlock** (consumer waits forever) or a **false dependence** on whatever younger instruction reuses that ROB tag.
**"Less is more":** don't clear the fields at retire. It's correct, matches hardware, and costs no extra writes, so it's also lower power.

---

## 30-second recap

| Knob | Performance | Cost | Sweet spot here |
|---|---|---|---|
| WIDTH | up to ~W, with diminishing utilization | ports ∝ W → area ∝ W², bypass ∝ W² | 4–5 (EDP), 8 only if speed is everything |
| IQ | must grow ∝ W; **≥ 2W** or you hit the dispatch cliff | CAM wakeup ∝ IQ × W; sets the clock | ≈ 6–8 × W |
| ROB | Little's law: ≥ IPC × time in flight | RAM ∝ entries × ports | ≈ 25–30 × W |
