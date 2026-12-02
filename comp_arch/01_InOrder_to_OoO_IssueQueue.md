# 01 · From In-Order to Out-of-Order: slide-by-slide

> ILP1 slides 1–66 · Prof. Rotenberg, ECE 463/563
> Read the slides like a flipbook. Slides with nothing new are folded away; click to open them.

[← Index](README.md) · Next: [02 ROB & Renaming →](02_ROB_Renaming_Walkthrough.md)

### How this page is marked

| Marker | Means |
|---|---|
| 🎯 **Hazard card** | Program + who depends on whom. Repeated at every section so you never lose track |
| 📍 | One line under a slide: which instruction/hazard to look at |
| 🛑 **STOP** | A critical point: the structure changes or a problem appears. Read this one |
| ▶ *Deeper discussion* | Optional dropdown with the "why", for when you've forgotten |

### The storyline in one picture

```
 ① In-order pipeline          ② Add an Issue Queue           ③ Add ROB + renaming (note 02)
 ────────────────────         ─────────────────────          ──────────────────────────────
 1 stalled instr              independent instrs go          WAR/WAW gone,
 blocks EVERYONE  ──────────► around the stalled one ──────► mispredictions recoverable
                              BUT: can't undo mistakes,
                                   WAR/WAW still stall
```

---

## Part 1 · Setting the stage (S2–S12)

![](img/ILP1/s002.png)

- **Issue** = send an instruction to execute once all its sources are ready. This whole deck is about **when** we may issue.

<details><summary>Slides 3–5: outline, ISA key, hazard review (click)</summary>

<img src="img/ILP1/s003.png" width="700">
<img src="img/ILP1/s004.png" width="700">
<img src="img/ILP1/s005.png" width="700">

| Hazard | Example | Real? |
|---|---|---|
| **RAW** (read after write) | `add r1,..` → `add ..,r1,..` | ✅ true data flow, must wait |
| **WAW** (write after write) | `add r1,..` → `add r1,..` | ❌ only a name clash |
| **WAR** (write after read) | `add ..,r2,..` → `add r2,..` | ❌ only a name clash |
</details>

![](img/ILP1/s006.png)
![](img/ILP1/s007.png)
![](img/ILP1/s008.png)

> [!IMPORTANT]
> 🛑 **STOP 1: Why does the professor first change the *Execute* stage? (S6–S7)**
>
> In the classic 5-stage pipeline, a missing load **blocks the Execute stage** for everyone. That is a **structural** hazard, and it hides everything else.
>
> ```
>  BEFORE (blocking EX)                     AFTER (non-blocking EX)
>  ┌──────────────┐                          ┌─────────┬─────────┬──────────┐
>  │  one ALU/MEM │ ← miss sits here,         │ Simple  │ Complex │ Mem(agen,│
>  │  (blocks)    │   nobody else can use it  │  ALU    │ ALU(pipe│  D$)     │
>  └──────────────┘                          └─────────┴─────────┴──────────┘
>                                             a miss occupies only the Mem unit
> ```
> Once EX never blocks, **the only thing that can stall an instruction is the issue policy**. Now in-order vs out-of-order can be compared fairly.

![](img/ILP1/s009.png)
![](img/ILP1/s010.png)
![](img/ILP1/s011.png)

- 📍 Scalar = 1 fetch, 1 decode, **1 issue** per cycle. Several instructions can still be *executing* at once in pipelined units.

![](img/ILP1/s012.png)

- 📍 Note the box: **"Register Read / Issue" is ONE stage**. Remember this; it gets split later (STOP 4).
- The three issue rules for the in-order pipeline:

| Hazard | Rule | Why |
|---|---|---|
| RAW | stall if a source is not ready | need the value |
| WAW | stall if the **destination is busy** | units have different latencies, so an older long write could land **after** a younger short one |
| WAR | nothing | in-order: the older read always happens first |

<details><summary>Slides 13–15: RAW / WAW / WAR examples (click)</summary>

<img src="img/ILP1/s013.png" width="700">

📍 RAW: `add r5,r3,r4` needs r3 from `mul r3,r1,r2` (still in Complex ALU) → stalls in RR.

<img src="img/ILP1/s014.png" width="700">

📍 WAW: `add r3,r4,r5` writes r3 like the `mul`. A 1-cycle add would finish **before** the multi-cycle mul, and the mul would then overwrite it → stall.

<img src="img/ILP1/s015.png" width="700">

