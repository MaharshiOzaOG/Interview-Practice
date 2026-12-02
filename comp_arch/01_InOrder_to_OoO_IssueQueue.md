# 01 · From In-Order to Out-of-Order: slide-by-slide

> ILP1 slides 1–66 · Prof. Rotenberg, ECE 463/563. Read it like a flipbook: slide → pointer → move on.

[← Index](README.md) · Next: [02 ROB & Renaming →](02_ROB_Renaming_Walkthrough.md)

| Marker | Means |
|---|---|
| 🎯 **Hazard card** (blue box) | the program + who depends on whom; repeated at each section |
| 📍 | where to look on the slide (★ = what changed) |
| ❓ **Why?** (green box) | questioning what the professor says, and the answer |
| 🛑 **STOP** (purple box) | critical point: the structure changes or a problem appears |

```
 ① In-order pipeline          ② + Issue Queue                 ③ + ROB & renaming (note 02)
 1 stalled instr      ──────► independent instrs go   ──────► WAR/WAW gone,
 blocks EVERYONE              around the stalled one          mistakes can be undone
                              BUT: can't undo, WAR/WAW stall
```

---

## Part 1 · Setting the stage (S2–S12)

![](img/ILP1/s002.png)

📍 **Issue** = send an instruction to execute once its sources are ready. The whole deck is about *when* we may issue.

![](img/ILP1/s003.png)
![](img/ILP1/s004.png)
![](img/ILP1/s005.png)

| Hazard | Example | Real? |
|---|---|---|
| **RAW** | `add r1,..` → `add ..,r1,..` | ✅ true data flow, must wait |
| **WAW** | `add r1,..` → `add r1,..` | ❌ just two writers sharing one name |
| **WAR** | `add ..,r2,..` → `add r2,..` | ❌ just a name clash |

![](img/ILP1/s006.png)
![](img/ILP1/s007.png)
![](img/ILP1/s008.png)

> [!TIP]
> **❓ Why does the professor change the *Execute* stage before even talking about issue?**
>
> S6 answers it: in the basic 5-stage pipeline a cache miss **blocks Execute** for everyone. That's a *structural* hazard, and "structural hazard supersedes data hazards". Every instruction stalls anyway, so you can't see any difference between in-order and OOO issue.
> S7: make EX **non-blocking** (separate, pipelined units). Now the **only** reason to stall is the issue policy, so the comparison is fair.

> [!IMPORTANT]
> 🛑 **STOP 1: Execute becomes non-blocking**
> ```
>  BEFORE: blocking EX                    AFTER: non-blocking EX (S11)
>  ┌──────────────┐                       ┌────────┬───────────┬───────────┐
>  │ one ALU/MEM  │ ← miss sits here,     │ Simple │ Complex   │ Mem       │
>  │   (blocks)   │   everyone waits      │  ALU   │ ALU (pipe)│ agen + D$ │
>  └──────────────┘                       └────────┴───────────┴───────────┘
>                                          a miss occupies only the Mem unit
> ```

![](img/ILP1/s009.png)
![](img/ILP1/s010.png)
![](img/ILP1/s011.png)

📍 Scalar = 1 fetch, 1 decode, **1 issue** per cycle, but several instructions can be *executing* at once.

![](img/ILP1/s012.png)

📍 Look at the stage box: **"Register Read / Issue" is ONE stage.**

> [!TIP]
> **❓ Why are Register Read and Issue the same stage here?** *(not stated in the slides, so explained here)*
>
> In-order, the issue decision is just "**are my sources ready?**". That's the scoreboard bit you look up **while reading the registers**. Only the oldest waiting instruction can ever issue, so there's nothing to choose between and no buffer needed. Merging them:
> - saves a pipeline stage (shorter pipeline = smaller branch-mispredict penalty), and
> - costs nothing, because there's only one candidate.
>
> The downside appears in Scenario 2: if the check fails, the instruction **sits in this stage** and blocks everyone behind it. That's why they get split later (STOP 4).

> [!TIP]
> **❓ Why must WAW stall in-order, but WAR is fine?** (S12)
>
> - **WAW:** the units have **different latencies**. A long `mul r3` issued first can finish *after* a short `add r3` issued later, so the old value lands last. Hence: stall if the destination is busy.
> - **WAR:** in-order issue means the older instruction has **already read** its registers before the younger one even issues. No risk.

