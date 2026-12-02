# 02 · ROB + Register Renaming: slide-by-slide

> ILP1 slides 67–94. This fixes both problems from the end of [01](01_InOrder_to_OoO_IssueQueue.md).

[← 01](01_InOrder_to_OoO_IssueQueue.md) · [Index](README.md) · [03 →](03_Recovery_Exceptions_Checkpoints.md)

| Marker | Means |
|---|---|
| 🎯 **Hazard card** (blue) | program + dependences |
| 📍 | where to look on the slide (★ = changed) |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

---

## Part 1 · The idea (S67–S69)

![](img/ILP1/s067.png)

> [!TIP]
> **❓ Why does one structure solve *both* problems from note 01?**
> - Problem 1 (can't undo): results go into the ROB first, a **temporary** place. They only reach the real registers when it's safe.
> - Problem 2 (WAR/WAW): each ROB entry has a unique number. Use that number as the destination's **new name** → no two in-flight producers share a name.
> One table, two jobs: **holding** speculative results and **naming** them.

![](img/ILP1/s068.png)

📍 The old register file is split in two:

| | ARF | ROB |
|---|---|---|
| holds | **committed** values ("as if in-order") | **speculative** values |
| versions per register | exactly 1 | many (one per in-flight writer) |
| updated at | **Retire** | Writeback |
| on a mistake | keep (it's correct) | throw away |

📍 ROB = circular FIFO in **program order**: **H**ead = oldest, **T**ail = next free entry.

![](img/ILP1/s069.png)

> [!IMPORTANT]
> 🛑 **STOP 1: Two new stages, one new table** (compare with S47 in note 01)
> ```
>  OOO v1 (note 01)               OOO + ROB (S69)
>  Fetch                          Fetch
>  Decode                         Decode
>                       + NEW →   Rename      ← RMT: give the destination a ROB tag, translate sources
>  Register Read                  Register Read  (from the ARF, or the ROB if done)
>  Dispatch → IQ → Issue          Dispatch → IQ → Issue
>  Execute                        Execute
>  Writeback → Register File      Writeback → ROB (not the ARF!)
>                       + NEW →   Retire      ← oldest done instr copies ROB → ARF, in order
> ```
> **RMT (Rename Map Table)**: one row per architectural register: `valid` + `ROB tag` of its **newest in-flight writer**.
> valid = 0 → "read me from the ARF".

> [!TIP]
> **❓ Why must Rename come *before* Register Read?**
> Register Read needs to know **where** each source lives (ARF, or which ROB entry). Only the RMT knows that, so rename first and read second.

### How to read every walkthrough slide
| Where | What |
|---|---|
| Left column | stages; circle = which instruction |
| Top middle | **RMT** |
| Middle | **IQ** |
| Right | **ARF** (changes only at Retire) |
| Bottom right | **ROB** with **H** and **T** arrows |
| Bottom strip | timeline |
| ★ | what changed |

### The 3 rules
1. **Rename:** take ROB entry at T (T++). Sources read the RMT. Then RMT[dest] = my tag.
2. **Writeback:** value → **ROB** entry, rdy = 1, broadcast the tag.
3. **Retire (head only, if rdy):** copy to the ARF. Clear RMT[dest] **only if it still points at me**. H++.

---

## Part 2 · Walkthrough: the ROB tolerates a miss (S70–S88)

> [!NOTE]
> 🎯 **Hazard card** (same shape as problem 2 in note 01)
> ```
> i1: load r2, #0(r1)   ← D$ MISS, returns #0
> i2: bnez r2, i7       RAW r2 ← i1 · predicted NOT taken
> i3: add  r2, r5, #2   ⚠ WAW with i1 (both write r2) · ⚠ WAR with i2 (i2 reads r2)
> i4: add  r7, r2, #3   RAW r2 ← i3 (NOT i1!)
> i5: add  r4, r2, r7   RAW r2 ← i3, RAW r7 ← i4
> ```
> Watch for: i3 must **not** be stalled this time, and i4 must get **i3's** r2.

![](img/ILP1/s070.png)

📍 Start: RMT all 0, ROB empty, **H = T = rob3**. ARF r1 = #44, r5 = #15.

![](img/ILP1/s071.png)
![](img/ILP1/s072.png)

📍 **C3, i1 renamed:** ★ RMT **r2 → rob3** · ROB rob3 = `dst r2, rdy 0, pc i1` · T → rob4.
r1 has valid = 0, so it will come from the ARF: renamed form `rob3, #0, r1`.

![](img/ILP1/s073.png)

📍 **C4, i2 renamed:** source r2 → RMT says **rob3** → `rob4, rob3, #0`. i2 is now tied to i1 **by tag**.
i1 reads r1 = **#44** from the ARF.

> [!TIP]
> **❓ i2 has no destination register. Why does it still get a ROB entry?**
> Every instruction must retire in program order, and a branch is exactly the kind of instruction we may need to recover at (Part 3). The ROB is the program-order list, so everyone gets a spot.

![](img/ILP1/s074.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The WAW/WAR disappear right here (S74, cycle 5)**
>
> i3 is renamed: destination r2 gets **rob5**. ★ RMT **r2: rob3 → rob5**.
> ```
>              before (v1, note 01)          now (with renaming)
>   i1 writes      "r2"                          rob3
>   i2 reads       "r2"  ← ambiguous!            rob3   (fixed at i2's rename, C4)
>   i3 writes      "r2"                          rob5
>   i4 reads       "r2"  ← ambiguous!            rob5   (will read RMT after C5)
> ```
> - **WAW gone:** i1 and i3 write different places (rob3 vs rob5).
> - **WAR gone:** i2 already holds tag rob3, so i3's write to rob5 can't disturb it.
> - So i3 **doesn't stall**, unlike version 1 (S65).

> [!TIP]
> **❓ Why rename sources *before* the destination?**
> For `add r2, r2, #1`, the source must mean the **old** r2. If you updated RMT[r2] first, the instruction would wait on itself.

![](img/ILP1/s075.png)

📍 **C6, i4 renamed:** r2 → **rob5** ✅ (i3, not i1). ★ RMT **r7 → rob6**. i1 sits in the IQ, ready.

![](img/ILP1/s076.png)
![](img/ILP1/s077.png)

📍 **C7–8:** i1 computes its address and **misses** (`rob3, @44 miss`). IQ: i2 waits on rob3, i3 ready.

![](img/ILP1/s078.png)

📍 **C9:** i3 executes → broadcasts **rob5** → ★ i4 `rs1 0>1`. i5 fetched.

![](img/ILP1/s079.png)

📍 **C10:** ★ i3 writeback → **ROB rob5 = #17**, rdy 1. **The ARF does not change.** i4 executes with #17 (bypass).

![](img/ILP1/s080.png)

📍 **C11:** ★ ROB rob6 = **#20** (i4). i5 renamed `rob7, rob5, rob6`, ★ RMT **r4 → rob7**.
i3 is done but **can't retire**: H is still rob3 (the missing load).

> [!TIP]
> **❓ i3 is finished. Why make it wait for i1?**
> If i3 updated the ARF now and i1 later faulted (or i2 turned out mispredicted), the ARF would hold a value from an instruction that "never happened". Retiring in order keeps the ARF always equal to a correct in-order state, so recovery is just "throw away the ROB".

![](img/ILP1/s081.png)

📍 **C12:** i5 reads #17 and #20 **out of the ROB** (done, not retired). The rob3 tag is broadcast → i2 wakes.

> Three sources of operands, all seen in this walkthrough: **ARF** (i1's r1, C4) · **bypass** (i4's #17, C10) · **ROB** (i5's #17 and #20, C12).

![](img/ILP1/s082.png)

📍 **C13:** ★ rob3 = **#0** (the miss returns). i2: `#0 != 0` false → not taken → prediction ✅.

![](img/ILP1/s083.png)

> [!IMPORTANT]
> 🛑 **STOP 3: Retire, and "Don't reset" (S83, cycle 14)**
>
> i1 is at the head and ready → ★ **ARF r2 = #0**. H → rob4.
> RMT r2 says **rob5**, not rob3 → **leave it** (callout: "Don't reset: rob5 != rob3").
> ```
> RMT r2 = rob5 ──► still the newest writer (i3)
> if we cleared it: i5-and-later would read ARF r2 = #0 ✗ instead of waiting for i3's #17
> ```

![](img/ILP1/s084.png)

📍 **C15:** i2 retires (no destination; nothing to copy).

![](img/ILP1/s085.png)

📍 **C16:** i3 retires → ★ **ARF r2 = #17**. RMT r2 == rob5 → **reset** (valid 0). Future readers go to the ARF.

![](img/ILP1/s086.png)
![](img/ILP1/s087.png)
![](img/ILP1/s088.png)

📍 **C17–18:** i4 retires (ARF r7 = #20), i5 retires (ARF r4 = #37). H = T, RMT all 0.
**Final ARF:** r2 = #17, r4 = #37, r7 = #20, exactly the in-order result.

---

## Part 3 · Recovery: same program, branch mispredicted (S89–S93)

![](img/ILP1/s089.png)

> [!TIP]
> **❓ Why does the professor run the same program twice?**
> S89: in the first run the ROB **cost nothing**: fetch kept going through the miss, and in-order retirement didn't slow OOO execution. But "the ROB was not called upon for recovery". The rerun changes one thing so that we see the ROB's other job.

> [!NOTE]
> 🎯 **Hazard card: rerun**
> ```
> i1: load r2, #0(r1)   ← MISS, now returns #666 (was #0)
> i2: bnez r2, i7       predicted NOT taken → now actually TAKEN → MISPREDICT
> i3, i4, i5            wrong path! fetched only because of the bad prediction
> ```
> Everything up to cycle 12 is identical: i3/i4 still execute and write rob5 = #17, rob6 = #20.

![](img/ILP1/s090.png)

📍 **C13:** rob3 = **#666**. i2 executes: `#666 != 0` → **taken** → mispredicted.

![](img/ILP1/s091.png)

📍 **C14:** i1 retires → ★ ARF r2 = #666 (it's older than the branch, so it's correct). i2 writes back with ★ **rob4 mis = 1**.

> [!TIP]
> **❓ The misprediction is known at C13. Why not recover right away?**
> In this basic design we **wait until the branch is the oldest** (at the ROB head). At that moment:
> - everything **older** has retired, so the ARF is exactly right, and
> - everything **younger** is wrong-path, so *all* of it can be discarded with no sorting.
> Recovering earlier is possible (RMT checkpoints, [note 03](03_Recovery_Exceptions_Checkpoints.md)) but needs extra hardware.

![](img/ILP1/s092.png)

> [!IMPORTANT]
> 🛑 **STOP 4: Recovery (S92, cycle 15): the branch is at the head with mis = 1**
>
> Three ★ callouts on the slide:
> | ★ | Action | Why it's correct |
> |---|---|---|
> | top left | **flash-clear every RMT valid bit** | all in-flight writers are wrong-path; valid = 0 means "read the ARF", and the ARF is correct |
> | right | **squash the ROB: T = H** (rob5–rob7 greyed) | i3, i4, i5 vanish; their #17 and #20 never reach the ARF |
> | bottom | **squash all pipeline stages** (i5) and the IQ (greyed) | only younger instructions are in there |
> ```
>          ARF (safe)               ROB                      RMT
>  before: r2=#666 r7=#345   rob4 i2(mis) rob5 #17 rob6 #20   r2→rob5 r4→rob7 r7→rob6
>  after : r2=#666 r7=#345   (empty, H = T)                   all valid = 0
>                ▲ untouched: it never held anything speculative
> ```

![](img/ILP1/s093.png)

📍 **C16:** fetch restarts at **i7** (correct target). Final ARF: r2 = #666, r4 = #7, r7 = #345.

---

## Part 4 · The big picture (S94)

![](img/ILP1/s094.png)

📍 Left: in-order (S12). Right: final OOO. New pieces: **Rename**, **Dispatch/IQ/Issue**, **Retire**, and the register file expanded to **ARF + ROB**.

## 30-second recap

| Event | ROB | RMT | ARF |
|---|---|---|---|
| Rename | new entry at T | dest → my tag | – |
| Writeback | value, rdy = 1 | – | – |
| Retire | H++ | clear **only if it points at me** | ← value |
| Mispredict at head | T = H | clear all | untouched (already correct) |

**Quick check** (answers hidden):

<details><summary>1. At the end of cycle 11, what's in the RMT?</summary>

r2→rob5, r4→rob7, r7→rob6. Everything else is invalid.
</details>

<details><summary>2. Rename `add r3, r3, r3` when RMT[r3] = rob9 and T = rob12.</summary>

Both sources → rob9. Destination → rob12, then RMT[r3] = rob12. Renamed form: `(rob12, rob9, rob9)`.
</details>

<details><summary>3. In the rerun, why does ARF r7 stay #345 although i4 computed #20?</summary>

i4 was younger than the mispredicted branch, so its ROB entry was squashed before it could retire.
</details>
