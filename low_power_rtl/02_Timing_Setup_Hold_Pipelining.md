# 02 · Timing: setup, hold, critical path, pipelining

[← 01](01_Logic_Basics_FF_Latch_Reset.md) · [Index](README.md) · [03 →](03_CDC_Basics.md)

---

## 1 · The one picture

```
     launch flop                                 capture flop
   ┌──────────┐     ┌──────────────────┐      ┌──────────┐
 ──┤D  FF1   Q├────►│ combinational    ├─────►┤D  FF2   Q├──
   │    ▲     │     │ logic (delay)    │      │    ▲     │
   └────┼─────┘     └──────────────────┘      └────┼─────┘
        │                                          │
 clk ───┴──────────────────────────────────────────┘
```
At clock edge **N**, FF1 launches new data. It must travel through the logic and arrive at FF2 **before edge N+1** (setup), but it must **not** arrive so fast that it disturbs what FF2 is capturing **at edge N** (hold).

| Term | Meaning | Typical (made-up) number |
|---|---|---|
| **T<sub>cq</sub>** | clock edge → Q changes | 50 ps |
| **T<sub>logic</sub>** | delay through the cloud (max and min) | 100–700 ps |
| **T<sub>setup</sub>** | D must be stable this long **before** the edge | 40 ps |
| **T<sub>hold</sub>** | D must stay stable this long **after** the edge | 30 ps |

---

## 2 · Setup check (am I fast enough?)

```
   T_clk  ≥  T_cq + T_logic(max) + T_setup
```
**Example.** T<sub>cq</sub> = 50, T<sub>logic,max</sub> = 700, T<sub>setup</sub> = 40 → need T<sub>clk</sub> ≥ 790 ps → **f<sub>max</sub> ≈ 1.27 GHz**.

**Slack** = required time − arrival time.
At 1 GHz (1000 ps): slack = 1000 − (50 + 700 + 40) = **+210 ps** ✅ (positive = met).
At 1.5 GHz (667 ps): slack = 667 − 790 = **−123 ps** ❌ (negative = violated).

The path with the worst (most negative) slack is the **critical path**. It sets the max frequency.

## 3 · Hold check (am I too fast?)

```
   T_cq + T_logic(min)  ≥  T_hold
```
Notice: **no T<sub>clk</sub> in the hold equation.**

> [!TIP]
> **❓ Why can't you fix a hold violation by slowing the clock?**
> Hold compares the launch and capture at the **same** clock edge. New data from FF1 races into FF2 while FF2 is still capturing the old data. The clock period doesn't appear anywhere in that race. You fix hold by **adding delay** (buffers) on the short path.

> [!IMPORTANT]
> 🛑 **STOP 1.**
> - **Setup violation** → the chip works at a lower frequency. Fix with less logic, pipelining, or faster cells.
> - **Hold violation** → the chip is broken at **any** frequency. Fix by adding delay on the short path.

---

## 4 · Clock skew (the clock doesn't arrive everywhere at once)

Let **skew = arrival at capture flop − arrival at launch flop**.

```
   Setup:  T_clk + skew  ≥  T_cq + T_logic(max) + T_setup     (positive skew HELPS setup)
   Hold:   T_cq + T_logic(min)  ≥  T_hold + skew               (positive skew HURTS hold)
```
**Example.** The capture clock arrives 30 ps late (skew = +30). Setup gets 30 ps extra. But hold now needs T<sub>cq</sub> + T<sub>logic,min</sub> ≥ 30 + 30 = 60 ps. A path with 50 ps would now **fail** hold.

> [!NOTE]
> 🔋 **Power link.** A **clock-gating cell (ICG)** sits in the clock path, so the clock behind it arrives a bit later than an ungated clock: that's skew. This is why the ICG enable has its own setup check, and why physical design places ICGs carefully. You'll see this again in Part C.

---

## 5 · Fixing setup: pipelining

**Easy example:** `y = a + b + c + d`, each adder = 300 ps, T<sub>cq</sub> + T<sub>setup</sub> = 100 ps.

```
 1-STAGE                                      2-STAGE (pipelined)
 a,b ─(+)─┐                                   a,b ─(+)─► [reg] ─┐
          (+)─► [reg y]                                         (+)─► [reg y]
 c,d ─(+)─┘                                   c,d ─(+)─► [reg] ─┘

 path = 2 adders = 600 + 100 = 700 ps         path = 1 adder = 300 + 100 = 400 ps
 f_max ≈ 1.43 GHz,  latency 1                 f_max = 2.5 GHz,  latency 2
 throughput: 1 result / clock                 throughput: still 1 result / clock
```

