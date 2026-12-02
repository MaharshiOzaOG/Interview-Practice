# Lab B02 · Operand isolation: stop an idle multiplier from toggling

**Notes:** [05 · Power-aware RTL](../../05_Power_Aware_RTL_Coding.md), section 4

Buses `a` and `b` change **every cycle** (other blocks use them). Our multiplier result is needed only when `mul_en = 1`, about **10%** of cycles.

**Before** (given, in `tb.sv`):
```systemverilog
assign a_hold  = a;                 // multiplier sees every new value...
assign b_hold  = b;
assign product = a_hold * b_hold;   // ...so it toggles every cycle
always_ff @(posedge clk) if (mul_en) p <= product;
```
90% of the multiplier's work is thrown away.

**Your job:** freeze the multiplier inputs when they aren't needed.
```
  a ──►[a_hold: load only if mul_en]──┐
                                      (×)── product ──►[p: load one cycle later]
  b ──►[b_hold: load only if mul_en]──┘
```

---

## Build it step by step (`starter.sv`)

### Step 1 · Hold registers for the inputs
```systemverilog
always_ff @(posedge clk)
  if (mul_en) begin
    a_hold <= a;
    b_hold <= b;
  end
```
When `mul_en = 0`, `a_hold` and `b_hold` don't move, so the multiplier doesn't toggle.

### Step 2 · The multiplier
```systemverilog
assign product = a_hold * b_hold;
```

### Step 3 · Capture the result one cycle later
The operands now arrive one cycle later, so delay the enable by one cycle too:
```systemverilog
en_q <= mul_en;                       // with reset
if (en_q) p <= product;
```

---

## Run
```bash
./run.sh B02
```
## What you should see
```
  cycles: 2000, multiplier really needed: 170 times
  toggles on multiplier inputs + output:
    before (plain)  :  62800
    yours (isolated):   5397   (8% of plain)
```

## Check yourself
1. What did isolation cost? (16+16 flops, and +1 cycle of latency)
2. Would you isolate a small 8-bit adder? Why not?
3. Another style: `assign a_iso = a & {16{mul_en}};` (AND gating). Advantage? Disadvantage?

## Try next
- **V1.** Try the AND-gating style and compare the toggle count.
