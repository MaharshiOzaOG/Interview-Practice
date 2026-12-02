# 05 · Dynamic Branch Prediction: slide-by-slide

> *pipe-dynamic-branch-prediction* deck, slides 1–37. Pipeline context: a 5-stage pipeline where branches resolve in **MEM**.

[← 04](04_LSQ_Memory_Disambiguation_Superscalar.md) · [Index](README.md) · [06 →](06_Cache_Basics_Address_Decode.md)

| Marker | Means |
|---|---|
| 🎯 (blue) | branch / pattern we're tracking |
| 📍 | where to look on the slide |
| ❓ **Why?** (green) | questioning the professor's point |
| 🛑 **STOP** (purple) | critical point |

```
 BTB (is it a branch? where to?) ──► 1-bit ──► 2-bit Smith ──► gselect / gshare (global) ──► Yeh/Patt (local) ──► hybrid
                                     "same as     "needs 2 wrong   "other branches tell         "my own past       pick the best
                                      last time"   to flip"         me what I'll do"             pattern"           per branch
```

---

## Part 1 · Predicting in IF: the BTB (S2–S7)

![](img/BP/s002.png)

> [!TIP]
> **❓ The pipeline already "predicts not-taken" by fetching PC+4. Why do better?**
> S2: not-taken branches are free, but **every taken branch costs 3 cycles** (IF, ID, EX squashed when MEM redirects). Loops are mostly taken, so that's the common case. To fetch the target in IF we must know **three things using only the PC**: is it a branch? its target? taken or not?

![](img/BP/s003.png)

📍 The BTB is a small cache indexed by **PC**: tag, **branch type**, **taken target**, **prev. outcome**.

![](img/BP/s004.png)
![](img/BP/s005.png)

| | IF stage (predict) | MEM stage (train) |
|---|---|---|
| BTB **hit** | it's a branch → predict = prev. outcome; target from the BTB | update prev. outcome if it changed |
| BTB **miss** | assume "not a branch / not taken" → PC+4 | if it's a branch, **allocate** it |

![](img/BP/s006.png)
![](img/BP/s007.png)

> [!IMPORTANT]
> 🛑 **STOP 1: The next-PC mux (S7)**
> ```
>  prediction = BTB_hit && prev_outcome == 1
>  misprediction (in MEM) = is_branch && prediction != outcome
>
>                ┌ NPC (PC+4) in IF ─────────────┐
>                ├ TAKEN_TARGET from BTB in IF ──┤  normal: chosen by the prediction
>  next PC ◄─MUX─┤                               │
>                ├ NPC carried to MEM ───────────┤  recovery: chosen when MEM
>                └ TAKEN_TARGET computed in EX ──┘  detects a misprediction
> ```
> Predicted T but actually N → go back to the branch's NPC. Predicted N but actually T → go to the computed target. Either way: squash IF/ID/EX = **3 cycles**.

---

## Part 2 · Why direction is the hard part (S8–S10)

![](img/BP/s008.png)

> [!TIP]
> **❓ Why does the professor say target and type are "easy" but direction is "hard"?**
> S8: a branch's target and type never change, so a bigger BTB eventually remembers them all. It's a **capacity** problem. The direction changes **each time the branch runs**, and all you have is past history, which "is not a perfect indicator of the future". No amount of storage fixes that by itself.

![](img/BP/s009.png)
![](img/BP/s010.png)

📍 Move the direction bit **out of the BTB** into its own table (the **BHT**).

> [!TIP]
> **❓ Why separate the BHT from the BTB?**
> S9–S10: inside the BTB, the prediction can only be indexed by PC. As a separate table it can be indexed by **other context** too (global history, local history), which is where the accuracy gains come from (Part 4).

---

## Part 3 · Counters (S11–S18)

> [!NOTE]
> 🎯 **The loop branch used in S12 and S16**
> ```
> for (i=0; i<10; i++) {...}     →   bne r1, r2, LOOP
> called again and again by main()
> ```
> Outcome pattern: **T T T T T T T T T N** | T T T … (9 taken, 1 not-taken exit, repeat)

![](img/BP/s011.png)
![](img/BP/s012.png)

