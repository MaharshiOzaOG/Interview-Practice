# 05 · Power-aware RTL: how your coding choices change power

[← 04](04_Power_Basics_Dynamic_Leakage.md) · [Index](README.md)

> From note 04: P = **α**·C·V²·f. As an RTL designer, your main lever is **α** (how much things toggle), plus some of **C** (how many flops and gates you create). Rule of thumb: **don't toggle what nobody needs.**

---

## 1 · The idea in one picture

```
              useful work                     wasted work
   ┌──────────────────────────┐   ┌──────────────────────────────────┐
   │ valid data moving through │   │ garbage data clocked into flops   │
   │ the pipe; real results    │   │ idle multiplier still computing   │
   │                           │   │ clock ticking on flops that hold  │
   │                           │   │ glitches; unused debug counters    │
   └──────────────────────────┘   └──────────────────────────────────┘
                                         ↑ everything in this note removes this
```

---

## 2 · Write enables so the tool can clock-gate

Synthesis tools automatically turn a **register enable** into a **clock-gating cell (ICG)** for a group of flops. Your RTL has to **show** the enable.

```systemverilog
// ✅ GOOD: clear enable → the tool puts one ICG in front of all 32 flops
always_ff @(posedge clk)
  if (load) data_q <= data_d;

// ✅ also fine: the tool recognises the "hold" mux
always_ff @(posedge clk)
  data_q <= load ? data_d : data_q;

// ❌ NOT gateable: no "hold" case, the register reloads every cycle
always_ff @(posedge clk)
  data_q <= data_d & {32{load}};     // also different behaviour: zeroes instead of holding!
```

| Guideline | Why |
|---|---|
| Give a **whole bank** (e.g. 32 bits) the **same** enable | one ICG serves many flops. A single flop isn't worth an ICG (tools have a minimum bank width) |
| Enable should be **mostly 0** | if it's 1 in 95% of cycles, the ICG costs more than it saves |
| Keep the enable logic **simple and early** | the ICG enable must meet setup before the clock edge (note 02) |

> [!NOTE]
> 🔋 **Power link.** Part C explains the ICG cell itself (latch + AND) and why the clock can't glitch. Here you only need to know: **write a clean enable → you get clock gating for free.**

---

## 3 · Data gating: don't move garbage

In a pipeline with a `valid` bit, the data flops only need to load when the data is valid.

```systemverilog
// ❌ loads garbage every cycle → 32 flops toggle ~50% of bits every cycle
always_ff @(posedge clk) d1 <= din + 1;

// ✅ loads only valid data → idle cycles cost no toggling, AND the
//    enable lets the tool clock-gate the 32 flops
always_ff @(posedge clk) if (vin) d1 <= din + 1;
```

**Hold vs zero.** When a bus is idle, **hold the last value**. Don't force it to zero: going value → 0 → value flips many bits **twice**.

🧪 **Practice:** [`practice/B03_data_gating_pipeline.sv`](practice/B03_data_gating_pipeline.sv): 3-stage pipe, valid 25% of the time.
Result: data-flop toggles drop to **24%**, and clocked flop-edges (with ICGs) drop to **25%**.

---

## 4 · Operand isolation: freeze the inputs of big idle logic

A multiplier's inputs come from busy shared buses. Even when the result isn't needed, the multiplier keeps computing every new input combination, and a multiplier has thousands of gates (with lots of glitches).

```
        ❌ plain                            ✅ isolated
  a ─────────┐                     a ──►[reg, en=mul_en]──┐
             (×)──►[p, en=mul_en]                          (×)──►[p]
  b ─────────┘                     b ──►[reg, en=mul_en]──┘
  multiplier toggles EVERY cycle    multiplier inputs frozen → no toggling
```

Ways to isolate:

| Method | Extra latency? | Toggles when idle | Notes |
|---|---|---|---|
| Enable **register** on the inputs | +1 cycle | none (holds) | cleanest; also clock-gateable |
| **AND** gate inputs with enable | none | flips to 0 and back | simple, but extra toggles on enter/exit |
| **Latch** on the inputs | none | none | needs latch timing |

> [!TIP]
> **❓ Should you isolate every adder?**
> No. Isolation adds gates and delay. It's worth it for **big** blocks (multiplier, divider, FPU, crypto) that are **idle most of the time**. Interviewers want to hear that you weigh the trade-off.

🧪 **Practice:** [`practice/B02_operand_isolation.sv`](practice/B02_operand_isolation.sv): multiplier used 10% of the time.
Result: toggles on the multiplier's nets drop to **8%** of the plain version.

---

## 5 · Memories (SRAMs): access only when needed

One SRAM read costs far more energy than a flop toggle. RTL habits:
- Drive the memory **chip-enable** only when you really read or write. Don't read "just in case".
- Don't read the same line twice: keep it in a small register if you need it again.
- Read only the **part** you need (e.g. one way of a cache instead of all ways). This is **way prediction**, covered in Part E (CPU context).

---

## 6 · Encoding: choose the code that toggles less