📍 WAR: `add r3,r6,r7` writes r3 after `add r5,r3,r4` reads it. In order, the read already happened → OK.
</details>

### How to read the walkthrough slides
| Where | What |
|---|---|
| Left column | pipeline stages; the circle = which instruction is in it |
| **Scoreboard** (middle) | 1 rdy bit per register. **0 = a producer is in flight** |
| **Register File** (right) | values. `-` = being produced |
| Arrow from Writeback | value + tag broadcast |
| Bottom table | timeline |
| ★ | what changed on this slide |

---

## Part 2 · Scenario 1: a miss, then **independent** instructions (S16–S27)

> [!NOTE]
> 🎯 **Hazard card: Scenario 1**
> ```
> i1: load r2, #0(r1)    ← D$ MISS (long)
> i2: add  r4, r3, #1    independent of i1
> i3: add  r6, r5, #2    independent of i1
> i4: add  r7, r6, #3    RAW on r6 ← i3 (short, just bypass)
> ```
> **Question:** does the miss hurt the in-order pipeline here?

![](img/ILP1/s016.png)

<details><summary>Slides 17–26: cycle-by-cycle (click to flip)</summary>

<img src="img/ILP1/s017.png" width="700"> <img src="img/ILP1/s018.png" width="700">
<img src="img/ILP1/s019.png" width="700">

<img src="img/ILP1/s020.png" width="700">

📍 C3: i1 in RR → ★ scoreboard **r2 = 0** (i1 will write it).

<img src="img/ILP1/s021.png" width="700">

📍 C4: i2 in RR → ★ **r4 = 0**.

<img src="img/ILP1/s022.png" width="700">

📍 C5: **i1 misses** (`r2,@44 miss`). i2 executes anyway (non-blocking EX). ★ r6 = 0 for i3.

<img src="img/ILP1/s023.png" width="700">

📍 C6: ★ i2 writes back **r4 = #34**. i4 in RR waits for r6, which arrives by bypass.

<img src="img/ILP1/s024.png" width="700">

📍 C7: ★ i3 writes **r6 = #17**. i4 executes `r7,#17,#3`.

<img src="img/ILP1/s025.png" width="700"> <img src="img/ILP1/s026.png" width="700">
</details>

![](img/ILP1/s027.png)

- 📍 C10: ★ the miss finally returns, **r2 = #666**. i2–i4 were done long ago (C6–C8).
- ✅ **Result: nothing stalled.** None of i2–i4 needed r2, so in-order issue is fine here.

---

## Part 3 · Scenario 2: a miss, then a **dependent** instruction (S28–S38)

> [!NOTE]
> 🎯 **Hazard card: Scenario 2** (only i2 changed!)
> ```
> i1: load r2, #0(r1)    ← D$ MISS
> i2: add  r4, r2, #1    ⚠ RAW on r2 ← i1   (MUST wait for the miss)
> i3: add  r6, r5, #2    independent        (should NOT have to wait)
> i4: add  r7, r6, #3    RAW on r6 ← i3     (short)
> ```

![](img/ILP1/s028.png)

<details><summary>Slides 29–33: cycles 1–5 (click)</summary>

<img src="img/ILP1/s029.png" width="700"> <img src="img/ILP1/s030.png" width="700">
<img src="img/ILP1/s031.png" width="700">

📍 C3: ★ r2 = 0 (i1 in flight).

<img src="img/ILP1/s032.png" width="700">

📍 C4: i2 in RR reads r2 → **rdy = 0** → stalls.

<img src="img/ILP1/s033.png" width="700">

📍 C5: i1 misses. i2 is still in RR.
</details>

