# 04 · Where power comes from: dynamic, short-circuit, leakage

[← 03](03_CDC_Basics.md) · [Index](README.md) · [05 →](05_Power_Aware_RTL_Coding.md)

| Marker | Means |
|---|---|
| ❓ **Why?** | interview question + answer |
| 🛑 **STOP** | key point |
| 🔋 **Power link** | where this is used later |
| 🧪 **Practice** | RTL file to try |

---

## 1 · Why a CPU team cares

- **Battery life** (phones, laptops): energy used per task.
- **Heat / thermal limits:** if the chip gets too hot, it must slow down (throttle), so power directly limits **performance**.
- **Power delivery:** a big current step can make the supply voltage dip (IR drop / di/dt), and the chip can fail timing.

So in a modern CPU, **performance is limited by power.** That's why there are dedicated low-power RTL engineers.

---

## 2 · The CMOS inverter: where the energy goes

```
          VDD
           │
        ┌──┴──┐
  in ──►│PMOS │  (on when in = 0)
        └──┬──┘
           ├──────► out ──┬── C_load  (wire + gates it drives)
        ┌──┴──┐           │
  in ──►│NMOS │           ⏚
        └──┬──┘
           ⏚   (on when in = 1)
```

1. **out 0 → 1:** PMOS charges C<sub>load</sub> from VDD. The supply gives **C·V²** of energy: half is stored in the capacitor, half is burned as heat in the PMOS.
2. **out 1 → 0:** NMOS discharges C<sub>load</sub> to ground. The stored **½·C·V²** is burned in the NMOS.

→ Every full 0→1→0 cycle of a node costs **C·V²**.

There are **three** kinds of power in CMOS:

| Type | Cause | When it happens |
|---|---|---|
| **Dynamic (switching)** | charging/discharging capacitance | only when signals **toggle** |
| **Short-circuit** | PMOS and NMOS both partly on during a slow input transition | only when signals **toggle** |
| **Leakage (static)** | transistors are never perfectly off, so a small current always flows | **always**, while powered, even with the clock stopped |

---

## 3 · Dynamic power: the most important equation in this whole topic

```
   P_dynamic = α · C · V² · f
```

| Symbol | Meaning | Who controls it |
|---|---|---|
| **α** | activity factor: fraction of clock cycles in which a node makes a 0→1 transition | **RTL designer** (gating, encoding, avoiding useless work) |
| **C** | switched capacitance (gates + wires) | design size, number of flops, physical design |
| **V** | supply voltage | architecture / power management (DVFS, voltage domains) |
| **f** | clock frequency | architecture / power management |

**α examples:**
- A **clock** rises once every cycle → **α = 1** (the highest possible).
- A typical data bit → α ≈ 0.1–0.2.
- A gated / idle bit → α = 0.

### Worked example
A block has data capacitance C = 1 nF with α = 0.1, and a clock network C<sub>clk</sub> = 0.2 nF. V = 0.8 V, f = 2 GHz.
```
 data : 0.1 × 1e-9   × 0.8² × 2e9 = 0.128 W
 clock: 1.0 × 0.2e-9 × 0.8² × 2e9 = 0.256 W   ← 5× less capacitance, but 2× the power!
```

> [!IMPORTANT]
> 🛑 **STOP 1: the clock is the biggest single consumer.**
> The clock toggles every cycle (α = 1), drives every flop, and has a huge buffer tree. The clock network is often **30–40%+ of dynamic power**. Stopping the clock where it isn't needed (**clock gating**) is therefore the #1 low-power technique (Part C).

### What each knob buys you

| Change | Dynamic power | Why |
|---|---|---|
| α halved | ×0.5 | linear |
| f halved | ×0.5 | linear (but the job takes 2× longer!) |
| V: 0.8 → 0.6 V | ×0.56 (−44%) | **squared** |
| V and f together (0.8 → 0.6 V, 2 → 1.5 GHz) | ×0.42 (−58%) | this is **DVFS** |

> [!TIP]
> **❓ Why can't we just lower V all the time?**
> Lower V makes gates **slower** (note 02, section 6). At lower V, the critical path no longer fits in the clock period, so f must go down too. **DVFS** (dynamic voltage and frequency scaling) picks a matching (V, f) pair depending on how much performance is needed right now.

> [!TIP]
> **❓ Halving f halves the power. Does it save battery?**
> Not by itself. The job takes twice as long, so **energy = power × time** stays the same: energy per operation is α·C·V² and has **no f** in it. Only lowering **V** (which slower f allows) reduces energy per operation.

---

## 4 · Glitch power (a hidden part of dynamic power)

When inputs of a gate arrive at different times, its output can flip several times before settling. Each flip charges or discharges capacitance, which is real power, but only the final value matters.

```
  a      ____/‾‾‾‾‾‾‾‾‾‾    (a: 0→1, arrives early)
  b      ‾‾‾‾‾‾‾‾\______    (b: 1→0, arrives late)
  y=a^b  ‾‾‾‾\___/‾‾‾‾‾‾    ← before: 0^1=1, after: 1^0=1 → y should STAY 1,
                              but it dips to 0 while a=b=1: a GLITCH (2 wasted toggles)
```

Glitches are worst in **deep, unbalanced logic**: ripple adders, multipliers, long XOR chains.
Reduce them with **balanced trees**, **fewer logic levels**, and **flops before big fan-outs** (a flop output changes only once per cycle).

