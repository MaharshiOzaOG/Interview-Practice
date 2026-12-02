# 02 · Reorder Buffer, Register Renaming (RMT/ARF/ROB) and the Cycle-by-Cycle Walkthrough

> **Source:** *ILP1* slides 67–94. This is the most important deck for OOO interviews.
> The 20-slide animation (S70–S88) and the recovery animation (S89–S93) are rebuilt below as **one table per cycle**, with every change marked ★.

[← 01 In-order → OOO](01_InOrder_to_OoO_IssueQueue.md) · [Index](README.md) · Next: [03 Recovery →](03_Recovery_Exceptions_Checkpoints.md)

---

## 1. The big picture

```
 Fetch → Decode → RENAME → Register Read → Dispatch → [IQ] → Issue → Execute → Writeback ──► ROB
                    │  ▲                                                                       │
                    ▼  │                                                                       ▼
                   RMT ◄─────────────── clear mapping if it still points to me ──────────── RETIRE ──► ARF
              (who is the latest            (in program order, from ROB head)          (committed state)
               producer of rX?)
```

| Structure | What it holds | Updated when | Order |
|---|---|---|---|
| **ARF**: Architectural Register File | **Committed** values, as if executed in order. The safe state to fall back to | **Retire** | in order |
| **ROB**: Reorder Buffer | Circular FIFO, **one entry per in-flight instruction** in program order: `value, dst, rdy, exc, mis, pc` | allocated at **Rename** (tail), written at **Writeback**, freed at **Retire** (head) | alloc/free in order, write OOO |
| **RMT**: Rename Map Table (Intel: **RAT**) | Per arch register: `valid` + `ROB tag` of the **latest in-flight producer** | **Rename** sets it; **Retire** clears it *only if it still points to the retiring entry* | |
| **IQ**: Issue Queue | Renamed instructions waiting for operands: `dst tag, rs1 rdy/tag/value, rs2 rdy/tag/value` | Dispatch inserts; wakeup by tag; Issue removes | in, OOO out |

> The **ROB tag is the new, unique register name.** `r2` can have several speculative versions alive at once (rob3, rob5…), but each tag has exactly one producer, so WAR and WAW disappear [S67].

### Where does a consumer get its source value? [S68]
| Producer's status | Value is in… | RMT says |
|---|---|---|
| Retired (or no in-flight producer) | **ARF** | `valid = 0` |
| Executed, not yet retired | **ROB** entry (rdy = 1) | `valid = 1, tag = robN` |
| Not executed yet | comes later via **bypass / wakeup** | `valid = 1, tag = robN` (keep tag as proxy) |

---

## 2. The rules per stage (memorise these)

| Stage | Rule |
|---|---|
| **Rename** | 1) Allocate the ROB entry at **Tail** (its unique tag); Tail++. 2) Rename each **source**: if `RMT[rs].valid`, use `RMT[rs].tag`, else "read from ARF". 3) Rename the **destination**: `RMT[rd] = {1, my ROB tag}`. *(Sources before destination, so `add r2, r2, #1` reads the old r2.)* |
| **Register Read** | For each source: from ARF (valid = 0), from ROB if that entry's rdy = 1, else keep the tag |
| **Dispatch** | Put into the IQ |
| **Issue** | Wakeup on tag broadcast; select ready entries; send to FU |
| **Writeback** | Write the value into the **ROB entry** (not the ARF); set rdy = 1; broadcast the tag; record `mis`/`exc` if any |
| **Retire** | Only the **head**, only if rdy. Copy value to `ARF[dst]`. **If `RMT[dst].tag == my tag` → clear valid**, else leave it (a younger producer owns it now). Head++ |
| **Recovery** (simple version) | When an offending instruction reaches the head: squash the pipeline, **Tail = Head**, **flash-clear all RMT valid bits**, redirect fetch |

---

## 3. Walkthrough A: normal execution, ROB tolerates a miss (S70–S88)

