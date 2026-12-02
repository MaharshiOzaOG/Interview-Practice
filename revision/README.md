# SV / UVM Revision Topics

> **This branch (`revision-topics`) holds revision notes only.**
> They're transcribed from handwritten OneNote practice pages and cleaned into short, topic-wise documents.
> To add or update a topic, edit the file in this folder on this branch.

Every code block is tagged `systemverilog`, so GitHub highlights it by syntax.
Each document lists the OneNote pages it came from at the top.

| # | Document | What's inside |
|---|---|---|
| 01 | [OOP: Inheritance, Polymorphism, `$cast`](01_OOP_Inheritance_Polymorphism.md) | upcast/downcast rule, virtual methods, abstract class, `$cast` in UVM, Q1–Q8 |
| 01b | [Polymorphism & Inheritance: 30 Cases + memory diagrams](01b_Polymorphism_Inheritance_Cases.md) | 17 study cases + 13 new harder ones (virtual call from constructor, super chain, static, local/protected, shallow copy, siblings, template method) |
| 02 | [TLM FIFO: put / get / peek](02_TLM_FIFO_Put_Get_Peek.md) | blocking vs `try_*` vs `can_*`, 15 hard questions, analysis FIFO, scoreboard drain, subscribers |
| 03 | [Constraint Randomization](03_Constraint_Randomization.md) | sums, sorting, neighbour rules, index arrays, bit patterns, `dist`, matrices, magic square |
| 04 | [SVA Assertions](04_SVA_Assertions.md) | cheat sheet, Q38–Q49, vending-machine properties |
| 05 | [UVM TB: Driver, Monitor, Scoreboard](05_UVM_TB_Driver_Monitor_Scoreboard.md) | AXI pipelined driver, per-channel monitor, AXI scoreboard + reference memory, OOO SB, packet/64-bit problems |
| 05b | [UVM TB practice Q067–Q076](05b_UVM_TB_Practice_067_076.md) | OOO / router scoreboards, framing + split-beat monitor, coverage subscriber, analysis FIFO vs `write()`, response path, pipelined OOO driver, AXI OOO bursts with fork/join |
| 06 | [Sequences, Virtual Sequencer, `p_sequencer`, Factory](06_Sequences_VirtualSeq_pSequencer.md) | your diagram explained, minimal setup, link to the cache-controller TB, `create` vs `new`, overrides |
| 07 | [SV Scheduling, Races, fork/join](07_SV_Scheduling_ForkJoin.md) | regions table, races, `join_any` trap, fork-in-loop puzzles, vending-machine DV problem |
| 07b | [fork in a loop: 20 cases + box diagrams](07b_Fork_In_Loop_Cases.md) | delay before/after fork, static vs automatic copies, assign before/after/inside fork, static tasks, summary table |
| 08 | [Blocking vs Nonblocking & Event Regions](08_Blocking_NonBlocking_Event_Regions.md) | Active → Inactive → NBA loop, `$display` vs `$strobe`, `#0`, clocking blocks, **20 predict-the-output problems** |

**Planned (more OneNote exports coming):** CPU / cache coherence / ILP / out-of-order execution go in a separate `revision/cpu_arch/` section.

## Legend
- ⭐ = interview favourite
- **⚠ Fix** = the handwritten note had a bug; corrected here
