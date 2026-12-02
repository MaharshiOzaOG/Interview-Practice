# 01 · Logic basics: combinational vs sequential, flops vs latches, reset

[Index](README.md) · [02 →](02_Timing_Setup_Hold_Pipelining.md)

| Marker | Means |
|---|---|
| ❓ **Why?** | a question an interviewer would ask, with the answer |
| 🛑 **STOP** | key point: say it out loud before moving on |
| 🔋 **Power link** | where this idea comes back in the low-power parts |
| 🧪 **Practice** | the RTL file to write yourself |

---

## 1 · Combinational vs sequential

| | Combinational | Sequential |
|---|---|---|
| Output depends on | **current** inputs only | current inputs **+ stored state** |
| Has memory? | No | Yes (flops or latches) |
| Needs a clock? | No | Yes (or an enable, for a latch) |
| Examples | mux, adder, decoder, comparator | register, counter, FSM, FIFO |
| SV style | `assign`, `always_comb` | `always_ff`, `always_latch` |

**Easy example.** A 2-bit counter.
```
         ┌────────── combinational ──────────┐   ┌─ sequential ─┐
count ──►│  next = count + 1                 │──►│  flop (2 bit) │──► count
   ▲     └───────────────────────────────────┘   └──────▲────────┘
   └──────────────────────────────────────────────────── │ ── clk
```
The `+1` is combinational: it changes the moment `count` changes. The flop is sequential: it only updates at the clock edge. **Almost all digital design is this picture: a cloud of logic between two banks of flops.**

---

## 2 · Latch vs flip-flop

```
D-LATCH (level-sensitive): q FOLLOWS d while en=1, HOLDS while en=0
  en   ____/‾‾‾‾‾‾‾‾‾‾\________/‾‾‾‾\__
  d    __/‾‾‾\__/‾‾‾‾‾‾‾‾‾\____________
  q    ____/‾\__/‾‾‾‾‾‾‾‾‾‾‾‾‾‾\_______
              ↑ d dips while open → q dips too (glitches pass through)

D-FLOP (edge-triggered): q copies d ONLY at the rising edge of clk
  clk  ____/‾‾‾‾\____/‾‾‾‾\____/‾‾‾‾\__
  d    __/‾‾‾\__/‾‾‾‾‾‾‾‾‾\____________
  q    ____/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾\_______
              ↑ same dip in d → ignored (no rising edge there)
```

- **Latch** = transparent while enable is high. Glitches on `d` pass straight through.
- **Flop** = really two latches back-to-back (master open while clk=0, slave open while clk=1), so it only "looks" at `d` at the instant of the edge.

> [!TIP]
> **❓ Why do we avoid latches in normal RTL?**
> 1. **Timing is harder.** A flop has one sampling instant. A latch is open for half a cycle, so the timing tool has to handle "time borrowing" across stages.
> 2. **Glitches pass through** while the latch is open.
> 3. They are usually **accidental** (see section 3), meaning the RTL doesn't do what you meant.

> [!NOTE]
> 🔋 **Power link.** There is ONE place where a latch is used on purpose: inside the **clock-gating cell (ICG)**. The latch holds the enable steady while the clock is high, so the gated clock never glitches. You'll see it in Part C. That's why interviewers like asking "latch vs flop" in a low-power interview.

🧪 **Practice:** [`practice/A02_latch_vs_flop.sv`](practice/A02_latch_vs_flop.sv), Part 1.

---

## 3 · The accidental latch

```systemverilog
always_comb begin
  if      (sel == 2'd0) y = a;
  else if (sel == 2'd1) y = b;
  // sel = 2 or 3 → y not assigned → y must REMEMBER → LATCH
end
```

> [!IMPORTANT]
> 🛑 **STOP 1.** In a combinational block, **every output must be assigned on every path.** If some path doesn't assign it, the output has to remember its old value, and memory without a clock is a latch.

Three fixes, all fine:
```systemverilog
// (a) final else
else y = 1'b0;

// (b) default at the top, my favourite: impossible to forget a path
always_comb begin
  y = 1'b0;
  if      (sel == 2'd0) y = a;
  else if (sel == 2'd1) y = b;
end

// (c) case + default
always_comb case (sel) 2'd0: y = a; 2'd1: y = b; default: y = 1'b0; endcase
```

**Variations you should be able to answer:**

| Code | Latch? |
|---|---|
| `always_ff @(posedge clk) if (en) q <= d;` (no else) | **No.** It's a flop; "hold" is just the flop keeping its value (an enable mux). |
| `always_comb if (en) y1 = a; else y2 = b;` | **Yes, two:** y1 is missing in else, y2 is missing in if. |
| `case` covering all 4 values of a 2-bit `sel`, no default | No latch, but add a default anyway (an X on `sel` in simulation). |
| `always_comb` that reads `y` on the right side to compute `y` | Combinational **loop**, which is worse than a latch. |

🧪 **Practice:** [`practice/A02_latch_vs_flop.sv`](practice/A02_latch_vs_flop.sv), Part 2 (the testbench shows the buggy mux "remembering").

---

## 4 · Flop with enable

```systemverilog
always_ff @(posedge clk or negedge rst_n)
  if (!rst_n)  q <= '0;
  else if (en) q <= d;
```
What the synthesis tool builds:
```
        en
         │
  d ───►|1\
        |  |──► D   Q ──┬──► q
  q ──┬►|0/   (clk)    │
      └────────────────┘     ← feedback: when en=0 the flop reloads its own value
```

> [!NOTE]
> 🔋 **Power link (very important).** With `en = 0`, the flop does no useful work, but its **clock pin still toggles every cycle**, and clock pins burn power. **Clock gating** replaces this mux with a gated clock: when `en = 0` the clock is stopped, so the flop and its whole clock branch stop toggling. A synthesis tool can do this automatically **only if you write the enable this way.** Keep this picture in mind for Part C.

