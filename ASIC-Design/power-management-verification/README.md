# Power Management Verification Guide

Word guide: [Power_Management_Verification_Guide.docx](Power_Management_Verification_Guide.docx). It covers clock gating, power gating, UPF, DVFS/DCVS, throttling and reliability, and power-aware UVM, with about 100 practice questions.

All code runs on EDA Playground (use Aldec Riviera-PRO or Synopsys VCS). Paste `design.sv` and `testbench.sv` into the two panes.

| Folder | What it shows |
|---|---|
| [code/ex1_icg](code/ex1_icg) | AND-gate glitch vs latch-based ICG |
| [code/ex2_power_gating](code/ex2_power_gating) | PMU sequencer, isolation, retention, X-corruption, SVAs |
| [code/ex3_dvfs](code/ex3_dvfs) | DVFS sequencing, PLL/PMIC models, glitch-free clock mux |
| [code/ex4_throttle](code/ex4_throttle) | Power meter, thermal/droop throttling, clock skipper |
| [code/ex5_uvm](code/ex5_uvm) | Power-aware UVM env (UVM 1.2, `+UVM_TESTNAME=pg_random_test`) |
| [code/ex6_solutions](code/ex6_solutions) | Interview coding solutions |
| [code/ex7_snippets](code/ex7_snippets) | SVA, covergroup and constraint snippets |
| [code/upf](code/upf) | UPF 2.1 file for Example 2 |