![](img/ILP1/s013.png)

📍 RAW: `add r5,r3,r4` needs r3 from `mul r3,r1,r2` (still in Complex ALU) → stalls in RR.

![](img/ILP1/s014.png)

📍 WAW: `add r3,r4,r5` would finish before the multi-cycle `mul r3` → the mul's late write would win → stall.

![](img/ILP1/s015.png)

📍 WAR: `add r3,r6,r7` writes r3 after `add r5,r3,r4` read it. In order, the read already happened → OK.

**How to read the walkthrough slides:** the circle on the left = which instruction is in which stage. **Scoreboard** = 1 rdy bit per register (0 = a producer is in flight). **Register File** = values (`-` = being produced). Bottom table = timeline.

---

## Part 2 · Scenario 1: a miss, then **independent** instructions (S16–S27)

> [!NOTE]
> 🎯 **Hazard card: Scenario 1**
> ```
> i1: load r2, #0(r1)    ← D$ MISS (long)
> i2: add  r4, r3, #1    independent of i1
> i3: add  r6, r5, #2    independent of i1
> i4: add  r7, r6, #3    RAW r6 ← i3 (short, bypass)
> ```
> Does the miss hurt the in-order pipeline here?

![](img/ILP1/s016.png)
![](img/ILP1/s017.png)
![](img/ILP1/s018.png)
![](img/ILP1/s019.png)
![](img/ILP1/s020.png)

📍 C3: i1 in RR → ★ scoreboard **r2 = 0** (i1 will write it).

> [!TIP]
> **❓ Why clear the bit in RR, not when i1 writes back?**
> The bit means "a write is pending". It must be 0 **from the moment i1 commits to writing r2**, so that any younger reader that arrives next cycle already sees "not ready".

![](img/ILP1/s021.png)

📍 C4: ★ r4 = 0 (i2).

![](img/ILP1/s022.png)

📍 C5: **i1 misses** (`r2,@44 miss`). i2 executes anyway (non-blocking EX). ★ r6 = 0 (i3).

![](img/ILP1/s023.png)

📍 C6: ★ i2 writes **r4 = #34**. i4 in RR waits for r6, which comes by bypass.

![](img/ILP1/s024.png)

📍 C7: ★ i3 writes **r6 = #17**; i4 executes `r7,#17,#3`.

![](img/ILP1/s025.png)
![](img/ILP1/s026.png)
![](img/ILP1/s027.png)

📍 C10: ★ the miss returns, **r2 = #666**. i2–i4 finished long ago (C6–C8).
✅ **Nothing stalled.** Nobody needed r2, so in-order is fine here.

---

## Part 3 · Scenario 2: a miss, then a **dependent** instruction (S28–S38)

> [!NOTE]
> 🎯 **Hazard card: Scenario 2** (only i2 changed)
> ```
> i1: load r2, #0(r1)    ← D$ MISS
> i2: add  r4, r2, #1    ⚠ RAW r2 ← i1  (MUST wait)
> i3: add  r6, r5, #2    independent   (should NOT wait)
> i4: add  r7, r6, #3    RAW r6 ← i3
> ```

![](img/ILP1/s028.png)
![](img/ILP1/s029.png)
![](img/ILP1/s030.png)
![](img/ILP1/s031.png)

📍 C3: ★ r2 = 0.

![](img/ILP1/s032.png)

📍 C4: i2 in RR reads r2 → **rdy 0** → stalls.

![](img/ILP1/s033.png)

📍 C5: i1 misses; i2 still in RR.

