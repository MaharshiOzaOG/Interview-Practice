# 06 · Cache Basics and Address Decoding: slide-by-slide

> *cache2a* (14 slides, concept) + *cache2b* (33 slides, worked examples).

[← 05](05_Branch_Prediction.md) · [Index](README.md) · [07 →](07_Cache_Replacement_Write_Policies.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | cache config / address trace we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

---

## Part 1 · Building the address fields from scratch (cache2a S2–S6)

![](img/C2a/s002.png)

📍 Memory = 2³² bytes, one address per byte.

![](img/C2a/s003.png)

📍 Group bytes into **blocks** (8 B here). The low 3 bits (**block offset**) pick the byte *inside* a block.

> [!TIP]
> **❓ Why does the professor say the offset bits are "irrelevant for hit or miss"?** (S3)
> The cache moves whole blocks. If any byte of a block is cached, all of them are. So hit/miss depends only on the **block address** (the upper bits). The offset is used only *after* a hit, to pick the bytes.

![](img/C2a/s004.png)
![](img/C2a/s005.png)

📍 4 sets → the **lowest 2 bits of the block address = index** = which set. Dashed lines: block 0 → set 0, block 1 → set 1, … block 4 → set 0 again.

![](img/C2a/s006.png)

> [!IMPORTANT]
> 🛑 **STOP 1: Why the tag exists (S6)**
>
> Many blocks share one set (blocks 0, 4, 8… all go to set 0). The set alone can't say **which** one is in there. So store the remaining high bits, the **tag**, next to the data, plus a **valid** bit.
> ```
>  | ←──── block address ────→ | ← offset → |
>  | ←── tag ──→ | ← index ──→ |
>    "which one"   "which set"   "which byte"
> ```

---

## Part 2 · Three organizations, one picture (cache2a S7–S14)

![](img/C2a/s007.png)

📍 **Direct-mapped** (26 | 3 | 3): index → 1 block → **one** tag compare.

![](img/C2a/s008.png)

📍 **2-way**, same size: index is **1 bit shorter**, tag 1 bit longer, **two** compares in parallel, then a mux picks the hitting way.

![](img/C2a/s009.png)

📍 **Fully associative**: **no index**, no row decoder. One comparator **per block**.

> [!TIP]
> **❓ Same 64 B cache in all three: why does the index shrink as associativity grows?**
> More ways per set → fewer sets → fewer index bits needed. Those bits move into the tag. DM: 8 sets (3 bits). 2-way: 4 sets (2 bits). FA: 1 set (0 bits).

![](img/C2a/s010.png)
![](img/C2a/s011.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The one equation (S10–S11)**
> ```
>   SIZE = #sets × ASSOC × BLOCKSIZE      ⟹      #sets = SIZE / (ASSOC × BLOCKSIZE)
>
>   offset = log2(BLOCKSIZE)    index = log2(#sets)    tag = address bits − index − offset
> ```
> SIZE counts **data only**: valid bits, dirty bits, tags and LRU counters are "metadata" and aren't included.

![](img/C2a/s012.png)
![](img/C2a/s013.png)
![](img/C2a/s014.png)

📍 Red boxes: **DM = a single column** (1 way). **FA = a single row** (1 set). Everything is just "N-way".

---

## Part 3 · Worked example 1: direct-mapped (cache2b S1–S19)

![](img/C2b/s004.png)
![](img/C2b/s005.png)
![](img/C2b/s006.png)

📍 Hit = `valid AND (stored tag == address tag)`.

> [!NOTE]
> 🎯 **256 B, direct-mapped, 32 B blocks, 32-bit addresses**
> #sets = 256 / (1·32) = **8** → offset **5**, index **3**, tag **24**.
> Shortcut (S9): **tag = top 6 hex digits**, and **index = top 3 bits of the last byte**.

![](img/C2b/s007.png)
![](img/C2b/s008.png)
![](img/C2b/s009.png)
![](img/C2b/s010.png)

📍 The answer table: red bits = index.

| Address | Tag | Last byte | Set | Result |
|---|---|---|---|---|
| FF0040E0 | FF0040 | **111**00000 | 7 | Miss |
| BEEF005C | BEEF00 | **010**11100 | 2 | Miss |
| FF0040E2 | FF0040 | **111**00010 | 7 | Hit |
| FF0040E8 | FF0040 | **111**01000 | 7 | Hit |
| 101078 | 1010 | **011**11000 | 3 | Miss |
| 2183E0 | 2183 | **111**00000 | 7 | **Miss / Replace** FF0040 |
| 101064 | 1010 | **011**00100 | 3 | Hit |
| 12255C | 1225 | **010**11100 | 2 | **Miss / Replace** BEEF00 |
| 122544 | 1225 | **010**00100 | 2 | Hit |

**4 hits, 2 replacements.** Now flip through what the hardware does for each one:

![](img/C2b/s011.png)

📍 FF0040E0 → set 7, valid 0 → **MISS**, fetch the block from memory.

![](img/C2b/s012.png)

📍 BEEF005C → set 2 → **MISS**.

![](img/C2b/s013.png)
![](img/C2b/s014.png)

📍 FF0040E2, FF0040E8 → set 7, tag matches → **HIT** (same block, different offset).

![](img/C2b/s015.png)

📍 101078 → set 3 → **MISS**.

![](img/C2b/s016.png)

📍 2183E0 → set 7 is valid but holds **FF0040** ≠ 2183 → **MISS & REPLACE**.

> [!TIP]
> **❓ Set 7 got replaced although sets 0, 1, 4, 5, 6 are empty. Why?**
> In a direct-mapped cache each block has exactly **one** allowed place. FF0040 and 2183 both map to set 7, so they evict each other. This is a **conflict** miss, and it's what associativity fixes (Part 4).

![](img/C2b/s017.png)

📍 101064 → set 3, tag 1010 → **HIT**.

![](img/C2b/s018.png)

📍 12255C → set 2 holds BEEF00 → **MISS & REPLACE**.

![](img/C2b/s019.png)

📍 122544 → set 2, tag 1225 → **HIT**.

---

## Part 4 · Worked example 2: 2-way set-associative (cache2b S20–S31)

![](img/C2b/s020.png)
![](img/C2b/s021.png)

📍 Two tag arrays, two comparators. The hitting way selects its block (red and blue arrows).

> [!NOTE]
> 🎯 **256 B, 2-way, 32 B blocks**
> #sets = 256 / (2·32) = **4** → offset **5**, index **2**, tag **25**.
> ⚠ The tag is no longer a whole number of hex digits: **tag = address >> 7**.
> The trace is a **different, shorter** sequence than example 1.

![](img/C2b/s022.png)
![](img/C2b/s023.png)

📍 FF0040E0 split into binary: tag = **1FE0081**, index = **11** (3), offset 00000.

![](img/C2b/s024.png)

| Address | Tag | Set | Result |
|---|---|---|---|
| FF0040E0 | 1FE0081 | 3 | Miss |
| BEEF005C | 17DDE00 | 2 | Miss |
| 101078 | 2020 | 3 | Miss (free way) |
| FF0040E2 | 1FE0081 | 3 | Hit |
| 101078 | 2020 | 3 | Hit |
| 2183E0 | 4307 | 3 | **Miss / Replace LRU** |
| 101064 | 2020 | 3 | Hit |

![](img/C2b/s025.png)
![](img/C2b/s026.png)
![](img/C2b/s027.png)

📍 101078 → set 3 already holds 1FE0081, but **way 1 is free** → no eviction. In the DM cache this would have conflicted.

![](img/C2b/s028.png)

📍 FF0040E2 → hit in **way 0** (green ★ under way 0). 1FE0081 is now the **MRU** block.

![](img/C2b/s029.png)

📍 101078 → hit in **way 1** (★). Now **2020 is MRU** and 1FE0081 is LRU.

![](img/C2b/s030.png)

> [!IMPORTANT]
> 🛑 **STOP 3: "Miss & replace LRU block" (S30)**
>
> 2183E0 → set 3 → tag 4307 matches neither way. The set is full → evict the **least recently used** one.
> | Set 3 | way 0 | way 1 |
> |---|---|---|
> | before | 1FE0081 (**LRU**: last used at access 4) | 2020 (MRU: used at access 5) |
> | after | **4307** | 2020 |
> Picking the right victim matters: the very next access (101064) uses **2020** → hit.

![](img/C2b/s031.png)

📍 101064 → tag 2020 → **HIT** (★ way 1). Totals: **3 hits, 1 replacement.**

---

## Part 5 · How to write answers on exams (S32–S33)

![](img/C2b/s032.png)
![](img/C2b/s033.png)

| Rule | |
|---|---|
| Sets | list in **ascending** order |
| Ways within a set | **MRU → LRU** (left to right) |
| Tags | **hex**, no leading zeros, no `0x` |
| Invalid block | `-` |
| Index | decimal or hex |

---

**Quick check** (answers hidden):

<details><summary>1. 32 KB, 8-way, 64 B blocks, 32-bit addresses. Field widths?</summary>

#sets = 32768 / (8·64) = 64 → index 6, offset 6, tag 20.
</details>

<details><summary>2. Fully associative 1 KB with 32 B blocks: how many index bits and comparators?</summary>

0 index bits; 32 comparators (one per block).
</details>