![](img/ILP1/s034.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The in-order bottleneck (S34, red arrow at cycle 9; then S45)**
>
> Look at the timeline at cycle 9:
> | instr | stuck in | its own reason to wait? |
> |---|---|---|
> | i2 | **RR** (RR RR RR RR RR RR) | ✅ yes, RAW on the miss |
> | i3 | **DE** (DE DE DE DE DE) | ❌ none, it's independent! |
> | i4 | **FE** (FE FE FE FE FE) | ❌ none |
>
> ```
>      FE      DE      RR/Issue     EX
>     [i4] → [i3] → [ i2 ✋ ] ✗→ (idle units)
>                      ▲
>          i2's RAW stall turns the RR stage into a STRUCTURAL block for everyone behind it
> ```
> **i2 waiting is correct. i3 and i4 waiting is the waste.** That waste is what the Issue Queue removes.

<details><summary>Slides 35–37: the miss returns and everything drains (click)</summary>

<img src="img/ILP1/s035.png" width="700">

📍 C10: ★ r2 = #666 written back, bypassed into i2 → i2 executes `r4,#666,#1`.

<img src="img/ILP1/s036.png" width="700">

📍 C11: ★ r4 = #667.

<img src="img/ILP1/s037.png" width="700">

📍 C12: ★ r6 = #17.
</details>

![](img/ILP1/s038.png)

- 📍 C13: ★ r7 = #20. Everyone finished **only after** the miss: i3 WB at 12, i4 WB at 13.

---

## Part 4 · Aside: the WAW rule in action (S39–S44)

> [!NOTE]
> 🎯 **Hazard card: WAW aside**
> ```
> iX: load r2, #0(r1)    ← MISS, writes r2
> iY: add  r2, r3, #1    ⚠ WAW on r2 with iX (does NOT read r2!)
> ```

![](img/ILP1/s039.png)
![](img/ILP1/s040.png)

- 📍 C4: iY in RR sees **r2 rdy = 0** ("already 0: pending producer in EX") → **stall on WAW**, even though iY doesn't need iX's value.

![](img/ILP1/s041.png)

- 📍 iY sits in RR during the whole miss (red arrow at cycle 9).

![](img/ILP1/s042.png)

> [!IMPORTANT]
> 🛑 **STOP 3: "Keep 0, for iY" (S42)**
>
> C10: iX writes back r2 = #666, but ★ the scoreboard bit for r2 **stays 0**. iY has now issued and is the **newest producer** of r2. The bit belongs to the newest producer.
>
> | Event | Scoreboard r2 | Register r2 |
> |---|---|---|
> | iX issues | 0 | – |
> | iY issues (C10) | 0 (now "owned" by iY) | – |
> | iX writes back | **stays 0** | #666 (temporary) |
> | iY writes back (C11) | **1** | **#34** ✅ final |
>
> Rule: set rdy = 1 only when the **latest** writer of that register writes back.

![](img/ILP1/s043.png)
![](img/ILP1/s044.png)

---

## Part 5 · 🛑 The structural change: adding the Issue Queue (S45–S48)

![](img/ILP1/s045.png)
![](img/ILP1/s046.png)

> [!IMPORTANT]
> 🛑 **STOP 4: The "Register Read / Issue" stage is split in two (S47–S48)**
>
> ```
>  IN-ORDER (S12)                       OUT-OF-ORDER version 1 (S47)
>  ──────────────                       ─────────────────────────────
>  Fetch                                Fetch          ┐
>  Decode                               Decode         │ in-order
>  ┌─────────────────────┐              Register Read  │ front end
>  │ Register Read/Issue │   ──split──► Dispatch ──────┘ ← insert IN ORDER
>  └─────────────────────┘              ┌──────────────┐
>   (a stall here blocks                │ ISSUE QUEUE  │ ← stalled instrs WAIT HERE,
>    everything behind it)              └──────────────┘   out of the way
>                                       Issue ─────────┐ ← remove OUT OF ORDER
>  Execute                              Execute        │ out-of-order
>  Writeback                            Writeback ─────┘ back end
> ```
>
> **What changed and why**
> | Change | Why |
> |---|---|
> | RR no longer **decides** issue; it just reads ready operands | So an instruction never **waits** in RR. It always moves on into the IQ |
> | New **Dispatch** stage puts instructions into the IQ **in order** | Front end stays simple and in program order |
> | New **Issue** stage picks **any ready** IQ entry | That is the out-of-order part |
> | Writeback **broadcasts the tag** into the IQ (dashed "tag (wakeup)" arrow, S48) | Waiting entries learn their operand is ready |
>
> Net effect: i2's RAW stall moves **from the pipeline (blocking) into the IQ (parked on the side)**.

![](img/ILP1/s047.png)
![](img/ILP1/s048.png)

- 📍 **IQ entry** = `v | dst tag | rs1 rdy | rs1 tag/value | rs2 rdy | rs2 tag/value`.
  - rdy = 1 → the field holds the **value**.
  - rdy = 0 → it holds the **tag** (register name) to wait for.

<details><summary>▶ Deeper discussion: wakeup and select, and why the IQ stores values</summary>

- **Wakeup:** when a producer is about to write back, its destination tag is broadcast. Every IQ entry compares its not-ready source tags to it, and on a match flips `rdy 0 → 1` (the **0>1** you see in the slides). The value arrives via the bypass.
- **Select:** each cycle, among entries with both sources ready, pick one (scalar) to issue, usually the oldest.
- **Why store values in the IQ?** The register might get overwritten later. Capturing the value at RR/dispatch (or from the bypass) means the entry doesn't need to read the register file again at issue. *(Another design, a "physical register file", reads at issue instead. Not this course's version.)*
- **Why dispatch in order?** Fetch and decode are naturally in order, and later (note 02) recovery needs program order. Only the **issue** decision needs to be out of order.
</details>