| Encoding | Flops for 8 states | Bits that toggle per step (counter) | Good for |
|---|---|---|---|
| Binary | 3 | ~2 on average (1.75 for 3 bits) | smallest area |
| **Gray** | 3 | **exactly 1** | counters, pointers (also CDC-safe) |
| One-hot | 8 | 2 | simple, fast decode; more flops (more C, leakage) |

So "fewest toggles" isn't the only goal. Count the **flops**, the **decode logic**, and the **toggles** together.

🧪 **Practice:** [`practice/B01_counter_encoding_toggles.sv`](practice/B01_counter_encoding_toggles.sv): measured 1.75 / 1.00 / 2.00 toggles per step.

*Bonus idea (just know the name):* **bus-invert coding** sends a bus inverted, plus 1 extra "invert" wire, whenever more than half the bits would flip. It's used on long, high-capacitance buses.

---

## 7 · Reduce glitches

- **Balance** logic: use a tree instead of a chain (B04).
- **Fewer logic levels** before high-capacitance nets (long wires, big fan-out). Put a flop there: a flop output changes **once** per cycle.
- Make **mux select** signals settle early. A glitchy select makes the whole data bus glitch.

🧪 **Practice:** [`practice/B04_glitch_chain_vs_tree.sv`](practice/B04_glitch_chain_vs_tree.sv)

---

## 8 · Remove what isn't needed

- **Unused logic:** debug counters, performance counters that nobody reads. Delete them or put them behind an enable.
- **Unneeded resets** on datapath flops (note 01, section 5.3): smaller flops and less reset routing.
- **Over-wide** registers: a 32-bit counter that only counts to 100 needs 7 bits.

---

## 9 · Every saving has a cost

| Technique | Cost |
|---|---|
| Clock gating | ICG area; enable timing; clock skew; little benefit if enable is mostly 1 |
| Data gating | enable logic; usually cheap |
| Operand isolation | extra gates/flops, maybe +1 cycle latency |
| One-hot | more flops (area, leakage, clock load) |
| Gray code | conversion logic for arithmetic |
| Removing reset | must prove the value is never used before written (verification!) |

> [!IMPORTANT]
> 🛑 **STOP.** Power optimizations change **timing** and need **verification**. A clock-gating enable that's wrong by one cycle loses data, and that bug only shows in simulation or with formal checks. Low-power design = RTL + timing + verification together.

---

## 10 · Power review checklist (use it on any RTL)

1. ☐ Does every register bank have an **enable** that's mostly 0? Is it written so the tool can clock-gate it?
2. ☐ Do pipelines load data **only when valid**?
3. ☐ Are idle buses **held**, not zeroed?
4. ☐ Are big arithmetic blocks **isolated** when idle?
5. ☐ Are memories **enabled** only on real accesses?
6. ☐ Are counters/pointers using a **low-toggle encoding** where it matters?
7. ☐ Any **deep, unbalanced** logic driving big loads (glitches)?
8. ☐ Any **unused** logic or unnecessary **resets**?
9. ☐ For a block idle for long periods: should it be **clock-gated as a whole** or **power-gated**? (Part C)

🧪 **Practice:** [`practice/B05_power_review_accumulator.sv`](practice/B05_power_review_accumulator.sv): a working block with **5 power bugs**. Find them with this checklist, fix them, and the testbench checks that your version behaves the same.
Result: register toggles drop to **33%**.

---

## ✅ Self-test

<details><summary>1. Which term of P = αCV²f does RTL coding mostly affect?</summary>
α (activity), and some of C (how much logic and how many flops you create).
</details>

<details><summary>2. Write a 32-bit register that synthesis can clock-gate.</summary>
<code>always_ff @(posedge clk) if (en) q &lt;= d;</code>. One shared enable for all 32 bits.
</details>

<details><summary>3. An enable is 1 in 98% of cycles. Clock-gate it?</summary>
Probably not. Savings are about 2%, and the ICG costs area, power and timing.
</details>

<details><summary>4. Why hold an idle bus at its last value instead of zero?</summary>
Going value → 0 → value toggles many bits twice. Holding toggles nothing.
</details>

<details><summary>5. What is operand isolation and when is it worth it?</summary>
Freezing the inputs of a large combinational block when its output isn't needed. It's worth it for big, mostly-idle blocks (multipliers, dividers, FPUs).
</details>

<details><summary>6. AND-style vs register-style isolation: one advantage of each?</summary>
AND: no extra latency. Register: no toggles on entry/exit, and the register itself can be clock-gated.
</details>

<details><summary>7. Gray vs one-hot for an 8-state FSM: power trade-off?</summary>
Gray: 3 flops, 1 toggle per step, but more decode logic. One-hot: 8 flops (more clock load and leakage), 2 toggles per step, trivial decode.
</details>

<details><summary>8. A designer removed reset from a datapath register to save power. What must be verified?</summary>
That the register's value is never used (e.g. when its valid is 0) before it's first written. Otherwise X / garbage propagates.
</details>

<details><summary>9. Name 3 things in a code review that waste power.</summary>
Any three of: registers loading every cycle without need, buses forced to zero when idle, free-running unused counters, big logic computing when not needed, memories enabled every cycle, deep glitchy logic before large loads.
</details>
