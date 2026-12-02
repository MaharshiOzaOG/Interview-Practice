# Lab A04 · Pipelining: add 4 numbers in 1 stage vs 2 stages

**Notes:** [02 · Timing](../../02_Timing_Setup_Hold_Pipelining.md), section 5

`y = a + b + c + d`

```
 1 STAGE                              2 STAGES
 a,b ─(+)─┐                           a,b ─(+)─► [s_ab] ─┐
          (+)─► [y]                                      (+)─► [y]
 c,d ─(+)─┘                           c,d ─(+)─► [s_cd] ─┘

 2 adders between flops (slower clock) 1 adder between flops (faster clock)
 answer 1 cycle later                  answer 2 cycles later
```
In the 2-stage version, a **valid** bit travels alongside the data so the output knows which results are real.

---

## Build it step by step (`starter.sv`)

### Step 1 · `add4_1stage`
> One register: `y <= a + b + c + d;`

### Step 2 · `add4_2stage`, stage 1
> Two registers: `s_ab <= a + b;` and `s_cd <= c + d;`

### Step 3 · `add4_2stage`, stage 2
> `y <= s_ab + s_cd;`

### Step 4 · The valid bit
> `valid_in` → `v1` → `valid_out`, one flop per stage, **with reset** (it's a control signal).
> The data flops don't need reset: the valid bit says whether the data is meaningful.

---

## Run
```bash
./run.sh A04
```
## What you should see
The testbench feeds `a = b = c = d = n` on cycle n, so the right answer is simply `4·n`:
```
 cycle | input n | 1-stage y | 2-stage valid y
    1  |    1    |      4    |    0      -       ← 2-stage still filling
    2  |    2    |      8    |    1       4      ← one cycle behind
    3  |    3    |     12    |    1       8
    4  |    4    |     16    |    1      12
```
**The 2-stage pipe is always one cycle behind, but it still delivers one answer per cycle.**

## Check yourself
1. Latency and throughput of each version?
2. Why does the 2-stage version allow a faster clock?
3. Why does `valid` need reset but `s_ab` doesn't?

## Try next
- **V1.** Add a 3rd stage. Latency?
- **V2.** Load each stage only when its valid is 1 (`if (v1) y <= ...`). This is **data gating**, a power trick from Lab B03.
- **V3.** Add a `stall` input that freezes everything.