---

## Part 6 · Scenario 2 again, now with the IQ (S49–S62)

> [!NOTE]
> 🎯 **Hazard card: same program as Scenario 2**
> ```
> i1: load r2, #0(r1)    ← MISS
> i2: add  r4, r2, #1    RAW r2 ← i1  → will PARK in the IQ
> i3: add  r6, r5, #2    independent  → should go AROUND i2
> i4: add  r7, r6, #3    RAW r6 ← i3
> ```

<details><summary>Slides 49–53: cycles 1–5, filling the pipeline (click)</summary>

<img src="img/ILP1/s049.png" width="700"> <img src="img/ILP1/s050.png" width="700">
<img src="img/ILP1/s051.png" width="700"> <img src="img/ILP1/s052.png" width="700">

<img src="img/ILP1/s053.png" width="700">

📍 C5: i1 enters the IQ with both sources ready (`r2 | 1 #0 | 1 #44`) → issues.
</details>

![](img/ILP1/s054.png)

- 📍 C6: ★ **i2 enters the IQ with `rs1 rdy = 0, tag r2`** (grey cell). It's waiting for i1. **The pipeline does NOT stop**: i3 dispatches behind it.

![](img/ILP1/s055.png)

- 📍 C7: i1 misses. IQ now holds **i2 (not ready)** and **i3 (ready)**.

![](img/ILP1/s056.png)

> [!IMPORTANT]
> 🛑 **STOP 5: The first out-of-order issue (S56, cycle 8)**
>
> 📍 **i3 issues before i2**, even though i2 is older. i3 broadcasts **r6** → ★ i4's `rs1: 0>1`.
> ```
> IQ at C8          v  dst  rs1          rs2
>  i4               1  r7   0>1 r6 ★     1 #3     ← woken by i3
>  i2               1  r4   0   r2       1 #1     ← still waiting on the miss
>  i3 → issued      0  r6   1  #15       1 #2
> ```
> This is the whole point of the IQ: **younger, independent work flows past an older, stalled instruction.**

<details><summary>Slides 57–58: i3 and i4 finish during the miss (click)</summary>

<img src="img/ILP1/s057.png" width="700">

📍 C9: ★ r6 = #17 (i3 WB). i4 executes `r7,#17,#3`.

<img src="img/ILP1/s058.png" width="700">

📍 C10: ★ r7 = #20 (i4 WB). **The miss is still outstanding.**
</details>

![](img/ILP1/s059.png)

- 📍 C11: tag **r2** broadcast (the load is about to return) → ★ i2's `rs1: 0>1`.

![](img/ILP1/s060.png)
![](img/ILP1/s061.png)
![](img/ILP1/s062.png)

- 📍 C12: ★ r2 = #666, i2 executes. C13: ★ r4 = #667. IQ empty.

> [!IMPORTANT]
> 🛑 **STOP 6: Compare the two timelines (S38 vs S62)**
>
> | | in-order (S38) | OOO v1 (S62) |
> |---|---|---|
> | i1 WB (miss returns) | 10 | 12 |
> | i2 WB | 11 | 13 |
> | **i3 WB** | 12 | **9** ✅ |
> | **i4 WB** | 13 | **10** ✅ |
> | Last instruction done | 13 | 13 |
>
> <details><summary>▶ "Both end at 13, so where's the win?"</summary>
>
> - OOO has **2 extra stages** (Dispatch, Issue), so the load itself returns 2 cycles later (12 vs 10).
> - But i3 and i4 finished **3 cycles earlier**, *during* the miss. With 4 instructions that's hidden. In a real program there are hundreds more independent instructions behind i4: in-order freezes them all for the whole miss, OOO keeps executing them.
> - So the gain is **latency tolerance**: work overlaps with the miss. Real misses are 100+ cycles, not 5.
> </details>

---

## Part 7 · 🛑 Two problems with version 1 (S63–S66)

### Problem 1: no way to undo (S63–S64)