🧪 **Practice:** [`practice/B04_glitch_chain_vs_tree.sv`](practice/B04_glitch_chain_vs_tree.sv). A real gate-delay simulation: the XOR chain makes **1500 extra output flips** over 500 inputs; the balanced tree makes **zero**.

---

## 5 · Short-circuit power (just know it exists)

During a slow input edge, both PMOS and NMOS are partly on at the same time, so current flows straight from VDD to ground.
It's usually a small share (~5–10%) and is kept small by **sharp transitions** (good slew), which is a physical-design job. In RTL interviews, you mainly need to know it exists and why slew matters.

---

## 6 · Leakage (static) power

```
   P_leakage = V · I_leak
```
A transistor that's "off" still lets a little current through (sub-threshold leakage, plus gate leakage). Multiply by **billions** of transistors and it's significant.

Leakage **grows**:
- **exponentially** when threshold voltage **V<sub>t</sub>** is lowered (fast low-Vt cells leak far more)
- strongly with **temperature** (hot chip → more leakage → hotter chip …)
- with **supply voltage**
- with **area** (more transistors)

> [!IMPORTANT]
> 🛑 **STOP 2: Clock gating does NOT reduce leakage.**
> A clock-gated block is still powered, so it still leaks. To remove leakage you must:
> - **cut the supply:** **power gating** (Part C), or
> - **lower the supply voltage:** retention voltage, DVFS, or
> - use **high-Vt** cells on non-critical paths (note 02, section 6).

> [!TIP]
> **❓ A phone is in standby for hours with the CPU doing nothing. Which power matters most?**
> Leakage. No toggling means almost zero dynamic power, but leakage flows the whole time. That's why idle CPU cores are **power-gated** (switched off), not just clock-gated.

---

## 7 · Energy vs power, and "race to idle"

- **Power (W)** → heat, thermal limits, supply current.
- **Energy (J) = power × time** → battery life.

**Example:** a task needs 1×10⁹ cycles.

| Option | Setting | Power | Time | Energy |
|---|---|---|---|---|
| A: race to idle | 2 GHz, 0.9 V: dyn 1.0 W + leak 0.2 W | 1.2 W | 0.5 s | **0.60 J**, then power-gate |
| B: slow and low | 1 GHz, 0.7 V: dyn 1.0×(0.7/0.9)²×0.5 = 0.30 W + leak ≈ 0.16 W | 0.46 W | 1.0 s | **0.46 J** |

Here B wins because of the V² saving. But if leakage were a much bigger share, finishing fast and then **switching off** (A) can win. The answer depends on the dynamic/leakage split, so power management software has to choose: DVFS vs race-to-idle.

---

## 8 · Which technique attacks which term (the map for Part C)

| Technique | α | C | V | f | Leakage |
|---|---|---|---|---|---|
| Clock gating | ✅ (clock + flops) | | | | ❌ |
| Data gating / operand isolation | ✅ | | | | ❌ |
| Glitch reduction | ✅ | | | | |
| Fewer flops / smaller logic | | ✅ | | | ✅ |
| Multi-Vt cells | | | | | ✅ |
| Multi-voltage domains | | | ✅ | | ✅ |
| DVFS | | | ✅ | ✅ | ✅ |
| **Power gating** | (block is off) | | | | ✅✅ |

---

## 9 · How power is measured (one paragraph)

1. Run simulation → dump **switching activity** (how often each signal toggles) to a VCD / FSDB / SAIF file.
2. A **power analysis tool** combines that activity with the cell library (capacitance and leakage per cell) and computes α·C·V²·f + leakage for every net and cell.
3. **RTL power estimation** is done early to compare micro-architecture options. **Gate-level / post-layout** power is used for sign-off.

So the **test (workload)** you simulate matters: idle, a typical app, and a worst-case "power virus" give very different numbers.

---

## ✅ Self-test

<details><summary>1. Write the dynamic power equation and name who controls each term.</summary>
P = α·C·V²·f. α: the RTL designer (activity). C: design size and physical design. V and f: power management (DVFS) and the architecture.
</details>

<details><summary>2. Why is the clock network such a big consumer?</summary>
α = 1 (it toggles every cycle), and it has a large capacitance: it drives every flop's clock pin through a big buffer tree.
</details>

<details><summary>3. V goes from 1.0 V to 0.8 V, f unchanged. New dynamic power?</summary>
0.8² = 0.64 → 36% less.
</details>

<details><summary>4. Does lowering frequency alone reduce energy per task?</summary>
No. Energy per operation is α·C·V², with no f in it. Lower f only helps energy if it lets you lower V.
</details>

<details><summary>5. A block is clock-gated for 10 seconds. What power is still consumed?</summary>
Leakage (and the small clock power up to the gate). To remove leakage, power-gate it.
</details>

<details><summary>6. Why does leakage matter more in a hot chip?</summary>
Leakage grows strongly with temperature, which makes the chip hotter still. This can lead to thermal runaway, which thermal management must prevent.
</details>

<details><summary>7. What is a glitch and how do you reduce glitch power?</summary>
Extra transitions caused by unequal path delays before a node settles. Reduce them with balanced logic, fewer logic levels, and by registering signals before large fan-outs.
</details>

<details><summary>8. Low-Vt vs high-Vt cell: speed and leakage?</summary>
Low-Vt: fast, high leakage. High-Vt: slow, low leakage. Use low-Vt only on critical paths.
</details>

<details><summary>9. Which single technique removes BOTH dynamic and leakage power of an idle block?</summary>
Power gating (switching its supply off).
</details>