### Program and initial state
```
i1: load r2, #0(r1)     ← D$ miss, returns #0
i2: bnez r2, i7         ← predicted not-taken
i3: add  r2, r5, #2     ← WAW with i1 (both write r2)
i4: add  r7, r2, #3     ← RAW on i3's r2 (NOT i1's!)
i5: add  r4, r2, r7     ← RAW on i3 and i4
```
`ARF: r0=#10 r1=#44 r2=#11 r3=#33 r4=#7 r5=#15 r6=#-7 r7=#345`. All RMT valid = 0. ROB empty, **H = T = rob3**.

**Notation:** `(dst, src1, src2)` is the renamed form. `robN` means "waiting on that tag". `#v` means the value is in hand.

### Timeline (from the slide's pipeline chart)
| instr | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| i1 | FE | DE | RN | RR | DI | IS | EX@ | EX$ | miss | miss | miss | miss | **WB** | **RT** | | | | |
| i2 | | FE | DE | RN | RR | DI | IS | IS | IS | IS | IS | IS | EX | WB | **RT** | | | |
| i3 | | | FE | DE | RN | RR | DI | IS | EX | **WB** | RT⏳ | RT⏳ | RT⏳ | RT⏳ | RT⏳ | **RT** | | |
| i4 | | | | FE | DE | RN | RR | DI | IS | EX | **WB** | RT⏳ | RT⏳ | RT⏳ | RT⏳ | RT⏳ | **RT** | |
| i5 | | | | | | | | | FE | DE | RN | RR | DI | IS | EX | WB | RT⏳ | **RT** |

`RT⏳` = finished and waiting in the ROB for the head (in-order retirement). **Bold RT** = actually retires that cycle.

### Cycle-by-cycle state

#### Cycle 3: i1 renamed [S72]
| What | Change |
|---|---|
| ROB | ★ rob3 = `{dst r2, rdy 0, pc i1}`, **T → rob4** |
| RMT | ★ `r2 → {1, rob3}` |
| i1 renamed | `(rob3, #0, r1)`: r1 not in RMT, so it comes from the ARF |

#### Cycle 4: i2 renamed, i1 reads registers [S73]
| What | Change |
|---|---|
| i1 RR | `(rob3, #0, #44)`: r1 = #44 read from the ARF |
| i2 RN | source r2 → RMT says **rob3** → `(rob4, rob3, #0)`. No destination |
| ROB | ★ rob4 = `{dst –, pc i2}`, T → rob5 |

#### Cycle 5: i3 renamed. ⭐ This is where WAW dies [S74]
| What | Change |
|---|---|
| i3 RN | source r5 not mapped (ARF); destination r2 → **new tag rob5** |
| RMT | ★ `r2: rob3 → rob5`. The RMT now points at the **youngest** producer of r2 |
| ROB | ★ rob5 = `{dst r2, pc i3}`, T → rob6 |
| i1 | Dispatch |

> i1 (rob3) and i3 (rob5) both write "r2" but have **different names** now, so no WAW. i2 is still linked to rob3 (it was renamed *before* i3), so no WAR either.

#### Cycle 6: i4 renamed [S75]
| What | Change |
|---|---|
| i4 RN | source r2 → **rob5** (i3, the correct producer); destination r7 → rob6 → `(rob6, rob5, #3)` |
| RMT | ★ `r7 → {1, rob6}` |
| ROB | ★ rob6 = `{dst r7, pc i4}`, T → rob7 |
| i3 RR | `(rob5, #15, #2)`: r5 = #15 from the ARF |
| i1 | ★ **IQ**: `rob3 | 1 #0 | 1 #44`, ready → issues |