📍 Red columns = mispredictions. The 1-bit counter misses **twice per loop**:
- at the exit **N** (it predicted T)
- at the **first T of the next visit** (it just learned N)

→ **20 %**.

![](img/BP/s013.png)

> [!TIP]
> **❓ Why is the second miss "wasted"?** (S13)
> The exit is a one-time exception. A 1-bit counter "changes its mind too quickly": one odd outcome flips the prediction, so the normal case after it is also wrong.

![](img/BP/s014.png)

> [!IMPORTANT]
> 🛑 **STOP 2: The Smith 2-bit counter (S14)**
> ```
>  N ↺ 00 ⇄ 01 ⇄ 10 ⇄ 11 ↺ T        (T moves right, N moves left; saturates at the ends)
>     └ predict N ┘ └ predict T ┘
>  start = 01 (weakly not-taken)
> ```
> From a **strong** state, it takes **2 wrongs** to flip the prediction. One odd outcome only weakens it.

![](img/BP/s015.png)

> [!TIP]
> **❓ Why start in a *weak* state (01)?** (S15)
> There's no training yet, so we want it to learn fast. From a weak state, **one** outcome flips it.

![](img/BP/s016.png)

📍 The same loop. The exit N moves 11 → 10, which **still predicts T**, so re-entry is correct. Only **1 miss per loop → 10 %**. (The very first miss is from the initial state 01.)

![](img/BP/s017.png)

> [!TIP]
> **❓ If 2 bits beat 1 bit, why not 3 or 4 bits?** (S17, "inertia")
> More bits = more wrong guesses needed to change its mind. When a branch's behaviour genuinely changes (a new program phase), a big counter keeps predicting the old way for longer. 2 bits is the sweet spot.

![](img/BP/s018.png)

> [!NOTE]
> 🎯 **Toggle branch:** T N T N T N…

| Start | What happens | Miss rate |
|---|---|---|
| **10** (weak T) | T ✓ → 11, N ✗ → 10, T ✓ → 11, N ✗ … | **50 %** |
| **01** (weak N) | T ✗ → 10 (predicts T), N ✗ → 01 (predicts N), T ✗ … | **100 %** |

> [!TIP]
> **❓ What's the lesson of the toggle example?**
> A counter only learns **bias** ("usually T"). T N T N has no bias but a perfect **pattern**, and counters can't see patterns. Seeing a pattern needs **history**, which is the next wave.

---

## Part 4 · Global history: gselect (S19–S32)

![](img/BP/s019.png)
![](img/BP/s020.png)

📍 **BHR** (branch history register) = a shift register of the last *n* outcomes of **all** branches. The table is a **matrix**: row = PC bits, column = BHR.

> [!NOTE]
> 🎯 **Dual toggle example (S21)**
> ```
> r1=0, r2=0
> A: beq r1,r2,D      ← taken when r1 == r2
> B: ...
> C: ...
> D: beq r1,r2,F      ← same condition as A!
> E: ...
> F: xori r1,r1,#1    ← flips r1 every iteration
> G: jump A
> ```
> Outcome sequence: **A T, D T, A N, D N, A T, D T, A N, D N …**
> - Each branch alone toggles (counters fail: Part 3).
> - But **D always does what A just did**, and A always does the opposite of what it did 2 branches ago. History captures both.

![](img/BP/s021.png)
![](img/BP/s022.png)

📍 Only rows A and D are shown. BHR = 2 bits → 4 columns. All counters start at **01**.

![](img/BP/s023.png)

📍 This is the summary of all 8 steps on one slide. The next 8 slides zoom in on each step (the red box at the top right marks the current branch).

| Step | Branch | BHR (column) | Counter → prediction | Actual | Result | Counter after | New BHR |
|---|---|---|---|---|---|---|---|
| S24 | A₁ | 00 | 01 → N | T | ❌ | 10 | 01 |
| S25 | D₁ | 01 | 01 → N | T | ❌ | 10 | 11 |
| S26 | A₂ | 11 | 01 → N | N | ✅ | 00 | 10 |
| S27 | D₂ | 10 | 01 → N | N | ✅ | 00 | 00 |
| S28 | A₃ | 00 | **10 → T** | T | ✅ | 11 | 01 |
| S29 | D₃ | 01 | **10 → T** | T | ✅ | 11 | 11 |
| S30 | A₄ | 11 | **00 → N** | N | ✅ | 00 | 10 |
| S31 | D₄ | 10 | **00 → N** | N | ✅ | 00 | 00 |

