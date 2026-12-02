# 01 · From In-Order to Out-of-Order: Hazards, Scoreboard, Issue Queue

> **Source:** ECE 463/563 (Prof. Rotenberg), *ILP1* slides 1–66 (H&P Ch. 3).
> Slide numbers are given as **[S#]** so you can check against the deck.

[← Index](README.md) · Next: [02 ROB & Renaming walkthrough →](02_ROB_Renaming_Walkthrough.md)

---

## 0. In one paragraph (the professor's storyline)

An in-order pipeline stops **everything** behind one stalled instruction. Out-of-order execution adds a waiting room, the **Issue Queue (IQ)**, so that independent younger instructions can go around a stalled older one. That alone creates two new problems. First, younger instructions finish before older ones, so if an older branch turns out mispredicted there is **no way to undo** them. Second, **WAR/WAW** hazards force the pipeline back into in-order behaviour. The **ROB + register renaming** in [02](02_ROB_Renaming_Walkthrough.md) fixes both.

```
 in-order pipeline ──(add IQ)──► OOO "version 1" ──(add ROB + RMT)──► OOO with renaming & precise recovery
   one stall blocks all        independent instrs run         WAR/WAW gone, misprediction recoverable
                               but: no recovery, WAR/WAW stall
```

---

## 1. Basics (glance)

| Term | Meaning [S2] |
|---|---|
| **Issue** | Send an instruction to a function unit once all its source operands are ready |
| **In-order issue** | Strictly program order; a younger instruction can never issue before an older one |
| **OOO issue** | Younger instructions may issue before older ones |
| **Scalar** | 1 instruction/cycle fetched, decoded and issued (multiple can be *executing* in pipelined FUs) [S10–11] |

### Data hazards [S5]
| Hazard | Comes from | Example | Real dependence? |
|---|---|---|---|
| **RAW** | true dependence | `add R1,R2,R3` → `add R4,R1,R5` | ✅ yes: must wait |
| **WAR** | anti-dependence | `add R1,R2,R3` → `add R2,R4,R5` | ❌ name conflict only |
| **WAW** | output dependence | `add R1,R2,R3` → `add R1,R4,R5` | ❌ name conflict only |

> **Key idea:** only RAW is a real data flow. WAR and WAW exist only because there are too few register *names*, and renaming removes them.

---

## 2. The improved in-order pipeline [S6–S15]

```
 Fetch → Decode → Register Read / Issue → Execute [Simple ALU | Complex ALU | Mem(agen, D$)] → Writeback
                       ▲                                    non-blocking, pipelined FUs
                 Scoreboard (ready bit per register)
```

- The professor first removes structural hazards: FUs are **non-blocking and pipelined**, so a cache-missing load doesn't freeze the ALUs. This makes the *issue policy* the only thing left to study.
- **Scoreboard** = one **ready bit per architectural register**. When an instruction issues, its destination's bit is cleared (0 = "a producer is in flight"). At writeback, the tag/value is broadcast and the bit is set back to 1.

### Issue rules in the in-order pipeline [S12]
| Hazard | Rule | Why |
|---|---|---|
| RAW | stall if a source register isn't ready | must wait for the value |
| WAW | stall if the destination register is **busy** | different FU latencies mean out-of-order writeback, and the older write could land last |
| WAR | **not a problem** | in-order issue guarantees the older read happens before the younger write |

### ⭐ Tricky: the WAW aside [S39–S44]
```
iX: load r2, #0(r1)     ← misses in D$, r2 busy for many cycles
iY: add  r2, r3, #1     ← writes r2 too
```
`iY` stalls in RR **only because r2 is busy** (WAW), even though it doesn't need iX's value.
When iX writes back, the scoreboard bit for r2 must **stay 0** ("Keep 0, for iY") because iY is now the in-flight producer. It becomes 1 only when iY writes back (r2 = #34).

---

## 3. Walkthrough: in-order pipeline, two scenarios [S16–S38]

Same program state for all walkthroughs: `ARF r0..r7 = #10, #44, #11, #33, #7, #15, #-7, #345`.

### Scenario 1: load miss followed by **independent** instructions [S16–S27]
```
i1: load r2, #0(r1)      (misses)
i2: add  r4, r3, #1
i3: add  r6, r5, #2
i4: add  r7, r6, #3      (depends on i3: fine, normal forwarding)
```
| Cycle | i1 | i2 | i3 | i4 | Scoreboard change |
|---|---|---|---|---|---|
| 1 | FE | | | | |
| 2 | DE | FE | | | |
| 3 | RR | DE | FE | | r2 ← 0 (i1 in flight) |
| 4 | EX@ (agen) | RR | DE | FE | r4 ← 0 |
| 5 | EX D$ **miss** | EX | RR | DE | r6 ← 0 |
| 6 | …miss… | WB r4=#34 | EX | RR (r6 via bypass) | r4 ← 1, r7 ← 0 |
| 7 | …miss… | | WB r6=#17 | EX | r6 ← 1 |
| 8 | …miss… | | | WB r7=#20 | r7 ← 1 |
| … | WB r2=#666 | | | | r2 ← 1 |

✅ **Nothing stalls.** The pipeline is non-blocking, and i2–i4 don't need r2, so in-order issue already handles this case well.

### Scenario 2: load miss followed by a **dependent** instruction, then independent ones [S28–S38]
```
i1: load r2, #0(r1)      (misses)
i2: add  r4, r2, #1      ← needs r2 (RAW on the missing load)
i3: add  r6, r5, #2      ← independent!
i4: add  r7, r6, #3
```
| Cycle | i1 | i2 | i3 | i4 |
|---|---|---|---|---|
| 1–4 | FE DE RR EX@ | FE DE RR | FE DE | FE |
| 5 | EX D$ miss | **RR (stall: r2 not ready)** | **DE (stuck)** | **FE (stuck)** |
| 6–9 | …miss… | RR RR RR RR | DE … | FE … |
| 10 | WB r2=#666 | EX (r2 bypassed) | RR | DE |
| 11 | | WB r4=#667 | EX | RR |
| 12 | | | WB r6=#17 | EX |
| 13 | | | | WB r7=#20 |

❌ **The in-order issue bottleneck [S45]:** i2 *must* wait. i3 and i4 **don't** need to, but in-order issue turns i2's RAW stall into a **structural hazard**: the RR stage is occupied by i2, so everything behind it freezes.

---

## 4. The fix: Issue Queue → OOO "version 1" [S45–S62]

```
 Fetch → Decode → Register Read → Dispatch ──► [ ISSUE QUEUE ] ──► Issue → Execute → Writeback
 ◄──────── in-order front end ─────────►   insert in order     remove OUT of order
                                                                 ▲ wakeup (tag broadcast)
```
Other names for the IQ: reservation stations, issue buffer, scheduler, scheduling window.

### IQ entry format [S48]
| v | dst tag | rs1 rdy | rs1 tag/value | rs2 rdy | rs2 tag/value |
|---|---|---|---|---|---|
| valid | which reg it writes | 1 = value present | value if ready, else the **tag** to wait for | | |

**Wakeup:** each writeback broadcasts its destination **tag**. Every IQ entry compares that tag against its not-ready sources (`0 → 1`). **Select:** each cycle, pick a ready entry and issue it.

### Same Scenario 2, now with the IQ (≈ timings) [S49–S62]
| Cycle | i1 load | i2 (needs r2) | i3 | i4 (needs r6) |
|---|---|---|---|---|
| 1 | FE | | | |
| 2 | DE | FE | | |
| 3 | RR | DE | FE | |
| 4 | DI | RR | DE | FE |
| 5 | IS | DI | RR | DE |
| 6 | EX@ | **IS (waits in IQ)** | DI | RR |
| 7 | EX D$ miss | IS | **IS → issues** | DI |
| 8 | …miss… | IS | **EX**: broadcasts r6 → wakes i4 (`0>1`) | IS |
| 9 | …miss… | IS | WB r6=#17 | **EX** |
| 10 | …miss… | IS | | WB r7=#20 |
| ~11 | WB r2=#666 → wakes i2 (`0>1`) | IS | | |
| ~12 | | EX | | |
| ~13 | | WB r4=#667 | | |

✅ i3 and i4 finish **while the miss is still outstanding**: the IQ "opens up the pipeline" to tolerate long latencies and expose ILP [S46].

---

## 5. Two problems with version 1 ⭐ [S63–S66]

### Problem 1: can't recover from misspeculation [S63–S64]
```
i1: load r2, #0(r1)    (miss, returns #666)
i2: bnez r2, i7        predicted not-taken
i3: add  r6, r5, #2    ← executes and WRITES r6 = #17 into the register file
i4: add  r7, r6, #3    ← executes and WRITES r7 = #20
```
When i2 finally executes, `#666 != #0`, so the branch is **taken** and mispredicted. But i3 and i4 are **"long gone"**: they already overwrote r6 and r7, and there's **no copy of the old values**. Can't recover.

The same problem happens with **exceptions** (a page fault on an older load) and with **load misspeculation** (a load that ran ahead of an older store to the same address).

### Problem 2: WAR/WAW push the pipeline back to in-order [S65–S66]
```
i1: load r2, #0(r1)    (miss)
i2: add  r4, r2, #1
i3: add  r2, r5, #2    ← WAW with i1, WAR with i2
i4: add  r7, r2, #3    ← should read i3's r2
```
If i3 is **not** stalled:
- i3 executes and broadcasts tag **r2**, which **wrongly wakes i2** (i2 wanted i1's r2). That's a WAR violation: "incorrect wakeup".
- i4 wakes correctly (true RAW on i3).
- Later i1 writes back r2 and **overwrites i3's newer value**, a WAW violation.

So version 1 must stall i3 in RR until i1 executes, which is in-order behaviour again.

> **Fix for both:** the **Reorder Buffer**, which (1) keeps speculative results separate so they can be thrown away, and (2) **renames** destinations to unique ROB tags so each consumer is linked to exactly one producer. See [02](02_ROB_Renaming_Walkthrough.md).

---

## 6. Common traps

| Trap | Correct view |
|---|---|
| "OOO means instructions *complete* out of order, so state is updated out of order" | With a ROB, execution and writeback are OOO but **retire/commit is in order** |
| "WAR is a problem in in-order pipelines" | No, in-order issue reads before the later write |
| "Scoreboard bit goes to 1 when *any* producer of r2 writes back" | Only when the **latest** producer does (WAW aside: keep 0 for iY) |
| "The IQ removes WAR/WAW" | No, the IQ only removes the RAW-induced *structural* stall; renaming removes WAR/WAW |

---

## 7. Practice

<details><summary>Q1. In scenario 2 on the in-order pipeline, why does i4 stall even though i4 depends only on i3?</summary>

Because in-order issue blocks RR with i2 (waiting on the miss). i3 can't reach RR, so i4 can't either. The RAW stall becomes a structural stall for everyone younger.
</details>

<details><summary>Q2. What exactly does the IQ broadcast at writeback, and who listens?</summary>

The producer's **destination tag** (plus value on the bypass). Every IQ entry with a not-ready source compares its stored tag with the broadcast and sets `rdy = 1` on a match (wakeup).
</details>

<details><summary>Q3. Give one example each of why version 1 can't recover.</summary>

(1) A mispredicted older branch: younger instructions already overwrote the register file. (2) An older load's page fault, detected late: same issue. (3) A load that ran ahead of an older store to the same address got stale data, and everything after it used that data.
</details>

<details><summary>Q4. In the slide-66 example, which wakeup is "incorrect" and why?</summary>

i3's broadcast of `r2` wakes **i2**, which actually needs **i1's** r2. Architectural register names are not unique per producer, so tags are ambiguous. Renaming gives each producer a unique ROB tag.
</details>
