# Lab A05 · 2-flop synchronizer + edge detector

**Notes:** [03 · CDC basics](../../03_CDC_Basics.md), section 2

A 1-bit **level** signal `lvl_a` comes from clock domain A. Domain B has a different, unrelated clock. Domain B needs:
- `lvl_b`: a safe copy of the level
- `rise_b`: a **1-cycle pulse** each time the level rises

```
            domain A │ domain B (clk_b)
                     │
  lvl_a ─────────────┼──► [meta] ──► [lvl_b] ──┬──────────────► lvl_b
                     │                         │
                     │                         └──► [lvl_b_q]
                     │
                     │    rise_b = lvl_b AND NOT lvl_b_q
```

---

## Build it step by step (`starter.sv`)

### Step 1 · The 2-flop synchronizer
> Two flops on `clk_b`: `meta <= lvl_a;` then `lvl_b <= meta;` (with reset).
> `meta` may go metastable; it gets one full cycle to settle. **Never use `meta` anywhere else.**

### Step 2 · Delay `lvl_b` by one cycle
> `lvl_b_q <= lvl_b;`

### Step 3 · Edge detect
> "It is 1 now, and it was 0 last cycle":
```systemverilog
assign rise_b = lvl_b & ~lvl_b_q;
```
```
  lvl_b    0 0 1 1 1 0
  lvl_b_q  0 0 0 1 1 1
  rise_b   0 0 1 0 0 0   ← exactly one cycle
```

---

## Run
```bash
./run.sh A05
```
## What you should see
```
  A: lvl_a rose          (rise #1)
  B: rise_b pulse        (pulse #1)
  ...
  rises sent = 10, pulses seen in B = 10
```
Each rise in A produces exactly one pulse in B, about 2–3 B-clocks later.

## Check yourself
1. Why two flops and not one?
2. Why must `lvl_a` come straight from a flop, with no logic in between?
3. What goes wrong if `lvl_a` is high for less than one B clock? (→ Lab A06)

## Try next
- **V1.** Add `fall_b` (pulse on the falling edge).
- **V2.** Make it 3 flops. When would you use 3?