![](img/ILP1/s034.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The in-order bottleneck (S34 red arrow at cycle 9, and S45)**
>
> | instr | stuck in | own reason to wait? |
> |---|---|---|
> | i2 | **RR** ×6 | ✅ RAW on the miss |
> | i3 | **DE** ×6 | ❌ none! |
> | i4 | **FE** ×6 | ❌ none! |
> ```
>     FE      DE      RR/Issue      EX
>    [i4] → [i3] → [ i2 ✋ ] ✗→ (units sit idle)
> ```
> i2's RAW stall becomes a **structural block** for everyone behind it. i2 waiting is correct; i3 and i4 waiting is the waste.

![](img/ILP1/s035.png)

📍 C10: ★ r2 = #666, bypassed into i2 → i2 executes `r4,#666,#1`.

![](img/ILP1/s036.png)

📍 C11: ★ r4 = #667.

![](img/ILP1/s037.png)

📍 C12: ★ r6 = #17.

![](img/ILP1/s038.png)

📍 C13: ★ r7 = #20. i3 and i4 only finished **after** the miss (WB at 12 and 13).

---

## Part 4 · Aside: the WAW rule in action (S39–S44)

> [!NOTE]
> 🎯 **Hazard card: WAW aside**
> ```
> iX: load r2, #0(r1)    ← MISS, writes r2
> iY: add  r2, r3, #1    ⚠ WAW on r2 with iX (iY does NOT read r2)
> ```

> [!TIP]
> **❓ Why is the professor showing this aside right here?**
> Scenario 2 showed a **RAW** stall. This shows the scoreboard also stalls on **WAW**: iY doesn't need iX's data at all, yet it waits for the whole miss. It previews "problem 2" of the OOO design (S65), where the same name clash hurts even more.

![](img/ILP1/s039.png)
![](img/ILP1/s040.png)

📍 C4: iY in RR sees **r2 = 0** ("pending producer in EX") → **stall on WAW**.

![](img/ILP1/s041.png)

📍 iY waits in RR through the whole miss (red arrow at cycle 9).

![](img/ILP1/s042.png)

> [!IMPORTANT]
> 🛑 **STOP 3: "Keep 0, for iY" (S42)**
>
> C10: iX writes back r2 = #666, but ★ scoreboard r2 **stays 0**. iY has issued and is now the **newest** producer of r2.
>
> | Event | Scoreboard r2 | Register r2 |
> |---|---|---|
> | iX in flight | 0 | – |
> | iY issues (C10) | 0 (now iY's) | – |
> | iX writes back | **stays 0** | #666 (temporary) |
> | iY writes back (C11) | **1** | **#34** ✅ |
>
> Rule: the bit goes to 1 only when the **latest** writer finishes.

![](img/ILP1/s043.png)
![](img/ILP1/s044.png)

---

## Part 5 · 🛑 The structural change: adding the Issue Queue (S45–S48)

![](img/ILP1/s045.png)
![](img/ILP1/s046.png)

> [!TIP]
> **❓ Why do we need a new buffer? Why not just let i3 skip i2 inside the RR stage?**
> S45 answers it: the problem is that the stalled i2 **occupies** the RR/Issue stage. A pipeline stage holds one instruction, so nothing can pass it. We need a place where stalled instructions can **wait out of the way**: the Issue Queue. S46: "stalled instructions do not impede instruction fetch".

> [!IMPORTANT]
> 🛑 **STOP 4: "Register Read / Issue" is split in two (S47–S48)**
> ```
>  IN-ORDER (S12)                    OUT-OF-ORDER version 1 (S47)
>  Fetch                             Fetch          ┐
>  Decode                            Decode         │ in-order front end
>  ┌───────────────────┐             Register Read  │
>  │Register Read/Issue│ ──split──►  Dispatch ──────┘ ← insert IN ORDER
>  └───────────────────┘             [ ISSUE QUEUE ]  ← stalled instrs wait HERE
>   a stall here                     Issue ─────────┐ ← remove OUT OF ORDER
>   blocks everyone                  Execute        │ out-of-order back end
>  Execute / Writeback               Writeback ─────┘
> ```
> | Change | Why |
> |---|---|
> | RR just **reads** operands; it never decides | so no instruction ever waits in RR, it always moves into the IQ |
> | New **Dispatch**: insert into the IQ **in order** | the front end stays simple |
> | New **Issue**: pick **any ready** entry | this is the out-of-order part |
> | Writeback **broadcasts a tag** into the IQ (dashed arrow, S48) | waiting entries learn their operand is ready ("wakeup") |
>
> The RAW stall moves **from blocking the pipeline to waiting on the side**.

![](img/ILP1/s047.png)

> [!TIP]
> **❓ Why insert in order but issue out of order?** *(explained here; the slide only states it)*
> Fetch and decode are naturally in program order, so dispatching in order is free. The *only* thing we gain by reordering is **when instructions execute**, so only Issue needs to be out of order. Keeping program order in the front end also matters later, because recovery (note 02) needs to know which instructions are older.

![](img/ILP1/s048.png)

📍 **IQ entry** = `v | dst tag | rs1 rdy | rs1 tag/value | rs2 rdy | rs2 tag/value`. rdy = 1 → holds the **value**; rdy = 0 → holds the **tag** to wait for.

> [!TIP]
> **❓ Why keep Register Read *before* the IQ, so the IQ stores values?** *(explained here)*
> Operands that are already ready are read once in RR and travel with the instruction. Missing ones arrive later by the bypass when the tag matches. At Issue the instruction already has everything, so there's no register-file read between Issue and Execute.
>
> **Wakeup** = compare the broadcast tag against every waiting source and flip `0 → 1` (shown as **0>1** on the slides). **Select** = pick one ready entry per cycle (scalar).

---

## Part 6 · Scenario 2 again, now with the IQ (S49–S62)

> [!NOTE]
> 🎯 **Hazard card: same program as Scenario 2**
> ```
> i1: load r2, #0(r1)    ← MISS
> i2: add  r4, r2, #1    RAW r2 ← i1 → will PARK in the IQ
> i3: add  r6, r5, #2    independent → should go AROUND i2
> i4: add  r7, r6, #3    RAW r6 ← i3
> ```

![](img/ILP1/s049.png)
![](img/ILP1/s050.png)
![](img/ILP1/s051.png)
![](img/ILP1/s052.png)
![](img/ILP1/s053.png)

📍 C5: i1 enters the IQ with both sources ready (`r2 | 1 #0 | 1 #44`) → issues.

![](img/ILP1/s054.png)

📍 C6: ★ **i2 enters the IQ with `rs1 rdy = 0, tag r2`** (grey cell). The pipeline does **not** stop: i3 is right behind.

![](img/ILP1/s055.png)

📍 C7: i1 misses. IQ holds **i2 (not ready)** and **i3 (ready)**.

![](img/ILP1/s056.png)

> [!IMPORTANT]
> 🛑 **STOP 5: The first out-of-order issue (S56, cycle 8)**
>
> **i3 issues before the older i2.** i3 broadcasts **r6** → ★ i4's `rs1 0>1`.
> ```
> IQ at C8        v  dst  rs1          rs2
>  i4             1  r7   0>1 r6 ★     1 #3    ← woken by i3
>  i2             1  r4   0   r2       1 #1    ← still waiting on the miss
>  i3 → issued    0  r6   1  #15       1 #2
> ```
> This is the whole point: **younger independent work flows past an older stalled instruction.**

![](img/ILP1/s057.png)

📍 C9: ★ r6 = #17 (i3). i4 executes `r7,#17,#3`.

![](img/ILP1/s058.png)

📍 C10: ★ r7 = #20 (i4). **The miss is still outstanding.**

![](img/ILP1/s059.png)

📍 C11: tag **r2** is broadcast (the load is about to return) → ★ i2 `rs1 0>1`.

![](img/ILP1/s060.png)
![](img/ILP1/s061.png)
![](img/ILP1/s062.png)

📍 C12: ★ r2 = #666, i2 executes. C13: ★ r4 = #667. IQ empty.

> [!IMPORTANT]
> 🛑 **STOP 6: Compare the two timelines (S38 vs S62)**
>
> | | in-order (S38) | OOO v1 (S62) |
> |---|---|---|
> | i1 WB | 10 | 12 |
> | i2 WB | 11 | 13 |
> | **i3 WB** | 12 | **9** ✅ |
> | **i4 WB** | 13 | **10** ✅ |
> | last done | 13 | 13 |

> [!TIP]
> **❓ Both end at cycle 13, so where's the win?**
> - OOO has **2 extra stages** (Dispatch, Issue), so the load returns 2 cycles later.
> - But i3 and i4 finished **3 cycles earlier, during the miss**. With only 4 instructions that's hidden. In a real program, hundreds of independent instructions follow: in-order freezes all of them for the full miss (100+ cycles), OOO keeps executing them.
> - The gain is **latency tolerance**: S46's "tolerate long latencies, exploit ILP".

---

## Part 7 · 🛑 Two problems with version 1 (S63–S66)

### Problem 1: no way to undo

> [!NOTE]
> 🎯 **Hazard card: S64 (i2 is now a BRANCH)**
> ```
> i1: load r2, #0(r1)    ← MISS, returns #666
> i2: bnez r2, i7        depends on i1; PREDICTED not-taken
> i3: add  r6, r5, #2    fetched because of that prediction → speculative
> i4: add  r7, r6, #3    speculative
> ```

![](img/ILP1/s063.png)

> [!TIP]
> **❓ Why does the professor call younger instructions "speculative"?** (S63)
> Each one *assumes* everything older will turn out fine: older branches were predicted correctly, older instructions won't raise exceptions, older loads got the right data. Until those older instructions finish, the younger ones might be on the wrong path.

![](img/ILP1/s064.png)

> [!IMPORTANT]
> 🛑 **STOP 7: "Can't squash i3, i4: they are long gone" (S64)**
> ```
> cycle:   9         10       ...        12
>        i3 WB     i4 WB              i2 EX: #666 != 0 → TAKEN → MISPREDICT!
>        r6=#17    r7=#20
>          ▼         ▼
>   Register File already overwritten. Old r6 (#-7), r7 (#345)? Gone ✗
> ```
> Younger instructions wrote the **only copy** of the state. The same problem happens for:
> | Detected late | Example |
> |---|---|
> | mispredicted branch | above |
> | exception in an older instruction | i1 page-faults → i3 and i4 should never have happened |
> | load misspeculation | a load ran before an older store to the same address |
>
> **Need:** keep younger results **somewhere temporary** until everything older is confirmed → the **ROB** (note 02).

### Problem 2: WAR/WAW push us back to in-order

> [!NOTE]
> 🎯 **Hazard card: S66**
> ```
> i1: load r2, #0(r1)    ← MISS, writes r2
> i2: add  r4, r2, #1    RAW r2 ← i1 (wants i1's r2)
> i3: add  r2, r5, #2    ⚠ WAW with i1, ⚠ WAR with i2
> i4: add  r7, r2, #3    RAW r2 ← i3 (wants i3's r2)
> ```

![](img/ILP1/s065.png)

> [!TIP]
> **❓ In-order only needed a WAW stall. Why is it worse now?**
> In-order, WAR was impossible (S12). Now i3 can execute **before** i2, so a younger writer can overwrite a value an older reader still needs. S65: version 1 must stall i3 in RR until i1 executes. S66 shows what goes wrong if it doesn't.

![](img/ILP1/s066.png)

> [!IMPORTANT]
> 🛑 **STOP 8: One name, two producers (S66)**
> ```
>            broadcast "r2"
>   i3 ────────────┬──────────► i4 rs1 0>1   ✅ correct (RAW, wants i3)
>                  └──────────► i2 rs1 0>1   ❌ WRONG (wants i1's r2): WAR violation
>   later: i1 writes r2 = #666 → overwrites i3's newer r2 ❌ WAW violation
> ```
> The tag "r2" is **ambiguous**. The scoreboard has one bit per architectural register, so it can say "r2 is busy" but not *which* r2.
> **Need:** a **unique name per producer** → register renaming with ROB tags (note 02): i1 → rob3, i3 → rob5.

---

## 30-second recap

| Step | Structure | Fixed | Still broken |
|---|---|---|---|
| Non-blocking EX | pipelined units | a miss no longer blocks EX | a RAW stall blocks everyone |
| + Issue Queue | RR → Dispatch → **IQ** → Issue, tag wakeup | independent instrs go around | ① can't undo ② WAR/WAW stall |
| + ROB & renaming ([02](02_ROB_Renaming_Walkthrough.md)) | ROB, RMT, ARF | ① and ② | – |

**Quick check** (answers hidden):

<details><summary>1. In Scenario 2 in-order, why does i4 stall although it only depends on i3?</summary>

i2 occupies RR/Issue (RAW on the miss), so i3 can't enter RR and i4 can't move. It's a structural block, not a data dependence.
</details>

<details><summary>2. In the WAW aside, why does r2's scoreboard bit stay 0 after iX writes back?</summary>

iY is the newest producer. Setting the bit to 1 would let a later reader take iX's stale #666.
</details>

<details><summary>3. Why can't version 1 recover from a mispredicted branch?</summary>

Younger instructions already overwrote the register file, and no older copy exists.
</details>
