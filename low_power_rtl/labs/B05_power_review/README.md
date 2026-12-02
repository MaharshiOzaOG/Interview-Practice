# Lab B05 · Power code review (interview style)

**Notes:** [05 · Power-aware RTL](../../05_Power_Aware_RTL_Coding.md), section 10 (checklist)

> *"Here is some RTL. It works. Review it for power."* This is a very common interview question.

**`given.sv`** contains `acc_bad`. It adds up every group of 4 **valid** samples and outputs the sum.
Valid samples arrive only about **20%** of the time; the rest of the time `din` is random garbage.

**Your job:** find the **4 power problems**, then write `acc_good` with **exactly the same behaviour** (same `out_valid`, same `out` whenever `out_valid = 1`).

---

## Step 1 · Review first, on paper
Read `given.sv` with the checklist from note 05:
1. ☐ Is any register loading **every cycle** when it doesn't need to?
2. ☐ Does any **datapath** register have a reset it doesn't need?
3. ☐ Is any output **forced to zero** when idle instead of holding?
4. ☐ Is there logic that toggles but **nobody uses**?

Write down your 4 answers **before** opening the solution.

<details><summary>Answers (click after you've tried)</summary>

| # | Problem in `acc_bad` | Fix |
|---|---|---|
| 1 | `d_q <= din` loads garbage **every cycle** | `if (valid) d_q <= din;` |
| 2 | `d_q`, `sum`, `out` have resets they don't need | remove: `v_q` / `out_valid` say whether they're meaningful |
| 3 | `out` is forced to `0` when not valid, so 0 → value → 0 flips many bits twice | `if (last) out <= sum + d_q;` (hold) |
| 4 | `dbg_cycles`: a 32-bit counter, toggling every cycle, never used | delete it |
</details>

## Step 2 · Fix it (`starter.sv`)
`starter.sv` is a copy of the bad code, renamed `acc_good`. Fix the 4 problems one at a time and run after each fix. The toggle count should keep dropping.
Keep the names `d_q, v_q, cnt, sum, out_valid, out`: the testbench measures them.

---

## Run
```bash
./run.sh B05
```
## What you should see
```
  cycles: 3000, results compared: 148
  register-bit toggles:  before 40334   yours 13451   (33%)
```
(Before you fix anything, "yours" equals "before".)

## Check yourself
1. Which fix saved the most? Try commenting fixes back in one at a time.
2. Removing a reset "to save power": what must verification prove?
3. This block is idle for thousands of cycles between bursts. What would you do at the **system** level? (clock-gate or power-gate the whole block: Part C)
