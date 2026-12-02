# Computer Architecture: Conceptual Revision Notes

Conceptual notes reconstructed from the **ECE 463/563 lectures (Prof. Eric Rotenberg)**, following Hennessy & Patterson Ch. 3 and App. B.
Each note is a **slide-by-slide flipbook** of the professor's slides (`img/`), with:
- 🎯 **hazard cards** that restate the program and its dependences
- 📍 **pointers** to what changed (★)
- ❓ **"why?" boxes** that question the professor's points
- 🛑 **STOP boxes** at critical points

Quick-check answers are hidden; click to reveal them.

| # | Topic | Lecture deck |
|---|---|---|
| [01](01_InOrder_to_OoO_IssueQueue.md) | Hazards, scoreboard, in-order bottleneck, Issue Queue, problems of OOO v1 | ILP1 S1–66 |
| [02](02_ROB_Renaming_Walkthrough.md) | ⭐ ROB / RMT / ARF: full cycle-by-cycle walkthrough + mispredict recovery | ILP1 S67–94 |
| [03](03_Recovery_Exceptions_Checkpoints.md) | Precise interrupts, exception handling, RMT checkpoints, serial repair | ILP2 S2–23 |
| [04](04_LSQ_Memory_Disambiguation_Superscalar.md) | LSQ, forwarding, disambiguation, superscalar complexity | ILP2 S24–55 |
| [05](05_Branch_Prediction.md) | BTB, 1/2-bit counters, gselect/gshare, local, hybrid | dynamic-branch-prediction |
| [06](06_Cache_Basics_Address_Decode.md) | Address decode, DM and 2-way trace walkthroughs, parameter effects | cache2a, cache2b |
| [07](07_Cache_Replacement_Write_Policies.md) | LRU counters, WB/WT, WA/NA, 3-level write example | cache3 |
| [08](08_Cache_Performance_AAT.md) | Average access time, L2 motivation | AAT |

### Power-performance (from my own projects)

| # | Topic | Source |
|---|---|---|
| [09](09_PPA_OOO_Width_IQ_ROB.md) | OOO core: WIDTH / IQ / ROB sweep (1,448 sims), dispatch cliff, Little's law, modeled power, Pareto, EDP | Project 3 simulator |

More decks (3Cs, victim caches, prefetching, VM/TLB, write buffers, static prediction) will be added as they're provided.