| | Gets better | Gets worse |
|---|---|---|
| Pipelining | max frequency, and throughput per second | **latency** (cycles), **more flops**, which means more area and **more clock power** |

> [!TIP]
> **❓ If pipelining is so good, why not 50 stages?**
> 1. Each stage adds T<sub>cq</sub> + T<sub>setup</sub> overhead that doesn't shrink, so the gains get smaller.
> 2. More flops means more clock load and more **power**.
> 3. In a CPU, a deeper pipeline means a bigger **branch-mispredict penalty** (more stages to flush).
> This is a classic **performance vs power trade-off**.

**Valid bit along the pipe.** Real pipelines carry a `valid` bit with the data, so the output knows which results are real. The valid flops need reset; the data flops don't (note 01, section 5.3).

🧪 **Practice:** [`practice/A04_pipeline_adder.sv`](practice/A04_pipeline_adder.sv): 1-stage vs 2-stage, with a valid pipeline.
Variations inside: a 3rd stage, **update data only when valid** (data gating, a power trick), and a stall input.

### Other setup fixes (one line each)
- **Retiming:** move existing flops across logic to balance stages.
- **Restructure logic:** e.g. a tree instead of a chain (`(a+b)+(c+d)` instead of `((a+b)+c)+d`).
- **Faster cells:** bigger drive or **low-Vt** cells. 🔋 Low-Vt cells are faster but **leak much more**. See below.

---

## 6 · Timing ↔ power: the connection you must be able to explain

| Knob | Effect on speed | Effect on power |
|---|---|---|
| Lower supply **V** | gates get **slower** (less slack) | dynamic power ∝ V², a big saving |
| Lower frequency **f** | more time per cycle | dynamic power ∝ f |
| **Low-Vt** cell | faster | **high leakage** |
| **High-Vt** cell | slower | low leakage |
| More pipeline flops | higher f<sub>max</sub> | more clock power + area |

So: **paths with a lot of positive slack can use slow, low-leakage cells, or a lower voltage.** Only the critical paths need fast, leaky cells. Tools do this automatically (multi-Vt optimization). The same idea is behind **DVFS** (lower V and f together when full speed isn't needed), covered in Part C.

---

## 7 · What happens when setup/hold is violated? Metastability

If D changes right inside the setup/hold window, the flop may not settle to a clean 0 or 1. It can sit **in between** for a while, then fall to 0 or 1 at random. This is **metastability**.

- In a **single clock domain**, static timing analysis guarantees this never happens. That's the whole point of the setup/hold checks.
- When a signal comes from a **different, unrelated clock**, you **can't** guarantee it, because the data can change at any time relative to your clock. → **Clock domain crossing (CDC)**, next note.

---

## ✅ Self-test

<details><summary>1. T<sub>cq</sub>=60, T<sub>logic,max</sub>=500, T<sub>setup</sub>=40 ps. Max frequency?</summary>
T<sub>clk</sub> ≥ 600 ps → f<sub>max</sub> ≈ 1.67 GHz.
</details>

<details><summary>2. Same path at 2 GHz: slack?</summary>
500 − 600 = −100 ps → violated.
</details>

<details><summary>3. T<sub>cq</sub>=40, T<sub>logic,min</sub>=10, T<sub>hold</sub>=30, skew=+25. Hold met?</summary>
Need 40 + 10 = 50 ≥ 30 + 25 = 55 → <b>No</b>, it fails by 5 ps. Add a ≥5 ps buffer on the path.
</details>

<details><summary>4. The chip fails hold on silicon. Will lowering the frequency help?</summary>
No. Hold doesn't depend on T<sub>clk</sub>.
</details>

<details><summary>5. A path has +300 ps slack. What would a power-aware tool do with it?</summary>
Swap its cells to high-Vt (lower leakage) or smaller sizes (less capacitance) while slack stays ≥ 0.
</details>

<details><summary>6. You add one pipeline stage. What changes in latency, throughput, f<sub>max</sub> and power?</summary>
Latency +1 cycle, throughput the same per clock, f<sub>max</sub> higher, and power higher (more flops and clock load).
</details>

<details><summary>7. Why does a clock-gating cell matter for timing?</summary>
It adds delay in the clock path (skew) and its enable signal has its own setup requirement to the ICG's latch.
</details>
