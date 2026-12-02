# Lab A01 · Four kinds of flip-flop

**Notes:** [01 · Logic basics](../../01_Logic_Basics_FF_Latch_Reset.md)

You will write **4 tiny modules**. Each one is a single flip-flop that copies `d` to `q` on the rising clock edge.
They differ only in **reset** and **enable**:

| Module | Reset | Enable |
|---|---|---|
| `dff_plain` | none | none |
| `dff_sync_reset` | synchronous: only acts **at a clock edge** | none |
| `dff_async_reset` | asynchronous: acts **immediately** | none |
| `dff_enable` | asynchronous | yes: loads only when `en = 1` |

---

## Build it step by step

Open **`starter.sv`**. The ports are already written for you. Fill in each `TODO`, then run the test after every step.

### Step 1 · `dff_plain`
> On every rising edge, `q` becomes `d`.
```systemverilog
always_ff @(posedge clk)
  q <= d;
```

### Step 2 · `dff_sync_reset`
> On the rising edge: if reset is active (`rst_n == 0`), `q` becomes 0; otherwise `q` becomes `d`.

Hint: start from Step 1 and put an `if / else` inside.

### Step 3 · `dff_async_reset`
> Same as Step 2, but reset must work **immediately**, even with no clock edge.

Hint: copy Step 2 and change **only** the `@(...)` line to `@(posedge clk or negedge rst_n)`. That one change is the whole difference between sync and async reset.

### Step 4 · `dff_enable`
> Like Step 3, but load `d` only when `en == 1`. When `en == 0`, keep the old value.

Hint: `else if (en) q <= d;` and **no** final `else`. A flop keeps its value by itself.

---

## Run
```bash
cd low_power_rtl/labs
./run.sh A01            # tests YOUR starter.sv
./run.sh A01 solution   # tests the reference answer
```

## What you should see
```
-- Load 1 into every flop
  ok    plain loads d
  ok    sync loads d
  ok    async loads d
  ok    enable loads d
-- Pull reset low in the MIDDLE of a clock cycle (no edge)
  ok    async reset acts immediately
  ok    sync reset has NOT acted yet (waits for an edge)
...
ALL TESTS PASSED
```
The key lines are the two in the middle: **async acts at once, sync waits for the clock.**

## Check yourself
1. What single line of code makes a reset asynchronous?
2. In `dff_enable`, why don't we need an `else q <= q;`?
3. In a low-power chip the clock is often stopped. Which reset still works then?

## Try next
- **V1.** Make a flop that resets to **1** instead of 0.
- **V2.** Make `dff_enable` 8 bits wide using `parameter WIDTH = 8`.
- **V3.** Sync reset **and** enable in one flop. Which should win if both are active? (reset)
