# 07 · Replacement (LRU Counters) and Write Policies

> **Source:** *cache3*.

[← 06 Cache Basics](06_Cache_Basics_Address_Decode.md) · [Index](README.md) · Next: [08 AAT →](08_Cache_Performance_AAT.md)

---

## 1. LRU with counters

Each way of a set has a counter of **log2(ASSOC)** bits; 0 = MRU, ASSOC−1 = LRU.

| Event | Update |
|---|---|
| **Hit** on way *w* with counter *c* | Every way with counter **< c** gets +1; way *w* ← 0 |
| **Miss** | Victim = the way with counter **ASSOC−1** (or an invalid way); then treat it like a hit on that way: all others +1, it ← 0 |

### Walkthrough: one 4-way set, trace A B C D D D B D E
| Access | Result | A | B | C | D | Note |
|---|---|---|---|---|---|---|
| A | miss | 0 | – | – | – | |
| B | miss | 1 | 0 | – | – | |
| C | miss | 2 | 1 | 0 | – | |
| D | miss | 3 | 2 | 1 | 0 | set full |
| D | hit | 3 | 2 | 1 | 0 | already MRU, no change |
| D | hit | 3 | 2 | 1 | 0 | |
| B | hit (c = 2) | 3 | **0** | **2** | **1** | only C, D (< 2) increment; A untouched |
| D | hit (c = 1) | 3 | **1** | 2 | **0** | only B increments |
| E | **miss → evict A** (counter 3) | **E: 0** | 2 | 3 | 1 | |

> ⭐ The trap: on a hit you only increment counters **smaller** than the hit way's. Incrementing all of them breaks the permutation.

---

## 2. Write policies

| On a write **hit** | Meaning |
|---|---|
| **Write-through (WT)** | Update this level **and** the next level |
| **Write-back (WB)** | Update only this level; set the **dirty** bit; write the block down on eviction |

| On a write **miss** | Meaning |
|---|---|
| **Write-allocate (WA)** | Bring the block in (like a read miss), then write it |
| **No-write-allocate (NA)** | Send the write to the next level; don't fill this cache |

Usual pairings: **WBWA** and **WTNA**.

> ⭐ **Dirty is relative to the next level**: "my copy differs from the level just below me", not necessarily from memory.

---

## 3. ⭐ Walkthrough: a 3-level hierarchy, three policy combinations

Initially byte X = **99** everywhere it exists; X is **in L2 but not in L1**. The CPU writes **X = 55**.

| Case | L1 policy | L2 policy | L1 | L2 | Memory |
|---|---|---|---|---|---|
| #1 | WBWA | WTNA | write miss → **allocate**: read the block from L2 (L2 *hit*), write 55 → **X = 55, dirty** | 99 (not told) | 99 |
| #2 | WTNA | WTNA | miss, no allocate → not present | write hit → **55**, write-through ↓ (clean) | **55** |
| #3 | WTNA | WBWA | not present | write hit → **55, dirty** | 99 |

Why it's tricky:
- In #1 the *write* to L1 turns into a *read* request to L2. L2's WT policy never runs until L1 evicts the dirty block.
- In #3 memory is stale, but the hierarchy is still correct: L2's dirty bit guarantees a write-back on eviction.
- In #2 every level stays clean, at the cost of write traffic on every store.

---

## 4. Practice

<details><summary>Q1. 8-way LRU: counters are 4 bits wide?</summary>

No, 3 bits (log2 8).
</details>

<details><summary>Q2. In case #1, L1 later evicts X. What happens in L2 and memory?</summary>

L1 writes the dirty block back to L2. For L2 that's a write hit; WT → L2 = 55 and memory = 55.
</details>

<details><summary>Q3. Why is WTNA a natural pairing?</summary>

With write-through, the next level already gets the data, so allocating on a write miss gives nothing unless the block is reread soon.
</details>
