# 08 · Cache Performance: Average Access Time (AAT)

> **Source:** *AAT* deck.

[← 07 Replacement & Write](07_Cache_Replacement_Write_Policies.md) · [Index](README.md)

---

## 1. The formula, applied recursively

```
AAT = HT_L1 + MR_L1 × MP_L1
MP_L1 = AAT of the level below = HT_L2 + MR_L2 × MP_L2   (and so on down to memory)
```
| Term | Meaning |
|---|---|
| HT | hit time: paid by **every** access |
| MR | miss rate **local** to that level (misses / accesses *to that level*) |
| MP | miss penalty = time to get the block from below |

## 2. Worked examples

**One level:** HT = 1 ns, MR = 1 %, memory = 100 ns
`AAT = 1 + 0.01 × 100 = 2 ns`. The 1 % of misses **double** the access time.

**Add an L2:** HT_L2 = 12 ns, MR_L2 = 10 % (local)
`MP_L1 = 12 + 0.1 × 100 = 22 ns` → `AAT = 1 + 0.01 × 22 = 1.22 ns`.

> ⭐ **Why an L2?** L1 must stay small and fast (HT is on every access). L2 doesn't need to be fast, only to **turn most 100 ns trips into 12 ns trips**.

## 3. Traps

| Trap | Correct |
|---|---|
| Using L2's **global** miss rate in the recursive formula | Use the **local** rate; global = MR_L1 × MR_L2 |
| "AAT = HT·(1−MR) + MR·(HT+MP)" | That's the same thing. Don't double-count HT as only for hits |
| Reducing MR always helps | Not if HT rises more (larger, more associative caches) |

## 4. Practice

<details><summary>Q1. L1: 2 ns, 5 %; L2: 10 ns, 20 % local; memory 200 ns. AAT? Global L2 miss rate?</summary>

MP_L1 = 10 + 0.2 × 200 = 50 → AAT = 2 + 0.05 × 50 = 4.5 ns. Global = 0.05 × 0.2 = 1 %.
</details>

<details><summary>Q2. Option A: L1 1 ns, 4 % miss. Option B: L1 1.5 ns, 2 % miss. Miss penalty 50 ns. Which is better?</summary>

A: 1 + 2 = 3 ns. B: 1.5 + 1 = 2.5 ns. B is better.
</details>