---

## 5 · Reset

### 5.1 Sync vs async reset

```systemverilog
// Synchronous: reset is just another data input, checked at the clock edge
always_ff @(posedge clk)              if (!rst_n) q <= 0; else q <= d;

// Asynchronous: reset is in the sensitivity list, acts immediately
always_ff @(posedge clk or negedge rst_n) if (!rst_n) q <= 0; else q <= d;
```

| | Sync reset | Async reset |
|---|---|---|
| Needs a running clock to reset? | **Yes** | No |
| Reset path through data logic? | Yes (an AND/mux in front of D) | No (special reset pin on the flop) |
| Glitch on reset line? | Filtered (only sampled at edge) | Can reset the flop wrongly |
| De-assertion problem? | No | **Yes**, see 5.2 |

> [!TIP]
> **❓ Why does a low-power design usually prefer async reset?**
> In low-power chips the **clock is often stopped** (clock gating, power-down). A sync reset does nothing without a clock. When a power domain wakes up, you want its flops in a known state **before** the clock starts. That needs async reset.

### 5.2 Async assert, sync de-assert (the reset synchronizer)

Asserting async reset is safe: all flops go to 0. **Releasing** it near a clock edge is the danger. Like setup/hold for data, the reset pin has **recovery/removal** times. If you violate them, some flops leave reset this cycle and some the next, or one goes metastable. An FSM could then start in a wrong state.

Fix: put a **reset synchronizer** in each clock domain.
```
          1 ──► [FF1] ──► [FF2] ──► rst_n_sync  (to all flops in this domain)
                  ▲         ▲
   arst_n ────────┴─────────┘   async clear
```
- `arst_n` goes low → both flops clear **immediately** → domain is in reset.
- `arst_n` goes high → a `1` walks through 2 flops → `rst_n_sync` rises **exactly on a clock edge**, 2 cycles later.

> [!IMPORTANT]
> 🛑 **STOP 2.** "Asynchronous assertion, synchronous de-assertion." Every clock domain gets its own reset synchronizer. This is a 2-flop synchronizer (note 03) used on the reset signal.

🧪 **Practice:** [`practice/A03_reset_synchronizer.sv`](practice/A03_reset_synchronizer.sv)

### 5.3 Which flops need reset at all?

| Flop type | Reset? | Why |
|---|---|---|
| Control: FSM state, valid bits, counters, pointers | **Yes** | wrong start value = wrong behaviour |
| Datapath: pipeline data, data registers | Usually **no** | a valid bit says whether the data is meaningful; garbage data with `valid=0` is ignored |

> [!NOTE]
> 🔋 **Power/area link.** A flop without reset is smaller, and the reset net that would go to thousands of datapath flops disappears. Less area means less leakage. This "reset only control" rule is common in CPU designs.

---

## 6 · Blocking vs non-blocking: just the rule

| Where | Use | Why |
|---|---|---|
| `always_ff` | `<=` (non-blocking) | all flops update "at the same time", like real hardware |
| `always_comb` | `=` (blocking) | the logic is evaluated top-to-bottom like a formula |

Mixing them causes simulation/synthesis mismatches. That's enough for RTL design.

---

## 🧪 Practice for this note

| File | What you build | Variations inside |
|---|---|---|
| [A01_flop_variants.sv](practice/A01_flop_variants.sv) | no-reset, sync-reset, async-reset and enable flops; TB asserts reset mid-cycle | set-flop, N-bit enable register, reset vs enable priority |
| [A02_latch_vs_flop.sv](practice/A02_latch_vs_flop.sv) | latch vs flop behaviour + fix an accidental latch | 3 fix styles, 2-output latch trap |
| [A03_reset_synchronizer.sv](practice/A03_reset_synchronizer.sv) | async-assert / sync-deassert block | N stages, active-high version |

Run any of them with:
```bash
iverilog -g2012 -o sim A01_flop_variants.sv && vvp sim
```
(or paste into [EDA Playground](https://www.edaplayground.com) with Icarus Verilog selected). Each prints `All tests passed`.

---

## ✅ Self-test (cover the answers)

<details><summary>1. What makes a circuit sequential?</summary>
It has memory: the output depends on past inputs (stored in flops or latches), not just current ones.
</details>

<details><summary>2. A flop is made of what?</summary>
Two latches in series (master + slave) with opposite enables. The master is open while clk is low and the slave while clk is high, so data moves only at the rising edge.
</details>

<details><summary>3. Your synthesis log says "latch inferred for signal y". What do you check?</summary>
An <code>always_comb</code> / <code>always @*</code> block where y isn't assigned on every if/case path. Fix it with a default assignment at the top of the block.
</details>

<details><summary>4. Does <code>always_ff ... if (en) q &lt;= d;</code> without else make a latch?</summary>
No. It's a flop with an enable (feedback mux). "Hold" in a clocked block is normal.
</details>

<details><summary>5. Why can't a sync reset be used to reset a block whose clock is gated off?</summary>
A sync reset is only sampled at a clock edge. No clock means no reset.
</details>

<details><summary>6. What can go wrong when an async reset is released right at a clock edge?</summary>
A recovery/removal violation: some flops leave reset one cycle later than others, or go metastable. The fix is a reset synchronizer (async assert, sync de-assert).
</details>

<details><summary>7. Which registers in a pipeline should have reset?</summary>
The valid/control bits. The data registers usually don't need reset, which saves area and reset routing.
</details>

<details><summary>8. 🔋 Where is a latch used intentionally in low-power design?</summary>
Inside the integrated clock-gating (ICG) cell, to hold the enable stable while the clock is high so the gated clock can't glitch.
</details>
