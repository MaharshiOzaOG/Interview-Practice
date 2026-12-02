# 02 · ROB + Register Renaming: slide-by-slide

> ILP1 slides 67–94. Scroll the slides like a flipbook; read the 2–3 bullets under each one.

[← 01](01_InOrder_to_OoO_IssueQueue.md) · [Index](README.md) · [03 →](03_Recovery_Exceptions_Checkpoints.md)

---

## How to read every slide

| Where on the slide | What it is | One-line rule |
|---|---|---|
| **Left column** | Pipeline stages; the circle shows which instruction is in each stage | |
| **Top middle**: RMT | `v` + ROB tag per register | "Who is the **latest** producer of rX?" |
| **Middle**: IQ | waiting instructions | wake up when a tag is broadcast |
| **Right**: ARF | committed values | changes **only at Retire** |
| **Bottom right**: ROB | one row per in-flight instruction; **H** = oldest, **T** = next free | values land here at Writeback |
| **Bottom strip** | pipeline timeline | |
| ★ red star | **the thing that changed on this slide** | look here first |

Three rules to remember:
1. **Rename:** take a ROB row at T. Sources read the RMT. Destination: RMT[rd] = my row.
2. **Writeback:** value goes into **the ROB**, not the ARF.
3. **Retire (from H):** copy to the ARF. Clear the RMT entry **only if it still points at me**.

---

## The idea

![](img/ILP1/s067.png)

- ROB = undo-able results + unique names (rob tags) → no WAR/WAW.

![](img/ILP1/s068.png)
![](img/ILP1/s069.png)

- Where does an operand come from? Retired → **ARF**. Done but not retired → **ROB**. Not done → wait for its **tag**.

---

## Walkthrough: the load misses, but younger instructions keep going

```
i1: load r2,#0(r1)   ← misses
i2: bnez r2,i7
i3: add  r2,r5,#2    ← also writes r2 (WAW with i1)
i4: add  r7,r2,#3    ← needs i3's r2
i5: add  r4,r2,r7
```

![](img/ILP1/s070.png)
![](img/ILP1/s071.png)

- Start: RMT all `0`, ROB empty, **H = T = rob3**.

![](img/ILP1/s072.png)

**Cycle 3**: i1 renamed
- ★ RMT **r2 → rob3**.
- ROB row rob3 = `dst r2, rdy 0, pc i1`. **T moves to rob4**.
- r1 had `v = 0`, so it is read from the ARF.

![](img/ILP1/s073.png)

**Cycle 4**: i2 renamed
- i2's source r2 → RMT says **rob3** → i2 now waits for rob3.
- i1 reads r1 = **#44** from the ARF.

![](img/ILP1/s074.png)

**Cycle 5**: i3 renamed ⭐ *the WAW disappears here*
- ★ RMT **r2: rob3 → rob5**. The RMT always points at the *newest* writer.
- i2 already holds rob3, so it is not affected.

![](img/ILP1/s075.png)

**Cycle 6**: i4 renamed
- i4's r2 → **rob5** (i3, correct!). ★ RMT **r7 → rob6**.
- i1 enters the IQ, ready.

![](img/ILP1/s076.png)
![](img/ILP1/s077.png)

**Cycles 7–8**: i1 executes → **D$ miss**
- IQ: i2 waits on rob3. i3 is ready (look at its rdy bits = 1).

![](img/ILP1/s078.png)

**Cycle 9**: i3 executes
- ★ broadcasts **rob5** → in the IQ, i4's rs1 rdy flips **0 → 1**.

![](img/ILP1/s079.png)

**Cycle 10**: i3 writeback
- ★ ROB rob5 value = **#17**, rdy = 1. **The ARF is unchanged.**
- i4 executes using #17 (bypass).

![](img/ILP1/s080.png)

**Cycle 11**: i4 writeback, i5 renamed
- ★ ROB rob6 = **#20**. ★ RMT **r4 → rob7**.
- i3 is finished but **can't retire**: H is still rob3 (the missing load).

![](img/ILP1/s081.png)

**Cycle 12**
- i5 reads #17 and #20 **out of the ROB** (they're done but not retired).
- rob3 tag broadcast → i2 wakes up.

![](img/ILP1/s082.png)

**Cycle 13**: the miss returns
- ★ ROB rob3 = **#0**. i2: `#0 != 0` is false → not taken → prediction correct.

![](img/ILP1/s083.png)

**Cycle 14**: i1 retires ⭐ *"Don't reset"*
- ★ ARF **r2 = #0**.
- RMT r2 = rob5, not rob3 → **leave it** (i3 owns r2 now).
- H → rob4.

![](img/ILP1/s084.png)

**Cycle 15**: i2 retires (no destination; nothing to write).

![](img/ILP1/s085.png)

**Cycle 16**: i3 retires ⭐ *"Reset"*
- ★ ARF **r2 = #17**. RMT r2 == rob5 → **clear** (`v = 0`).

![](img/ILP1/s086.png)
![](img/ILP1/s087.png)
![](img/ILP1/s088.png)

**Cycles 17–18**: i4 retires (ARF r7 = #20), then i5 retires (ARF r4 = #37).
- ROB empty (H = T). RMT all `0`.

> **Takeaway:** execution was out of order (i3 and i4 ran during the miss), but the **ARF changed strictly in order**.

---

## Same program, but the branch was mispredicted (the load returns #666)

![](img/ILP1/s089.png)
![](img/ILP1/s090.png)

**Cycle 13**: `#666 != 0` → taken → **mispredicted**.

![](img/ILP1/s091.png)

**Cycle 14**: i1 retires (ARF r2 = #666). ★ ROB rob4 `mis = 1`.

![](img/ILP1/s092.png)

**Cycle 15**: the branch reaches **H** with mis = 1 → recover:
- ★ **T = H** (rob5–rob7 thrown away).
- ★ RMT valid bits **all cleared** (everything now reads from the ARF, which is correct).
- ★ Pipeline and IQ flushed.

![](img/ILP1/s093.png)

**Cycle 16**: fetch from **i7**.
- i3 and i4 had already executed, but their values **never reached the ARF**.

![](img/ILP1/s094.png)

---

## 30-second recap

| Event | ROB | RMT | ARF |
|---|---|---|---|
| Rename | new row at T | dst → my tag | – |
| Writeback | value, rdy = 1 | – | – |
| Retire | H moves on | clear **only if it still points at me** | ← value |
| Mispredict at H | T = H | clear all | untouched (already correct) |

<details><summary>Quick check: why doesn't i1's retire clear RMT[r2]?</summary>
Because RMT[r2] = rob5 (i3). Clearing it would send later readers to the ARF's stale #0 instead of i3's #17.
</details>
