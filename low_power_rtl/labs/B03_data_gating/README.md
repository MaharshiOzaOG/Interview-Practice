# Lab B03 · Data gating: load pipeline registers only when valid

**Notes:** [05 · Power-aware RTL](../../05_Power_Aware_RTL_Coding.md), sections 2 and 3

A 3-stage, 32-bit pipeline. Each stage adds a constant (+1, +2, +3). Input `vin` is 1 only **25%** of the time; the rest of the time `din` is random **garbage**.

**Before** (given, in `tb.sv`): data registers load **every** cycle, so garbage flows through and toggles all the flops.
```systemverilog
always_ff @(posedge clk) begin
  d1   <= din + 1;
  d2   <= d1  + 2;
  dout <= d2  + 3;
end
```

**Your job:** each stage loads **only when the data entering it is valid.**
```
 din ─►[d1: if vin]─►[d2: if v1]─►[dout: if v2]
 vin ─►[v1]─────────►[v2]────────►[vout]          (valid bits: always load, with reset)
```
Bonus: `if (v1) d2 <= ...` is exactly the pattern that lets synthesis insert a **clock gate** for those 32 flops.

---

## Build it step by step (`starter.sv`)

### Step 1 · Valid pipeline (with reset)
```systemverilog
v1 <= vin;  v2 <= v1;  vout <= v2;
```
### Step 2 · Stage 1 data
```systemverilog
always_ff @(posedge clk)
  if (vin) d1 <= din + 32'd1;
```
### Step 3 · Stages 2 and 3
Same pattern: `if (v1) d2 <= d1 + 32'd2;` and `if (v2) dout <= d2 + 32'd3;`

---

## Run
```bash
./run.sh B03
```
## What you should see
```
  cycles: 2000, valid outputs compared: 504
                         before    yours
  data-flop toggles  :    96420    24200   (25%)
  flops clocked      :   192000    48448   (25%)   ← if each stage gets a clock gate
```

## Check yourself
1. Why don't the data flops need reset?
2. If `vin` were 1 in 95% of cycles, would this still help much?
3. Why is "hold the last value" better than "load zero" when not valid?

## Try next
- **V1.** Add `stall`: when 1, every stage holds. (enable = `valid & ~stall`)