![](img/BP/s024.png)
![](img/BP/s025.png)
![](img/BP/s026.png)
![](img/BP/s027.png)
![](img/BP/s028.png)

📍 A₃ uses **the same cell** A₁ trained (row A, column 00), so it predicts T correctly.

![](img/BP/s029.png)
![](img/BP/s030.png)
![](img/BP/s031.png)

> [!IMPORTANT]
> 🛑 **STOP 3: Why gselect wins (S24–S31)**
>
> After 2 warm-up misses, **every** prediction is correct. A bimodal counter would miss 50–100 % here.
> The trick: the same branch with **different history** uses a **different counter**.
> ```
> row A:  col 00 → always T     col 11 → always N
> row D:  col 01 → always T     col 10 → always N
> ```
> Each (branch, history) cell sees one consistent outcome, so each counter just learns that one fixed answer.

![](img/BP/s032.png)

📍 Implementation: index = **{BHR, PC bits}** concatenated.

---

## Part 5 · gshare (S33–S34)

![](img/BP/s033.png)
![](img/BP/s034.png)

> [!TIP]
> **❓ Why XOR instead of concatenating?** (S34)
> With *k* index bits, gselect must **split** them: more PC bits means fewer history bits, and vice versa. XOR lets **all k bits** come from the PC *and* all k from the BHR. The risk is that two different (PC, history) pairs XOR to the same index (aliasing), but in practice it works well.
> Example (4 bits): PC = 1010, BHR = 0110 → index = **1100**.

---

## Part 6 · Local history: Yeh/Patt (S35–S36)

![](img/BP/s035.png)

📍 Two levels:
1. The PC selects the branch's **own** history (a shift register in the history table).
2. That pattern indexes a **pattern table** of 2-bit counters.

> [!NOTE]
> 🎯 **S36:** A = T N T N … (toggle), B = T T T … (always taken)

![](img/BP/s036.png)

📍 After training, A's history **01** → predicts T and **10** → predicts N. B's history **11** → predicts T. "PT entries 01, 10 trained for A, and 11 for B." Accuracy in general: **96–98 %** on integer code.

> [!TIP]
> **❓ Global vs local: when does each win?** *(explained here)*
> - **Global** (gselect/gshare): when a branch depends on **other** branches (like D depending on A).
> - **Local** (Yeh/Patt): when a branch has its **own** repeating pattern (a toggle, a loop with a fixed trip count), whatever other branches do.
> Real programs have both kinds, hence…

---

## Part 7 · Hybrid (S37)

![](img/BP/s037.png)

📍 Both predictors predict; a **chooser** (2-bit counters indexed by PC) picks one.
Update: +1 if #1 (gshare) was right, −1 if #2 (bimodal) was right. *(When both are right or both wrong, there's nothing to learn.)*

---

## 30-second recap

| Predictor | Index | Captures | Fails on |
|---|---|---|---|
| 1-bit | PC | last outcome | loop exits (2 misses) |
| 2-bit Smith | PC | bias, with hysteresis | patterns (toggle) |
| gselect | PC ‖ BHR | correlation with other branches | needs index bits for both |
| gshare | PC ⊕ BHR | same, more bits each | aliasing |
| Yeh/Patt | PC → local history → PT | per-branch patterns | cross-branch correlation |
| Hybrid | chooser by PC | best of both | cost |

**Quick check** (answers hidden):

<details><summary>1. Loop of 4 (T T T N) repeated. Steady-state miss rate for 1-bit and for 2-bit?</summary>

1-bit: 2/4 = 50 %. 2-bit: 1/4 = 25 %.
</details>

<details><summary>2. In the gselect example, why does A₂ predict N correctly although A₁ was taken?</summary>

A₂ sees BHR = 11, a different column from A₁'s 00, so it uses an untrained counter (01 → N). It happens to be correct, and that cell then learns N for this history.
</details>
