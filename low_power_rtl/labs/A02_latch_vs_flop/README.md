# Lab A02 · Latch vs flop, and the accidental latch

**Notes:** [01 · Logic basics](../../01_Logic_Basics_FF_Latch_Reset.md), sections 2 and 3

## Part 1: see the difference
| | Looks at `d`... |
|---|---|
| **Latch** | the **whole time** `en = 1` (transparent), then holds |
| **Flop** | only at the **rising edge** of `clk` |

The testbench drives both from the same signal and changes `d` while the clock is high. The latch follows; the flop doesn't.

## Part 2: fix a bug
A colleague wrote this "mux":
```systemverilog
always_comb begin
  if      (sel == 2'd0) y = a;
  else if (sel == 2'd1) y = b;
end
```
When `sel` is 2 or 3, `y` isn't assigned, so it has to **remember** the old value. Memory without a clock is a **latch**. Your job: make `y = 0` for `sel = 2, 3`.

---

## Build it step by step (`starter.sv`)

### Step 1 · `d_latch`
> While `en` is 1, `q` follows `d`. While `en` is 0, `q` holds.
```systemverilog
always_latch
  if (en) q = d;
```

### Step 2 · `d_flop`
Same as Lab A01 Step 1.

### Step 3 · `mux_fixed`
The buggy code is already in the starter. Fix it by adding **one line at the top** of the block:
```systemverilog
y = 1'b0;     // default: now every path assigns y
```

---

## Run
```bash
./run.sh A02
```
The testbench also runs the **buggy** mux, so you'll see a line like:
```
  buggy mux with sel=2 outputs 1 → it REMEMBERED the old value (latch!)
```

## Check yourself
1. Does `always_ff @(posedge clk) if (en) q <= d;` (no else) make a latch? Why not?
2. Write the fix a second way, using `case` with `default`.
3. Where is a latch used **on purpose** in low-power design? (Part C: the clock-gating cell)

## Try next
- **V1.** Comb block assigning `y1` in the `if` and `y2` in the `else`. How many latches? Fix it.
- **V2.** Fix the mux with a final `else` instead of the default line.
