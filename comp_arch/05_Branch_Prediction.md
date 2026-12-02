# 05 · Dynamic Branch Prediction: BTB, Smith Counters, gselect/gshare, Local, Hybrid

> **Source:** *pipe-dynamic-branch-prediction* deck (H&P §3.3).

[← 04 LSQ](04_LSQ_Memory_Disambiguation_Superscalar.md) · [Index](README.md) · Next: [06 Cache Basics →](06_Cache_Basics_Address_Decode.md)

---

## 1. Why predict, and what exactly?

The fetch stage must produce the **next PC every cycle**, but a branch's direction and target are only known in EX/MEM. Two questions need answers **in the fetch stage, using only the PC**:

| Question | Predicted by |
|---|---|
| Is this instruction a branch, and where does it go if taken? | **BTB** (Branch Target Buffer) |
| Taken or not taken? | **Direction predictor** (counters, gshare, …) |

### BTB entry and next-PC selection
| Field | Purpose |
|---|---|
| tag (PC) | is this PC a known branch? |
| type | conditional / jump / call / return |
| taken target | where to fetch if taken |
| prediction bits | (in the simple deck version: the previous outcome) |

```
           ┌── PC+4 ──────────┐
 PC ──►BTB─┤                  ├─► MUX ─► next PC
           └── BTB target ────┘     ▲
                                 hit && predict-taken
```
In the deck's 5-stage pipeline the branch is resolved and the BTB **trained in MEM**, so a misprediction costs **3 cycles** (IF, ID, EX squashed).

---

## 2. Bimodal counters (per PC)

### 1-bit: "same as last time"
Loop with **10 iterations** (9 T, then 1 N), executed repeatedly:
- Exit iteration: predict T, actually N → **miss**, bit becomes N.
- Next entry, first iteration: predict N, actually T → **miss**.
- **2 misses / 10 = 20 %**. *The single anomaly costs twice.*

### 2-bit Smith counter ⭐
```
 taken →
 00 SN ⇄ 01 WN ⇄ 10 WT ⇄ 11 ST
 predict N  N       T       T      (MSB = prediction)
 ← not taken
```
Need **two wrongs in a row** to flip the prediction (hysteresis). Same loop: the exit drops 11→10 (still predicts T), so re-entry is correct → **1 miss / 10 = 10 %**.

### ⭐ Trap: the toggle branch T N T N …
| Start state | T | N | T | N | Mispredict rate |
|---|---|---|---|---|---|
| **10 (WT)** | pred T ✓ → 11 | pred T ✗ → 10 | pred T ✓ → 11 | pred T ✗ → 10 | **50 %** |
| **01 (WN)** | pred N ✗ → 10 | pred T ✗ → 01 | pred N ✗ → 10 | pred T ✗ → 01 | **100 %** |

Counters exploit *bias*, not *patterns*. A 1-bit counter is also 100 % wrong here. A **pattern** needs **history**.

---

## 3. Correlating (global history) predictors

**BHR** = global Branch History Register: a shift register of the last *h* outcomes of **all** branches (1 = T).

| Predictor | Index into the counter table (PHT) |
|---|---|
| **gselect** | `{PC low bits , BHR}` (concatenation) |
| **gshare** | `PC low bits XOR BHR`: uses all bits for both, fewer aliasing conflicts for the same table size |

### ⭐ gselect walkthrough: two interleaved toggling branches A and D
A and D each alternate N, T, N, T… independently. The pattern is invisible per branch to bimodal-from-weak-N, but **with a 2-bit BHR the history captures it**: before A executes, the BHR holds (D's last, A's last…). Each (PC, history) pair gets its own counter and trains to the right answer.

| Step | Branch | Outcome | Prediction | Result |
|---|---|---|---|---|
| 1 | A1 | N | (cold) | **miss** → trains its counter |
| 2 | D1 | N | (cold) | **miss** |
| 3 | A2 | N | N | ✓ |
| 4 | D2 | N | N | ✓ |
| 5 | A3 | T | T | ✓ |
| 6 | D3 | T | T | ✓ |
| 7 | A4 | N | N | ✓ |
| 8 | D4 | N | N | ✓ |

After warm-up **only the cold misses remain**. The same branch with different history maps to **different counters**. *(The exact counter contents per step are in slides 23–31.)*

> **Why gshare?** With gselect, *m* PC bits + *h* history bits forces a trade between distinguishing branches and history length. XOR uses all n index bits for both; the cost is some aliasing.

### Local history: Yeh & Patt two-level
1st level: a **per-branch history table** (BHT, indexed by PC) holds each branch's own last *h* outcomes. 2nd level: that history indexes a PHT of 2-bit counters. It captures per-branch patterns (loops with a fixed trip count, T N T N) → **~96–98 %** accuracy.

### Hybrid / tournament
Two predictors (e.g. bimodal + gshare) plus a **chooser** table of 2-bit counters indexed by PC: it moves toward whichever component was right **when they disagree**. Each branch uses the predictor that suits it.

---

## 4. Common traps

| Trap | Correct |
|---|---|
| "The direction predictor gives the target" | Target comes from the **BTB** (and the RAS for returns) |
| "A 2-bit counter always beats a 1-bit one" | Toggle starting at 01: both are 100 % wrong |
| "gselect and gshare differ in how they update" | They differ only in **index formation** (concatenate vs XOR) |
| "Global history = this branch's history" | Global = **all** branches; local = per branch |
| "Mispredict penalty = 1 cycle" | = number of stages between fetch and resolution (3 here) |

---

## 5. Practice

<details><summary>Q1. A loop of 4 iterations (T T T N) repeats. Mispredict rate with 1-bit and with 2-bit (steady state)?</summary>

1-bit: 2/4 = 50 %. 2-bit (starts at 11): only the exit misses → 1/4 = 25 %.
</details>

<details><summary>Q2. gshare with 10-bit index: PC bits = 0x2F3, BHR = 0x155. Index?</summary>

0x2F3 XOR 0x155 = 0x1A6.
</details>

<details><summary>Q3. Which predictor nails a T T N repeated pattern of a single branch, after warm-up?</summary>

A local-history (Yeh/Patt) predictor with h ≥ 2 (global history also works if no other branches interfere).
</details>

<details><summary>Q4. What does the hybrid's chooser do when both components are correct?</summary>

Nothing. It only updates when they disagree.
</details>
