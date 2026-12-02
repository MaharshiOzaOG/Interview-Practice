# 04 · Load/Store Queue, Memory Disambiguation and Superscalar Complexity

> **Source:** *ILP2* slides 24–55.

[← 03 Recovery](03_Recovery_Exceptions_Checkpoints.md) · [Index](README.md) · Next: [05 Branch Prediction →](05_Branch_Prediction.md)

---

## 1. Why memory needs its own queue

Register dependences are visible at **decode** (the names are in the instruction), so renaming handles them. Memory dependences are only known after **address generation**: `st r1, 0(r4)` and `ld r2, 8(r6)` might or might not overlap. Memory can't be renamed like registers, so we need the **LSQ**.

## 2. The LSQ principles ⭐

| # | Rule | Reason |
|---|---|---|
| 1 | **Stores write the D$ only at retire**, in program order, non-speculatively | Precise state (no undoing memory) and WAW/WAR through memory handled for free |
| 2 | A store **executes** = compute its address + get its data → written **into its LSQ entry** | Makes it visible to younger loads early |
| 3 | A **load searches the LSQ for older stores** to the same address, **in parallel with the D$** | Memory RAW |
| 4 | If the **nearest older matching** store has data → **store-to-load forwarding** (use the LSQ data, ignore the D$) | Newest value |
| 5 | No match → use the D$ value | |

```
  LSQ (program order, head = oldest)
  ┌──────┬──────┬──────┬──────┬──────┐
  │ st A │ ld B │ st A'│ st C │ ld A │ ← searches OLDER entries, picks the NEAREST matching store (st A')
  └──────┴──────┴──────┴──────┴──────┘
```

### Unknown older store addresses: the key design choice
A load is ready, but an **older store hasn't computed its address yet**. Is it safe?

| Policy | Behaviour | Cost |
|---|---|---|
| **Conservative (disambiguation stall)** | Load waits until **all older store addresses are known** | Loses a lot of ILP; most loads don't alias |
| **Speculative** | Load goes ahead (the ROB lets us recover). When the older store later executes, it **searches younger loads** that already executed to the same address. A match → **load misspeculation** → mark it like a mispredict (flush from that load, or from the store's next instruction, and refetch) | Recovery cost only on real aliasing. Can add a **memory dependence predictor** to make repeat offenders wait |

> Who searches whom: **loads search older stores** (for forwarding). **Stores search younger loads** (to catch violations).

### Split LSQ: SQ + LQ
In practice there's a separate **Store Queue** and **Load Queue**. Each load records the `SQ_index` of the youngest older store at dispatch ("search the SQ from here back to the head"). Each store records the `LQ_index` ("check loads from here forward to the tail"). Program order between the two queues is maintained with these indices.

---

## 3. Superscalar: width N and its costs ⭐

Fetch/decode/rename/issue/retire **N per cycle**. What grows:

| Structure | Scaling with width N | Why it hurts |
|---|---|---|
| Register file (PRF/ROB) ports | **2N read, N write** | Area ~ ports², slower access |
| Wakeup | N tags broadcast per cycle × every IQ entry compares on 2 sources | Comparators = 2 × IQsize × N; long wires |
| Select | Pick N ready instructions per cycle | Tree arbiters, latency |
| **Bypass network** | Each FU input mux chooses from **N producers + RF → (N+1):1** (more with multiple stages) | Wires ~ N² |
| **Rename** | An N-instruction bundle renamed in **one cycle**: younger instructions must **cross-check** older ones *in the same bundle* (intra-group dependence). RMT ports: 2N read + N write | Compare logic ~ N² |
| Fetch | Need N instructions per cycle across cache-line boundaries and taken branches | See below |

**The trade-off:** IPC ↑ with width, but these structures sit on **critical loops** (wakeup–select, bypass), so **cycle time ↑**. Performance = IPC × frequency, so wider isn't automatically faster. This is why real cores cluster the FUs or pipeline the scheduler.

### Misaligned fetch
If the fetch group starts mid-line, a single-line read returns fewer than N instructions. **Fix:** an **interleaved (2-bank) I$**: even lines in bank 0, odd lines in bank 1. Read line *i* and line *i + 1* in the same cycle, then shift/merge to get N contiguous instructions.

---

## 4. Common traps

| Trap | Correct |
|---|---|
| "Stores write the cache when they execute" | Only at **retire** |
| "Forward from any older matching store" | From the **nearest (youngest) older** matching store |
| "Speculative loads can't be wrong because of the ROB" | They can be wrong; the ROB is what lets you **recover** |
| "Bypass mux is N:1" | **(N+1):1**: N producers plus the register file |
| "Renaming a bundle just reads the RMT N times" | Plus intra-bundle cross-checks, and the RMT writes for the same arch reg go to the youngest |

---

## 5. Practice

<details><summary>Q1. SQ (old→young): st A=5, st B=7, st A=9. A younger load of A executes. Value?</summary>

9: forwarded from the nearest older matching store (the second st A).
</details>

<details><summary>Q2. Same, but the second `st A`'s address is unknown when the load executes, under the speculative policy.</summary>

The load forwards 5 from the first st A. When the second store computes address A, it searches younger loads, finds the load, and signals a **load misspeculation**. The load and everything after it are squashed and replayed, and get 9.
</details>

<details><summary>Q3. A 4-wide machine with one bypass stage: what size is each operand mux?</summary>

5:1 (4 producers + register file).
</details>

<details><summary>Q4. Renaming `i1: add r1,r2,r3; i2: add r4,r1,r5` in the same cycle: where does i2's r1 come from?</summary>

From **i1's newly allocated tag** via the intra-bundle cross-check, not from the RMT (which still holds the old mapping at the start of the cycle).
</details>