> [!NOTE]
> 🎯 **Hazard card: S64 (i2 is now a BRANCH)**
> ```
> i1: load r2, #0(r1)    ← MISS, returns #666
> i2: bnez r2, i7        ⚠ depends on i1; PREDICTED not-taken
> i3: add  r6, r5, #2    fetched because of that prediction (speculative!)
> i4: add  r7, r6, #3    speculative
> ```

![](img/ILP1/s063.png)
![](img/ILP1/s064.png)

> [!IMPORTANT]
> 🛑 **STOP 7: "Can't squash i3, i4: they are long gone" (S64)**
>
> ```
> cycle:   9        10        ...        12               13
>        i3 WB    i4 WB                i2 EX:
>        r6=#17   r7=#20               #666 != 0 → TAKEN → MISPREDICT!
>          │        │                       │
>          ▼        ▼                       ▼
>     Register File already overwritten.  Old r6 (#-7) and r7 (#345)? Gone. ✗
> ```
> Younger instructions wrote the **only copy** of the state. There's nothing to roll back to. The same problem happens for:
> | Late-detected event | Example |
> |---|---|
> | Mispredicted branch | above |
> | Exception in an older instruction | i1 page-faults → i3/i4 must not have happened |
> | Load misspeculation | a load ran before an older store to the same address |
>
> **What's needed:** keep younger results **somewhere temporary** until everything older is known to be fine → the **ROB** (note 02).

### Problem 2: WAR/WAW push us back to in-order (S65–S66)

> [!NOTE]
> 🎯 **Hazard card: S66**
> ```
> i1: load r2, #0(r1)    ← MISS, writes r2
> i2: add  r4, r2, #1    RAW r2 ← i1   (wants i1's r2!)
> i3: add  r2, r5, #2    ⚠ WAW with i1 (both write r2)  ⚠ WAR with i2 (i2 reads r2)
> i4: add  r7, r2, #3    RAW r2 ← i3   (wants i3's r2)
> ```

![](img/ILP1/s065.png)
![](img/ILP1/s066.png)

> [!IMPORTANT]
> 🛑 **STOP 8: One name, two producers (S66)**
>
> If i3 is NOT stalled, it executes and broadcasts tag **"r2"**:
> ```
>            broadcast "r2"
>   i3 ────────────┬───────────────► i4 rs1 0>1   ✅ correct (RAW, wants i3)
>                  └───────────────► i2 rs1 0>1   ❌ WRONG   (wants i1's r2: WAR violation)
>
>   later: i1 writes back r2 = #666 → overwrites i3's newer r2  ❌ (WAW violation)
> ```
> The tag "r2" is **ambiguous**: it names two different producers. Version 1's only safe option is to **stall i3 in RR until i1 executes**, which is in-order behaviour again.
>
> **What's needed:** give every producer a **unique name** → **register renaming** with ROB tags (note 02).

<details><summary>▶ Deeper discussion: why the scoreboard can't fix this</summary>

The scoreboard has **one bit per architectural register**. It can say "r2 is busy" but not "*which* r2". Once two writers of r2 are in flight, any broadcast of "r2" is ambiguous. Renaming in note 02 replaces "r2" with "rob3" (i1) and "rob5" (i3), so i2 waits for rob3 and i4 waits for rob5, and there's no confusion.
</details>

---

## 30-second recap

| Step | Structure | Fixed | Still broken |
|---|---|---|---|
| Non-blocking EX | pipelined FUs | structural stall on a miss | RAW stall blocks everyone (in-order issue) |
| + Issue Queue | RR → Dispatch → **IQ** → Issue, tag wakeup | independent instrs go around stalled ones | ① can't undo speculation ② WAR/WAW force a stall |
| + ROB & renaming ([02](02_ROB_Renaming_Walkthrough.md)) | ROB, RMT, ARF | ① and ② | – |

<details><summary>Quick check 1: in Scenario 2 in-order, why does i4 stall although it only depends on i3?</summary>
Because i2 occupies the RR/Issue stage (RAW on the miss). i3 can't enter RR, so i4 can't move either. It's a structural block, not a data dependence.
</details>

<details><summary>Quick check 2: what does Writeback broadcast, and who listens?</summary>
The destination tag (plus the value on the bypass). Every IQ entry with a not-ready source compares tags and flips rdy 0→1 on a match.
</details>

<details><summary>Quick check 3: in the WAW aside, why does r2's scoreboard bit stay 0 after iX writes back?</summary>
iY is now the newest producer of r2. Setting it to 1 would let a later reader take iX's stale #666 instead of waiting for iY's #34.
</details>
