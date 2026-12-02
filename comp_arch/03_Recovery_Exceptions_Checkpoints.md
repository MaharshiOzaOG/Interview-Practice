# 03 · Interrupts, Exception Recovery, Fast Branch Recovery: slide-by-slide

> ILP2 slides 2–23. Builds directly on the ROB recovery in [02, Part 3](02_ROB_Renaming_Walkthrough.md).

[← 02](02_ROB_Renaming_Walkthrough.md) · [Index](README.md) · [04 →](04_LSQ_Memory_Disambiguation_Superscalar.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | the situation we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

![](img/ILP2/s002.png)

📍 Four topics: interrupts → faster branch recovery → memory dependences (note 04) → superscalar (note 04).

---

## Part 1 · Interrupts (S4–S8)

![](img/ILP2/s004.png)
![](img/ILP2/s005.png)

| Type | Caused by | Sync? | Example |
|---|---|---|---|
| External | a device | ❌ async | I/O, timer, power failure |
| Exception | the instruction, by accident | ✅ sync | bad opcode, divide by 0, **page fault** |
| O/S call | the instruction, on purpose | ✅ sync | `syscall`, `trap` |

![](img/ILP2/s006.png)

📍 **Synchronous:** stop *exactly at* the offending instruction. **Async:** stop wherever convenient.

> [!TIP]
> **❓ Why does the professor separate sync from async?**
> An async interrupt doesn't belong to any instruction, so the CPU can pick a clean point, e.g. just let the ROB drain to the head. A sync one must stop **at that exact instruction**: older ones done, it and younger ones not done. That precise requirement is what the ROB machinery is for.

![](img/ILP2/s007.png)

📍 **Quick page fault:** first touch of a page, a free physical page exists → the OS fills the page table entry → **restart from the load** of the same process.

![](img/ILP2/s008.png)

📍 **Slow page fault:** no free page → a victim must go to disk (milliseconds) → the OS **switches to Process-2** meanwhile. When the disk interrupts "done", it switches back and restarts the load.

> [!TIP]
> **❓ Why show the OS side at all in a microarchitecture course?**
> To show that the faulting load is **restarted** later, by the same process or after a context switch. The hardware must therefore stop with a **precise** state: every older instruction done, the load and everything younger as if never started. Otherwise the restart would execute something twice or skip something.

---

## Part 2 · Exceptions use the same ROB recovery (S9–S10)

![](img/ILP2/s009.png)

> [!IMPORTANT]
> 🛑 **STOP 1: "An exception is like a mispredicted branch" (S9)**
>
> | | Mispredicted branch (note 02) | Exception |
> |---|---|---|
> | What fetch assumed | next PC = predicted path | next PC = the next instruction |
> | What's true | next PC = other path | next PC = **exception handler** |
> | Posted in ROB | `mis = 1` | `exc = 1` + **cause** |
> | Act when | entry reaches **H** | entry reaches **H** |
> | Squash | T = H, flush pipeline, flash-clear RMT | same |
> | Extra step | – | save the **PC** and **cause** into ISA system registers |
> | Fetch from | correct target | **handler** PC |

![](img/ILP2/s010.png)

📍 Four frames, left to right:
① the load faults → posts in its ROB entry
② it reaches the head
③ PC of instruction 8 and the cause → system registers, everything squashed
④ fetch the first instruction of the handler.

> [!TIP]
> **❓ Why wait for the head instead of jumping to the handler immediately?**
> The faulting load might itself be on a **wrong path** (an older branch not yet resolved) or behind an **older** exception. At the head, it's guaranteed to be real and oldest. S18 adds that jumping early is *functionally* fine too; the problem is repairing the RMT cheaply (Part 4).

---

## Part 3 · Faster branch recovery with RMT checkpoints (S12–S17)

![](img/ILP2/s012.png)

> [!TIP]
> **❓ Recovering at the head works. Why change it?**
> S12: waiting until retire **increases the misprediction penalty**. The branch might resolve 50 cycles before it reaches the head, and all that time fetch keeps pulling wrong-path instructions. Branches mispredict far more often than exceptions happen, so here speed matters.

| | Recover at head (note 02) | Recover immediately |
|---|---|---|
| ROB | T = H | T = **entry after the branch** |
| Pipeline | squash everything | squash **only younger** than the branch |
| RMT | flash-clear (easy) | must go back to **"just after renaming the branch"** ← the hard part |
| Penalty | large | small |

> [!NOTE]
> 🎯 **Tracking in S13–S17:** only **RMT[r5]**.
> - Older (correct) writers of r5: rob2, rob4.
> - **BRANCH** at rob7 (green).
> - Wrong-path writer of r5: rob12.
> - Correct-path writer after recovery: rob10.

![](img/ILP2/s013.png)

📍 The branch is renamed. RMT r5 = **rob4** (newest older writer).

![](img/ILP2/s014.png)

📍 ★ **save**: copy the whole RMT into a **CHECKPOINT** right after renaming the branch.

![](img/ILP2/s015.png)

📍 Wrong path renamed. RMT r5 = **rob12** ("wrong state!"). The checkpoint still says rob4.

![](img/ILP2/s016.png)

> [!IMPORTANT]
> 🛑 **STOP 2: Restore (S16)**
>
> The branch is detected mispredicted **while still in the middle of the ROB**:
> ```
>  ROB:  [ .. r5(rob2) .. r5(rob4) .. BRANCH(rob7) | rob8 … rob12 squashed ]
>                                           Tail ──┘ moved back to right after the branch
>  RMT  ◄──── restore ──── CHECKPOINT {r5 → rob4}
> ```
> One cycle, and the RMT is exactly as if the wrong path never happened.

![](img/ILP2/s017.png)

📍 Correct path renamed. RMT r5 = **rob10** ("correct state").

> [!TIP]
> **❓ Why does S12 say "the retirement unit updates not only the RMT but also the checkpoints"?**
> If rob4 retires while the checkpoint still says `r5 → rob4`, a later restore would point at an entry that's gone. Retire must clear that mapping (valid = 0, "read the ARF") in the checkpoints too.

---

## Part 4 · Exceptions: why not checkpoints too? (S18–S23)

![](img/ILP2/s018.png)

> [!TIP]
> **❓ If checkpoints are so good, why not use them for exceptions?**
> S18: almost **any** instruction can fault (every load, store, divide…). A checkpoint per instruction would be huge. Branches are a small fraction of instructions, so checkpointing them is affordable.

**Options listed on S18:**
- flash-clear (rolls back to the **head**: too far)
- stall rename/retire
- **walk the ROB as a redo log** (below)

> [!NOTE]
> 🎯 **Same picture as Part 3**, but now without a checkpoint. The goal is RMT r5 = **rob4** (the state just after the branch).

![](img/ILP2/s019.png)

📍 Mispredict detected. RMT r5 = rob12 (wrong).

![](img/ILP2/s020.png)

📍 ★ Flash-clear → r5 invalid. "Rolls back too far": it ignores rob2 and rob4, which haven't retired yet.

![](img/ILP2/s021.png)

📍 Walk from the head: hit rob2 (dst r5) → ★ r5 = **rob2**. "Still not there yet."

![](img/ILP2/s022.png)

📍 Continue: hit rob4 (dst r5) → ★ r5 = **rob4**.

![](img/ILP2/s023.png)

> [!IMPORTANT]
> 🛑 **STOP 3: Serial repair done (S23)**
>
> The walk reaches the BRANCH → stop. RMT r5 = rob4, the same answer the checkpoint gave, but computed by **replaying** the ROB's `dst → tag` entries (a "redo log").
>
> | Method | Cost | Used for |
> |---|---|---|
> | Flash-clear at head | must wait for the head | simple designs (note 02) |
> | Checkpoint | storage per branch, 1-cycle restore | **branches** |
> | Serial ROB walk | no storage, takes cycles | exceptions, other mispredictions |

---

**Quick check** (answers hidden):

<details><summary>1. A load page-faults, but an older branch turns out mispredicted. What happens to the fault?</summary>

Nothing. The branch recovers first and squashes the load. Its `exc` flag disappears with its ROB entry.
</details>

<details><summary>2. With 4 checkpoints, a 5th unresolved branch arrives at rename. Now what?</summary>

Rename stalls until an older branch resolves and frees its checkpoint.
</details>

<details><summary>3. In the serial walk, why start from the head and not from an empty RMT plus the ARF?</summary>

An empty RMT means "everything is in the ARF", which is only true for retired instructions. Un-retired older writers (rob2, rob4) must be re-mapped, and they sit between the head and the branch.
</details>
