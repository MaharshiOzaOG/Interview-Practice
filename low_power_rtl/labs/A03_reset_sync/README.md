# Lab A03 · Reset synchronizer

**Notes:** [01 · Logic basics](../../01_Logic_Basics_FF_Latch_Reset.md), section 5.2

**The problem.** An external reset `arst_n` can go low or high at **any** time.
- Going **low** (entering reset) at any time is fine, and it should act **immediately**.
- Going **high** (leaving reset) right next to a clock edge is dangerous: some flops leave reset this cycle and some the next.

**The fix: "async assert, sync de-assert."**
```
        1 ──► [ff1] ──► [ff2] ──► rst_n_sync   (use this for all flops)
                ▲         ▲
   arst_n ──────┴─────────┘   (async clear on both)
```
- `arst_n` low → both flops clear **at once** → output low immediately.
- `arst_n` high → a `1` walks through 2 flops → output goes high **on a clock edge**, 2 clocks later.

---

## Build it step by step (`starter.sv`)

### Step 1 · Two flops with async reset
```systemverilog
always_ff @(posedge clk or negedge arst_n)
  if (!arst_n) begin
    ff1 <= 1'b0;
    ff2 <= 1'b0;
  end else begin
    // Step 2 goes here
  end
```

### Step 2 · Shift a 1 through them
> `ff1` gets constant `1`; `ff2` gets `ff1`.

### Step 3 · Output
```systemverilog
assign rst_n_sync = ff2;
```

---

## Run
```bash
./run.sh A03
```
## What you should see
```
-- Release arst_n in the middle of a cycle
  ok    output still 0 right after release
  ok    still 0 after 1 clock edge
  ok    goes 1 after 2 clock edges (lined up with the clock)
-- Assert arst_n in the middle of a cycle
  ok    output goes 0 immediately, no clock needed
```

## Check yourself
1. Why is the D input of `ff1` tied to `1` and not to `arst_n`?
2. Why must entering reset work without a clock? (Hint: in low-power design the clock may be stopped.)
3. Each clock domain needs its own reset synchronizer. Why?

## Try next
- **V1.** Make the number of stages a parameter.
- **V2.** Active-high version (`arst` → `rst_sync`).
