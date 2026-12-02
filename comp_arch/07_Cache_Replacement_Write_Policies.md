# 07 · Replacement (LRU) and Write Policies: slide-by-slide

> *cache3* slides 1–20.

[← 06](06_Cache_Basics_Address_Decode.md) · [Index](README.md) · [08 →](08_Cache_Performance_AAT.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | trace / setup we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

---

## Part 1 · One generic cache (S2–S4)

![](img/C3/s002.png)
![](img/C3/s003.png)

📍 The table: a 128 B cache with 16 B blocks → DM (8 sets × 1), 2-way (4 × 2), FA (1 × 8). Same equation every time.

![](img/C3/s004.png)

> [!TIP]
> **❓ Why does the professor stress "you don't specify fully-associative" for Project 1?**
> Because FA is just `ASSOC = SIZE / BLOCKSIZE`. If your simulator handles general N-way, DM and FA come for free. No special cases.

---

## Part 2 · LRU with counters (S5–S7)

![](img/C3/s005.png)
![](img/C3/s006.png)

> [!IMPORTANT]
> 🛑 **STOP 1: The LRU counter rules (S6)**
>
> Each block in a set has a counter of **log2(ASSOC)** bits. 0 = MRU, ASSOC−1 = LRU.
> | Event | Update |
> |---|---|
> | **Hit** on a block with counter *c* | blocks with counter **< c** get +1; the hit block ← 0 |
> | **Miss** | victim = the block with counter **ASSOC−1**; new block ← 0; **all** others +1 |

> [!TIP]
> **❓ On a hit, why only increment the counters *smaller* than c?**
> Blocks that were *less* recent than the hit block (counter > c) don't change their order relative to anyone else. Only the ones that were *more* recent slide back by one. Incrementing everybody would push a counter past ASSOC−1 and break the ordering.

> [!NOTE]
> 🎯 **S7:** 4-way set, trace **A B C D D D B D E**. Counters in parentheses. The set starts empty with counters (0)(1)(2)(3).

![](img/C3/s007.png)

📍 Read the slide row by row (the blue arrows):

| Access | way0 | way1 | way2 | way3 | Note |
|---|---|---|---|---|---|
| start | (0) | (1) | (2) | (3) | empty |
| A miss | (1) | (2) | (3) | **A(0)** | fills the way with counter 3 |
| B miss | (2) | (3) | **B(0)** | A(1) | |
| C miss | (3) | **C(0)** | B(1) | A(2) | |
| D miss | **D(0)** | C(1) | B(2) | A(3) | set full |
| D hit ×2 | D(0) | C(1) | B(2) | A(3) | already MRU → no change |
| B hit (c = 2) | D(**1**) | C(**2**) | **B(0)** | A(3) | only D, C (< 2) move; A untouched |
| D hit (c = 1) | **D(0)** | C(2) | B(**1**) | A(3) | only B (counter 0 < 1) moves |
| **E miss** | D(1) | C(3) | B(2) | **E(0)** | victim = A (counter 3) |

---

## Part 3 · Writes: two separate questions (S8–S15)

![](img/C3/s008.png)

> [!TIP]
> **❓ Why does the professor split writes into *two* questions?**
> They're independent decisions:
> 1. **Write update:** on a write **hit**, do I also update the level below?
> 2. **Write allocate:** on a write **miss**, do I bring the block in?
> Any combination is possible, but two pairings are typical (S13).

![](img/C3/s009.png)

📍 **Write-through (WT):** update this cache **and** the next level every time.

![](img/C3/s010.png)
![](img/C3/s011.png)
![](img/C3/s012.png)

📍 **Write-back (WB):** update only this cache, set the **dirty (D) bit**. When a dirty block is **evicted**, the whole block is written down ("writeback").

| | Write-through | Write-back |
|---|---|---|
| Traffic to next level | every store | only on dirty eviction |
| Needs a dirty bit | no | yes |
| Next level always up to date | yes | no |

![](img/C3/s013.png)
![](img/C3/s014.png)

📍 **WTNA** write miss: the write goes **straight to the next level**; the cache stays empty.

![](img/C3/s015.png)

📍 **WBWA** write miss: the block is **brought in** (like a read miss), written, marked **D**.

> [!TIP]
> **❓ Why are WB + WA and WT + NA the natural pairs?** *(explained here)*
> - With WB, writes are cheap only if the block is **in** the cache, so allocate.
> - With WT, every write goes down anyway, so allocating just wastes a fetch, unless the block is read again soon.

---

## Part 4 · Dirty means "different from the level *just below*" (S16–S17)

![](img/C3/s016.png)
![](img/C3/s017.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The key meaning of the dirty bit (S16)**
>
> A block is dirty **in a given cache** if it differs from the **nearest copy below it**, not necessarily from main memory. And each cache follows **its own** write policy (S17): L1 can be WBWA while L2 is WTNA.

---

## Part 5 · The 3-hierarchy exercise (S18–S20)

> [!NOTE]
> 🎯 **S18 setup**
> - 4-byte blocks.
> - Block X = `0 0 99 0`.
> - X is **in L2 and memory, NOT in L1** (it was evicted from L1 earlier).
> - The CPU writes byte 3 of X: **99 → 55**.
> - Three hierarchies differ only in their policies.

![](img/C3/s018.png)
![](img/C3/s019.png)
![](img/C3/s020.png)

| Hier. | L1 | L2 | What happens | L1 | L2 | Memory |
|---|---|---|---|---|---|---|
| #1 | **WBWA** | WTNA | L1 write miss → allocate → **read** X from L2 → write 55 in L1 | `0 0 55 0` **dirty** | `0 0 99 0` **clean** | 99 |
| #2 | WTNA | WTNA | L1 miss, no allocate → write goes to L2: hit, WT → write goes to memory | – | 55, **clean** | **55** |
| #3 | WTNA | **WBWA** | L1 miss, no allocate → L2 write hit, WB → stop here | – | 55, **dirty** | 99 |

> [!TIP]
> **❓ In #1 L2 is write-through, so why doesn't memory get 55?**
> L2 **never received a write**. L1's write-allocate turned the store into a **read** request to L2. L2's write policy only kicks in later, when L1 evicts its dirty copy and writes it back to L2.

> [!TIP]
> **❓ In #1, L2 says "clean" while holding 99. Isn't that stale?**
> "Clean" in L2 means *L2 = memory* (the level below L2). The newer data lives **above** L2, in L1, which is marked dirty. Dirty is always relative to the level below.

---

**Quick check** (answers hidden):

<details><summary>1. In hierarchy #1, L1 later evicts X. What happens?</summary>

L1 writes X back to L2 (it's dirty). For L2 that's a write hit, and L2 is WT, so L2 = 55 and memory = 55.
</details>

<details><summary>2. 8-way LRU: how many bits per counter?</summary>

3.
</details>
