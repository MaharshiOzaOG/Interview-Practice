# 03 · Precise Interrupts, Exception Recovery and Fast Branch Recovery

> **Source:** *ILP2* slides 2–23. This builds on the ROB/RMT/ARF from [02](02_ROB_Renaming_Walkthrough.md).

[← 02 ROB walkthrough](02_ROB_Renaming_Walkthrough.md) · [Index](README.md) · Next: [04 LSQ & Superscalar →](04_LSQ_Memory_Disambiguation_Superscalar.md)

---

## 1. Kinds of interrupts (glance)

| Kind | Trigger | Sync with the program? | Example |
|---|---|---|---|
| **External / asynchronous** | a device or timer | No | I/O completion, timer tick |
| **Exception** | the instruction itself faults | Yes | page fault, divide by zero, illegal opcode |
| **System call / trap** | the instruction *asks* for the OS | Yes | `syscall` |

**Page fault: quick vs slow.** *Quick*: the page is in memory and only the page table/TLB needs fixing, so the handler returns fast. *Slow*: the page must come from disk, so the OS context-switches to another process meanwhile.

### What "precise" means ⭐
At the moment the handler starts:
1. Every instruction **older** than the faulting one has completed and updated state.
2. The faulting instruction and everything **younger** have **not** changed architectural state.
3. The saved PC points at the faulting instruction (or the next one, for a syscall), so the program can **restart** transparently.

OOO execution breaks this naturally; **in-order retirement from the ROB** restores it.

---

## 2. Exception recovery with the ROB

| Step | When | Action |
|---|---|---|
| Detect | **Execute** (for example, the TLB says the page is not present) | Don't trap yet! Just mark `exc = 1` (plus the cause) in the instruction's ROB entry |
| Wait | Instruction moves toward the head | Younger instructions keep running *speculatively*. The exception might be on a wrong path and get squashed anyway |
| Take it | Entry reaches the **ROB head** with `exc = 1` | Save the **PC** and **cause** into system registers (EPC/cause), **squash** everything (T = H, clear RMT valid bits, flush pipeline/IQ), **fetch from the handler** address |
| Return | handler does `eret` | Re-fetch the faulting instruction; it reruns normally |

> **Why wait for the head?** An exception on a mispredicted path must **never** be taken. Waiting until the instruction is the oldest proves it's on the correct path *and* that all older instructions have committed to the ARF. This is the same trick as branch recovery in [02 §4](02_ROB_Renaming_Walkthrough.md).

---

## 3. Faster branch recovery ⭐ [S10–S23]

In [02](02_ROB_Renaming_Walkthrough.md) a mispredicted branch waited until it reached the head. Behind a long miss, that wastes many cycles of fetching the **wrong path**. Branches are frequent and mispredict often, so recovery *latency* matters, unlike exceptions, which are rare.

| Approach | How the RMT is repaired | Cost |
|---|---|---|
| **A. Recover at retire** (baseline) | Flash-clear valid bits; the ARF is correct | Simple, but slow: waits for the head |
| **B. RMT checkpoints** | At **rename of each branch**, copy the whole RMT into a **checkpoint**. On a mispredict detected at **execute**: restore the RMT from that branch's checkpoint, set **T = branch's ROB entry + 1**, squash younger instructions in IQ/pipeline, redirect fetch **immediately** | Fast. Costs area: #checkpoints limits #unresolved branches (rename stalls when out of checkpoints) |
| **C. Serial repair: walk the ROB** | Start from a clean RMT and **walk the ROB from head to the offending branch**, re-applying each entry's `dst → tag` like a **redo log** | No checkpoint storage, but takes cycles proportional to the walk |

### Why does the checkpoint hold the right map?
The RMT at the branch's rename = the mappings of **all older** instructions (the correct path). Everything renamed after it is wrong-path, so restoring the snapshot discards exactly their mappings. Older instructions still in flight keep valid tags and will still write back and retire normally.

### Serial repair, worked example
ROB (head → tail): `rob10 r1`, `rob11 r3`, `rob12 BR (mispredicted)`, `rob13 r1`, `rob14 r5`.
1. Clear the RMT.
2. rob10 → RMT[r1] = rob10.
3. rob11 → RMT[r3] = rob11.
4. Stop at rob12 (the branch). Result: r1→rob10, r3→rob11; r5 is unmapped (it reads from the ARF). rob13 and rob14 are squashed (T = rob13).

*(Walking backward from the tail with "undo" info is the alternative. Either way, the cost is cycles.)*

---

## 4. Common traps

| Trap | Correct |
|---|---|
| "Take the exception when execute detects it" | Only mark it in the ROB; take it at the **head** |
| "Checkpoint the ARF at each branch" | Checkpoint the **RMT** (small: one tag per arch register). The ARF is already precise |
| "After checkpoint restore, older in-flight instructions must be re-executed" | No, they are older than the branch and still valid |
| "Exceptions need checkpoints too" | They're rare. Recovering at retire is fine |

---

## 5. Practice

<details><summary>Q1. A load page-faults, but an older branch is later found mispredicted. What happens to the fault?</summary>

Nothing. The branch recovers first (it's older), squashing the load. The `exc` bit dies with the ROB entry; the handler never runs.
</details>

<details><summary>Q2. With 4 RMT checkpoints, what happens when a 5th unresolved branch reaches rename?</summary>

Rename stalls until an older branch resolves (or retires) and frees its checkpoint.
</details>

<details><summary>Q3. On a checkpoint restore, what are the new ROB tail and the RMT?</summary>

Tail = entry right after the branch. RMT = the snapshot taken when the branch was renamed.
</details>

<details><summary>Q4. Why are exceptions handled lazily but branches eagerly?</summary>

Frequency. Mispredictions happen every few hundred instructions, so recovery latency directly hurts IPC. Exceptions are rare, so the simplest scheme (at retire) is good enough.
</details>