#### Cycle 7–8: the load issues and misses [S76–S77]
| What | Change |
|---|---|
| i1 | EX@ (address = #44), then EX D$ → **miss** (`rob3, @44 miss`) |
| IQ | i2 `rob4 | 0 rob3 | 1 #0` (waiting) · i3 `rob5 | 1 #15 | 1 #2` (ready) |

#### Cycle 9: i3 executes, wakes i4 [S78]
| What | Change |
|---|---|
| i3 | EX in the simple ALU: `#15 + #2` |
| Wakeup | ★ broadcasts **rob5** → IQ entry i4 `rs1: 0 → 1` |
| i5 | Fetched: `add r4, r2, r7` |

#### Cycle 10: i3 writes back, i4 executes [S79]
| What | Change |
|---|---|
| i3 WB | ★ **ROB rob5 = #17, rdy = 1**. *Not* into the ARF |
| i4 EX | `(rob6, #17, #3)`: #17 arrived by bypass. Broadcasts **rob6** |

#### Cycle 11: i4 writes back, i5 renamed [S80]
| What | Change |
|---|---|
| i4 WB | ★ ROB rob6 = **#20**, rdy = 1 |
| i5 RN | r2 → **rob5**, r7 → **rob6**, destination r4 → **rob7** → `(rob7, rob5, rob6)` |
| RMT | ★ `r4 → {1, rob7}` · current RMT: `r2→rob5, r4→rob7, r7→rob6` |
| ROB | ★ rob7 = `{dst r4, pc i5}`, T → rob8 |
| i3 | Done, but **can't retire**: head is still rob3 (i1, waiting on the miss) |

#### Cycle 12: i5 reads its values from the ROB [S81]
| What | Change |
|---|---|
| i5 RR | rob5 and rob6 are rdy in the ROB → `(rob7, #17, #20)` ⭐ *value comes from the ROB, not the ARF and not a bypass* |
| Wakeup | ★ **rob3** tag broadcast (load completing) → i2 `rs1: 0 → 1` |

#### Cycle 13: the miss returns, the branch resolves [S82]
| What | Change |
|---|---|
| i1 WB | ★ ROB rob3 = **#0**, rdy = 1 |
| i2 EX | `#0 != #0` is **false** → not taken → **prediction was correct, no mispredict** |
| i5 | Dispatch → IQ `rob7 | 1 #17 | 1 #20` |

#### Cycle 14: i1 retires. ⭐ "Don't reset" [S83]
| What | Change |
|---|---|
| Retire i1 | ★ **ARF r2 = #0**. RMT r2 = rob5 ≠ rob3 → **don't clear**. A younger producer (i3) owns r2 |
| ROB | H → rob4 |
| i2 WB | rob4 rdy, `mis = 0` |
| i5 | Issues |

#### Cycle 15: i2 retires [S84]
| What | Change |
|---|---|
| Retire i2 | Branch with no destination. Nothing to write. H → rob5 |
| i5 EX | `#17 + #20` |

#### Cycle 16: i3 retires. ⭐ "Reset" [S85]
| What | Change |
|---|---|
| Retire i3 | ★ **ARF r2 = #17**. RMT r2 = rob5 == rob5 → **clear valid** (future readers go to the ARF) |
| i5 WB | ★ ROB rob7 = **#37** |
| ROB | H → rob6 |

#### Cycle 17: i4 retires [S86]
★ ARF r7 = **#20**; RMT r7 == rob6 → clear. H → rob7.

#### Cycle 18: i5 retires [S87–S88]
★ ARF r4 = **#37**; RMT r4 == rob7 → clear. **H = T**: ROB empty, RMT all invalid.

**Final ARF:** `r2=#17, r4=#37, r7=#20` (others unchanged), exactly what in-order execution would give.

### What to remember from walkthrough A
1. **Execution was OOO** (i3/i4 finished during i1's miss), but the **ARF was updated strictly in order** (i1 → i2 → i3 → i4 → i5).
2. The ROB **did not slow anything down**: fetch kept going during the miss [S89].
3. **Rename made i4 read i3's r2, not i1's**: WAW and WAR are gone.
4. Retire clears an RMT mapping **only if it still points to the retiring tag** ("don't reset rob5 ≠ rob3").
5. Values can come from three places: **ARF** (i1's r1), **ROB** (i5's operands in cycle 12), **bypass** (i4's #17 in cycle 10).

---

## 4. Walkthrough B: the same program, but the branch is mispredicted (S89–S93)

**Change:** the load returns **#666** instead of #0.

| Cycle | Event | State change |
|---|---|---|
| 13 | i1 WB rob3 = #666. i2 EX: `#666 != #0` → **TAKEN** → **mispredicted** (predicted not-taken) [S90] | rob3 value #666 |
| 14 | i1 retires: ★ ARF r2 = #666 (RMT r2 = rob5 ≠ rob3, don't reset). i2 WB: ★ **rob4.mis = 1** [S91] | H → rob4 |
| 15 | **i2 reaches the head with mis = 1 → recover** [S92]: ★ squash all pipeline stages (i5) ★ **T = H** (squashes rob5–rob7: i3, i4, i5) ★ **flash-clear all RMT valid bits** | ROB empty, RMT clean |
| 16 | ★ Fetch redirected to **i7** (the correct target) [S93] | |

**Final ARF:** `r2=#666, r4=#7, r7=#345`. i3's #17 and i4's #20 **never reached the ARF**, even though they executed. This is what version 1 couldn't do.

### Why flash-clearing the RMT is correct here
At the moment the branch is at the head, **everything older has retired** (so the ARF is exactly right) and **everything younger is wrong-path**. "No mappings" = "read everything from the ARF", which is the correct state.

> Cost: we waited from cycle 13 (resolve) to cycle 15 (head) before recovering. Recovering earlier needs RMT **checkpoints**; see [03](03_Recovery_Exceptions_Checkpoints.md).

---

## 5. Common traps

| Trap | Correct |
|---|---|
| "Writeback updates the ARF" | Writeback updates the **ROB**. Only retire updates the ARF |
| "Retire always clears RMT[dst]" | Only if `RMT[dst].tag == retiring tag` |
| "Rename the destination first" | Rename **sources first**, else `add r2, r2, 1` would point at itself |
| "A branch with no destination doesn't need a ROB entry" | Every instruction gets one: in-order retirement and recovery need it |
| "Mispredict is handled the cycle it's detected" | In this basic design, only when it reaches the **ROB head** |
| "Squashed instructions corrupted the ARF" | They only ever wrote their own ROB entries |

---

## 6. Practice

<details><summary>Q1. At the end of cycle 11 in walkthrough A, write the RMT and the ROB (H/T).</summary>

RMT: r2→rob5, r4→rob7, r7→rob6 (others invalid). ROB: H = rob3 (i1, not ready), rob4 (i2, not ready), rob5 (i3, #17 rdy), rob6 (i4, #20 rdy), rob7 (i5, not ready), T = rob8.
</details>

<details><summary>Q2. When i1 retires in cycle 14, why isn't RMT[r2] cleared?</summary>

RMT[r2] = rob5 (i3), not rob3. Clearing it would make later readers of r2 use the ARF's #0 instead of i3's pending #17.
</details>

<details><summary>Q3. In walkthrough B, what are the ARF values of r2, r4 and r7 after recovery?</summary>

r2 = #666 (i1 retired before the branch), r4 = #7, r7 = #345 (i4 and i5 were squashed).
</details>

<details><summary>Q4. A program has 3 consecutive writes to r1 in flight. How many RMT entries and ROB entries refer to r1?</summary>

1 RMT entry (pointing to the youngest of the three), 3 ROB entries (each with dst = r1). Older consumers already captured the older tags during their own rename.
</details>

<details><summary>Q5. Rename `add r3, r3, r3` when RMT[r3] = rob9 and the tail is rob12.</summary>

Sources: both → rob9. Destination → rob12; RMT[r3] = rob12. Renamed: `(rob12, rob9, rob9)`.
</details>
