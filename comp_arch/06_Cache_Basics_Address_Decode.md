# 06 · Cache Organization, Address Decode and Trace Walkthroughs

> **Source:** *cache2a*, *cache2b* (H&P App. B).

[← 05 Branch Prediction](05_Branch_Prediction.md) · [Index](README.md) · Next: [07 Replacement & Write Policies →](07_Cache_Replacement_Write_Policies.md)

---

## 1. One formula covers everything

```
#sets = SIZE / (ASSOC × BLOCKSIZE)
offset bits = log2(BLOCKSIZE)    index bits = log2(#sets)    tag bits = addr bits − index − offset

 | ←──────── tag ────────→ | ← index → | ← offset → |
```
| Organization | ASSOC | #sets |
|---|---|---|
| Direct-mapped | 1 | SIZE / BLOCKSIZE |
| N-way set-associative | N | SIZE / (N·BLOCKSIZE) |
| Fully associative | SIZE / BLOCKSIZE | **1** (index = 0 bits) |

> ⭐ The professor's point: **all three are "N-way"**. DM is 1-way, FA is (#blocks)-way. Only one formula is needed.

Lookup: index → read **all ways** of that set in parallel → compare tags (and valid) → hit way → offset selects the byte(s).

---

## 2. Walkthrough 1: 256 B direct-mapped, 32 B blocks, 32-bit addresses

8 sets → **offset 5, index 3, tag 24** bits. Trick: with a 5-bit offset and 3-bit index, **index = bits 7:5 = top 3 bits of the low byte**, and **tag = address without its last two hex digits**.

| # | Address | Low byte (binary) | Set | Tag | Result | Set state after |
|---|---|---|---|---|---|---|
| 1 | FF0040E0 | **111**0 0000 | 7 | FF0040 | Miss | 7: FF0040 |
| 2 | BEEF005C | **010**1 1100 | 2 | BEEF00 | Miss | 2: BEEF00 |
| 3 | FF0040E2 | 111… | 7 | FF0040 | **Hit** (same block) | |
| 4 | FF0040E8 | 111… | 7 | FF0040 | **Hit** | |
| 5 | 00101078 | **011**1 1000 | 3 | 001010 | Miss | 3: 001010 |
| 6 | 002183E0 | 111… | 7 | 002183 | **Miss + Replace** (FF0040 evicted) | 7: 002183 |
| 7 | 00101064 | **011**0 0100 | 3 | 001010 | **Hit** | |
| 8 | 0012255C | 010… | 2 | 001225 | **Miss + Replace** (BEEF00 evicted) | 2: 001225 |
| 9 | 00122544 | **010**0 0100 | 2 | 001225 | **Hit** | |

**5 misses, 4 hits, 2 replacements.** Final: set 2 = 1225, set 3 = 1010, set 7 = 2183; all others invalid.

## 3. Walkthrough 2: same trace, 256 B **2-way**, 32 B blocks

4 sets → **offset 5, index 2, tag 25**. Index = bits 6:5; tag = address >> 7.

| # | Address | Set | Tag (hex) | Result | Set contents (MRU, LRU) |
|---|---|---|---|---|---|
| 1 | FF0040E0 | 3 | 1FE0081 | Miss | 3: 1FE0081, – |
| 2 | BEEF005C | 2 | 17DDE00 | Miss | 2: 17DDE00, – |
| 3 | FF0040E2 | 3 | 1FE0081 | Hit | |
| 4 | FF0040E8 | 3 | 1FE0081 | Hit | |
| 5 | 00101078 | 3 | 2020 | Miss (free way) | 3: 2020, 1FE0081 |
| 6 | 002183E0 | 3 | 4307 | **Miss + Replace LRU 1FE0081** | 3: 4307, 2020 |
| 7 | 00101064 | 3 | 2020 | **Hit** (would have been a miss if the LRU choice were wrong) | 3: 2020, 4307 |
| 8 | 0012255C | 2 | 244A | Miss (free way) | 2: 244A, 17DDE00 |
| 9 | 00122544 | 2 | 244A | Hit | |

Associativity turned the two **conflict** replacements of the DM cache into free-way fills.

### Exam formatting rules (from the deck)
- List sets in **ascending** order; within a set, ways **MRU → LRU**.
- Tags in **hex**; mark invalid ways with **"–"**; show the dirty bit "D" where the policy has one.

---

## 4. Effects of the parameters

| Increase… | Miss rate | Hit time / cost | Note |
|---|---|---|---|
| Size | ↓ (capacity) | ↑ | |
| Associativity | ↓ (conflict) | ↑ (more comparators, way-mux) | Diminishing returns past ~8-way |
| Block size | ↓ first (spatial locality), then **↑** | ↑ miss penalty | Fewer blocks → **cache pollution**: unused bytes evict useful data |

**Block-size example (256 B cache, a program touching scattered data):** 16/32/64/128 B blocks gave 16/8/4/4 compulsory misses. Past 64 B, the extra bytes are never used and conflicts rise, so **64 B was best**.

---

## 5. Practice

<details><summary>Q1. 32 KB, 8-way, 64 B blocks, 48-bit addresses. Field widths?</summary>

Sets = 32768/(8·64) = 64 → index 6, offset 6, tag 36.
</details>

<details><summary>Q2. In walkthrough 1, which accesses are conflict misses?</summary>

#6 and #8. The 2-way cache avoided both replacements.
</details>

<details><summary>Q3. Fully associative 1 KB, 32 B blocks: index bits?</summary>

0. One set of 32 ways; tag = addr − 5 bits.
</details>
