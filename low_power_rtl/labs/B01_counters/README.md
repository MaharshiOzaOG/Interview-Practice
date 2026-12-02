# Lab B01 · Three counters, three toggle counts

**Notes:** [04 · Power basics](../../04_Power_Basics_Dynamic_Leakage.md) (α), [05 · Power-aware RTL](../../05_Power_Aware_RTL_Coding.md), section 6

All three counters go through **8 states**. Power depends on how many flop bits **toggle** per step (that's α).

| Counter | Flops | Sequence |
|---|---|---|
| binary | 3 | 000 → 001 → 010 → 011 → 100 → … |
| Gray | 3 | 000 → 001 → 011 → 010 → 110 → … (1 bit changes per step) |
| one-hot | 8 | 00000001 → 00000010 → 00000100 → … (one bit moves) |

---

## Build it step by step (`starter.sv`)

### Step 1 · `bin_cnt`
> `q <= q + 1;` (reset to 0)

### Step 2 · `onehot_cnt`
> Reset to `8'b0000_0001`. Each clock, **rotate left**: the top bit wraps to the bottom.
```systemverilog
q <= {q[6:0], q[7]};
```

### Step 3 · `gray_cnt`
> Keep a normal binary counter inside, and output its Gray version from a register.
```systemverilog
assign bin_next = bin + 3'd1;              // 3 bits wide on purpose
// flop:  bin <= bin_next;
//        g   <= bin_next ^ (bin_next >> 1);
```
Why a separate 3-bit `bin_next` wire? If you write it inline, `(bin + 1) ^ ((bin + 1) >> 1)`, the sum is calculated **32 bits wide**. At 7 → 8, the shift pulls bit 3 down and the Gray value comes out wrong. A 3-bit wire wraps 7 → 0 correctly.

---

## Run
```bash
./run.sh B01
```
## What you should see
```
 step | binary | gray | one-hot  | bits changed: bin gray onehot
   1  |  001   | 001  | 00000010 |                1    1     2
   2  |  010   | 011  | 00000100 |                2    1     2
   3  |  011   | 010  | 00001000 |                1    1     2
   4  |  100   | 110  | 00010000 |                3    1     2
 ...
 average per step: binary 1.75   gray 1.00   one-hot 2.00
```

## Check yourself
1. Gray has the fewest toggles. Why isn't it always the best choice? (conversion logic for arithmetic)
2. One-hot toggles 2 bits but uses 8 flops. What else costs power besides toggles? (clock load and leakage of 8 flops)
3. Where else did you use Gray code? (Lab A08 FIFO pointers)

## Try next
- **V1.** Add an `en` input. If `en` is 1 only 10% of the time, how do the toggles change?
- **V2.** Johnson counter (4 flops, 8 states, 1 toggle per step).
