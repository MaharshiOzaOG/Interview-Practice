# 04 · Load/Store Queue and Superscalar Complexity: slide-by-slide

> ILP2 slides 24–55.

[← 03](03_Recovery_Exceptions_Checkpoints.md) · [Index](README.md) · [05 →](05_Branch_Prediction.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | program / queue contents we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

---

## Part 1 · Why memory needs its own queue

> [!TIP]
> **❓ Renaming already removed WAR/WAW for registers. Why isn't that enough for memory?** *(explained here)*
> Register names are in the instruction bits, so dependences are known at **rename**. A memory address is only known after **AGEN** (address generation) in Execute: `st r1,0(r4)` and `ld r2,8(r6)` may or may not touch the same byte. And you can't "rename" memory addresses into ROB tags. So loads and stores need a separate structure that tracks them in program order and compares **addresses**: the LSQ.

![](img/ILP2/s024.png)

## Part 2 · The LSQ's life cycle (S25–S28)

> [!IMPORTANT]
> 🛑 **STOP 1: A new structure next to the ROB (S25–S28)**
>
> Watch the numbered red labels **1 → 4** on these slides:
> | # | Stage | In order? | Load | Store |
> |---|---|---|---|---|
> | 1 | Rename | in order | ROB entry | ROB entry |
> | 2 | Dispatch | in order | IQ entry + **LSQ entry at tail** | IQ entry + **LSQ entry at tail** |
> | 3 | Execute (after AGEN) | **OOO** | write address; **search older stores + D$** | write address **and value**; **search younger loads** |
> | 4 | Retire | in order | pop LSQ head; if `mis` → squash and refetch **from the load** | pop LSQ head; **now write the D$** |

![](img/ILP2/s025.png)
![](img/ILP2/s026.png)
![](img/ILP2/s027.png)
![](img/ILP2/s028.png)

---

## Part 3 · Principle #1: stores write the D$ only at retire (S29–S33)

![](img/ILP2/s029.png)

> [!TIP]
> **❓ Why can't a store write the cache as soon as it executes?**
> S29 gives two reasons:
> 1. **WAW through memory:** two stores to A could execute out of order. Retiring in order makes the last one in program order win.
> 2. **Speculation:** a store on a wrong path, or after an excepting instruction, would corrupt memory, and the ROB **can't undo memory**. At the head it's non-speculative.

> [!NOTE]
> 🎯 **LSQ (head → tail) in S30–S33**
> ```
> store A ← 10
> store A ← 20
> load
> store A ← 30
> load
> load
> ```
> Three stores to the **same address A**: a memory WAW.

![](img/ILP2/s030.png)
![](img/ILP2/s031.png)

📍 ★ The **youngest** store (A, 30) executes first. Address and value go into its LSQ entry only.

![](img/ILP2/s032.png)

📍 ★ Then store (A, 20) executes. Still nothing in the D$.

![](img/ILP2/s033.png)

📍 ★ The **oldest** store (A, 10) reaches the head → **retire → D$**. The others follow in order, so the final D$ A = 30 ✅, even though they executed 30 → 20 → 10.

---

## Part 4 · Principle #2: a load searches the LSQ *and* the D$ (S34–S36)

![](img/ILP2/s034.png)

> [!TIP]
> **❓ Why search the LSQ at all? Isn't the D$ the memory?**
> Because of principle #1: executed-but-unretired stores **aren't in the D$ yet**. The newest value of A might be sitting in the LSQ. Taking it from there is **store-to-load forwarding**.

> [!NOTE]
> 🎯 **Now:** store A 10 has retired (greyed, so D$ A = 10). D$ B = 666. Still in the LSQ: store A 20, store A 30.

![](img/ILP2/s035.png)

📍 The last load (A) searches **upward** (older entries) → the **nearest** older match is store A **30** → gets **30**.
Not 20 (an older match) and not 10 (the D$).

![](img/ILP2/s036.png)

📍 A load of **B**: no LSQ match → gets **666** from the D$.

> Rule: a load takes the value from the **nearest older matching store**. If there's no match, from the D$.

---

## Part 5 · Principle #3: what if an older store's address is unknown? (S37–S41)

![](img/ILP2/s037.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The memory-disambiguation decision (S37)**
>
> A load is ready, but an older store shows **address (?)**: it hasn't done AGEN yet.
> ```
> store  (?)    ← might be A, might be B, nobody knows yet
> load   B      ← ready to go. Safe?
> ```
> | Option | What happens | Cost |
> |---|---|---|
> | **Stall** ("memory disambiguation stall") | wait until all older store addresses are known | treats every load like a miss, even when the D$ has it |
> | **Speculate** | go now, predicting "no conflict" | if wrong: a load misprediction, recovered like a branch |

> [!TIP]
> **❓ Why would anyone speculate here?**
> Most loads **don't** alias the older stores. Stalling would delay nearly every load to save a rare case. Since the ROB can already recover from mispredictions, guessing "no conflict" is cheap.

### Case A: speculation was right (S38–S39)

![](img/ILP2/s038.png)

📍 Load **B** with an older store `(?)` → speculatively gets **666** from the D$.

![](img/ILP2/s039.png)

📍 ★ The store executes late: it's **A, 30**. It searches **younger** loads (arrow down) for a match with A → load B doesn't match → "confirmed OK".

### Case B: speculation was wrong (S40–S41)

![](img/ILP2/s040.png)

📍 Load **A** with an older store `(?)` → the nearest *known* match is store A 20 → speculatively gets **20**.

![](img/ILP2/s041.png)

> [!IMPORTANT]
> 🛑 **STOP 3: A load misprediction (S41)**
>
> The store `(?)` executes: it's **A, 30**, and it sits *between* store A 20 and the load. It searches younger loads → **load A already executed** → it should have gotten **30**, not 20 ⚡.
> - The store **posts `mis` in the load's ROB entry**.
> - When the load reaches the ROB head: squash, and **refetch starting at the load itself** (S45).
> - This time it's the oldest instruction, so all older stores have committed and it reads the right value.
>
> **Direction of searches**
> ```
> LOAD  executes → searches OLDER stores (up)    → to FORWARD a value
> STORE executes → searches YOUNGER loads (down) → to CATCH a wrong load
> ```

---

## Part 6 · Splitting into SQ + LQ (S42–S46)

![](img/ILP2/s042.png)

> [!TIP]
> **❓ Why split one queue into two?**
> S42: loads only ever search **stores**, and stores only search **loads**. A unified queue makes every search scan both kinds. Two queues = smaller associative searches (CAMs) = faster and less power.
> The catch: each instruction must remember **where it sits in the other queue**.

![](img/ILP2/s043.png)
![](img/ILP2/s044.png)
![](img/ILP2/s045.png)

| | Gets at Dispatch | Search at Execute |
|---|---|---|
| **Store** | its SQ entry + **LQ_index** = current LQ tail ("loads after me start here") | LQ from LQ_index to LQ_tail, same address, already executed → **mispredicted load** |
| **Load** | its LQ entry + **SQ_index** = current SQ tail ("stores before me end here") | SQ from SQ_head to SQ_index, **nearest** same address → forward, else the D$ |

![](img/ILP2/s046.png)

📍 Beyond this course: memory dependence predictors (learn which loads tend to conflict and make them wait).

---

## Part 7 · Superscalar: N instructions per cycle (S47–S55)

![](img/ILP2/s048.png)
![](img/ILP2/s049.png)

> [!IMPORTANT]
> 🛑 **STOP 4: What makes N-wide hard (S49)**
>
> | Structure | N-wide cost | Why |
> |---|---|---|
> | Register file (ARF + ROB) | **2N read, N write** ports | 2 sources and 1 result per instruction |
> | RMT | 2N read, N write | same |
> | Rename bundle | **cross-check logic** | instruction 2 may read what instruction 1 writes *in the same cycle*; the RMT doesn't have it yet |
> | IQ | find N free entries, N write ports, **N wakeup ports**, N select arbiters | |
> | Bypass | N buses spanning all lanes, **(N+1):1 mux** at each input | N lanes + the value from the IQ |
> | Fetch | interleaved I$, predict several branches per cycle | a taken branch ends the bundle early |

![](img/ILP2/s050.png)

> [!TIP]
> **❓ Why not just make it as wide as possible?**
> S50: every structure above gets bigger and slower, so the **clock period grows**. Performance = IPC × frequency. Widening raises IPC but can lower frequency more. Real designs balance the two, or pay with custom circuits and power ("have your cake and eat it too").

### Case study: fetching 4 instructions per cycle

![](img/ILP2/s051.png)
![](img/ILP2/s052.png)

📍 4 instructions per 16 B block. If a taken branch lands **mid-block**, one block read gives fewer than 4 useful instructions.

![](img/ILP2/s053.png)

📍 Fix 1: read **two blocks** with a dual-ported I$. Works, but two ports are **expensive**.

![](img/ILP2/s054.png)
![](img/ILP2/s055.png)

> [!TIP]
> **❓ Why does interleaving work as a cheaper fix?** (S54)
> We never need *any* two blocks, only **two consecutive** blocks (n and n+1). Consecutive blocks always have one even and one odd address, so put even blocks in bank 0 and odd blocks in bank 1. Each bank has one port, both are read in the same cycle → always 4 instructions (unless a taken branch cuts the bundle short).

---

**Quick check** (answers hidden):

<details><summary>1. LSQ (old→young): st A=5, st B=7, st A=9, ld A. What does the load get?</summary>

9: the nearest older matching store.
</details>

<details><summary>2. Same, but the second `st A` has an unknown address when the load executes (speculative policy).</summary>

The load forwards 5. Later the store resolves to A, finds the younger executed load, and posts a misprediction. The load is re-fetched and gets 9.
</details>

<details><summary>3. A 4-wide machine: register-file ports? Bypass mux size?</summary>

8 read and 4 write ports; a 5:1 mux.
</details>
