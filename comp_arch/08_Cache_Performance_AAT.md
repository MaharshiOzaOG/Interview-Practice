# 08 · Cache Performance: AAT, Cache Parameters, Adding an L2: slide-by-slide

> *AAT* deck, slides 1–12 (13–15 are old backup slides).

[← 07](07_Cache_Replacement_Write_Policies.md) · [Index](README.md) · [09 →](09_PPA_OOO_Width_IQ_ROB.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | the numbers we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

---

## Part 1 · The formula (S2–S4)

![](img/AAT/s002.png)

| Factor | Meaning | Depends on |
|---|---|---|
| **HT** hit time | time to search the cache | config, circuits, technology |
| **MR** miss rate | misses / references | config **and** the program |
| **MP** miss penalty | time to bring a block in | what's below (memory, L2…) |

![](img/AAT/s003.png)

> [!IMPORTANT]
> 🛑 **STOP 1: Where AAT = HT + MR × MP comes from (S3)**
> ```
> Total time = (#refs × HT) + (#misses × MP)       ← every access pays HT, misses pay MP extra
> AAT = Total / #refs = HT + (#misses / #refs) × MP = HT + MR × MP
> ```

> [!TIP]
> **❓ Why is HT paid by misses too?**
> You only discover a miss **after** searching the cache. Every access pays HT, and misses pay MP on top.

![](img/AAT/s004.png)

📍 HT comes from circuit design, MR from a simulator (Project 1), MP from system analysis.
**AAT = 1 ns + 0.01 × 100 ns = 2 ns**. A 1 % miss rate **doubles** the access time.

---

## Part 2 · Turning the knobs (S5–S9)

![](img/AAT/s005.png)

📍 Every knob moves HT, MR or MP, often in opposite directions.

![](img/AAT/s006.png)

📍 **Bigger cache:** MR ↓ (towards the compulsory-only floor), HT ↑. The shaded "diminishing returns" area: a tiny MR gain costs a lot of HT and chip area.

![](img/AAT/s007.png)

📍 **More associativity:** conflict misses ↓, HT ↑ and energy ↑. 4- or 8-way is "almost" fully associative.

![](img/AAT/s008.png)

📍 **Bigger blocks:** MR goes down, then **up** (a U-curve).

> [!TIP]
> **❓ Why does the miss rate rise again with large blocks?** (S8)
> The cache size is fixed, so bigger blocks = **fewer** blocks. At first, more spatial locality wins (fewer compulsory misses). Past a point, each block drags in bytes nobody uses (**cache pollution**), and there aren't enough blocks left to hold all the useful data.

> [!NOTE]
> 🎯 **S9 example:** a 256 B cache; the program uses the dotted bytes in memory.

![](img/AAT/s009.png)

| Block size | # blocks fit | Result |
|---|---|---|
| 16 B | 16 | 16 compulsory misses |
| 32 B | 8 | 8 compulsory |
| **64 B** ⭐ | 4 | **4 compulsory**: best |
| 128 B | 2 | 4 compulsory **+ many capacity misses**: four 128 B blocks can't fit (dashed = pollution) |

---

## Part 3 · Why add an L2 (S10–S12)

![](img/AAT/s010.png)

> [!TIP]
> **❓ Why not just keep making L1 bigger?** (S10)
> Look at the AAT curve: at first, the MR drop beats the HT increase. Past the bottom of the curve, the HT increase dominates. Every access pays L1's HT, so a slow L1 hurts *everything*. Instead, keep L1 small and fast, and make **misses cheaper** with a larger, slower L2 that catches L1's capacity and conflict misses.

![](img/AAT/s011.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The formula becomes recursive (S11)**
> ```
> AAT    = HT_L1 + MR_L1 × MP_L1
> MP_L1  = AAT_L2 = HT_L2 + MR_L2 × MP_L2
> MP_L2  = main memory access time
> ```
> L2 doesn't change L1's hit time or miss rate. It only shrinks **L1's miss penalty**.

> [!NOTE]
> 🎯 **S12 numbers:** L1 HT 1 ns, MR 0.01 · L2 HT 12 ns, MR 0.1 · memory 100 ns

![](img/AAT/s012.png)

| | L1 only | L1 + L2 |
|---|---|---|
| MP_L1 | 100 ns | 12 + 0.1 × 100 = **22 ns** |
| AAT | 1 + 0.01 × 100 = **2 ns** | 1 + 0.01 × 22 = **1.22 ns** |

📍 Bottom right: 1,000,000 references → 10,000 reach L2 → 1,000 reach memory.

> [!TIP]
> **❓ L2's miss rate is 10 %, which sounds terrible. Why is it fine?**
> It's a **local** miss rate: L2 only sees the hard 1 % that L1 missed. Out of all CPU references, only 1,000 / 1,000,000 = **0.1 %** go to memory (the **global** miss rate = 0.01 × 0.1). Always use the **local** rate in the recursive formula.

<details><summary>Slides 13–15: old backup slides (an earlier version of the block-size example)</summary>

<img src="img/AAT/s014.png" width="700">
<img src="img/AAT/s015.png" width="700">
</details>

---

**Quick check** (answers hidden):

<details><summary>1. L1: 2 ns, 5 %. L2: 10 ns, 20 % local. Memory 200 ns. AAT? Global L2 miss rate?</summary>

MP_L1 = 10 + 0.2 × 200 = 50 → AAT = 2 + 0.05 × 50 = 4.5 ns. Global = 0.05 × 0.2 = 1 %.
</details>

<details><summary>2. L1 A: 1 ns, 4 % misses. L1 B: 1.5 ns, 2 %. Miss penalty 50 ns. Which is better?</summary>

A: 1 + 2 = 3 ns. B: 1.5 + 1 = 2.5 ns. B is better: the HT increase was worth it.
</details>
