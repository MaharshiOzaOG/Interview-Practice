# Low-Power RTL Design: revision notes + RTL practice

Revision notes for a **CPU low-power RTL design** role (power architecture, UPF power intent, power-aware RTL).
They start from the basics and go only as deep as the role needs.

**How each note works:** short sections with diagrams → ❓ *Why?* questions → 🛑 *STOP* key points → 🔋 *Power link* → 🧪 *Practice* file → ✅ self-test (click to reveal answers).

**How each practice file works:** the question and variations are at the top, then the `SOLUTION`, then a testbench.
Read only the question, write your own RTL, then compare and run. Every file prints `All tests passed`.

```bash
cd practice
iverilog -g2012 -o sim A01_flop_variants.sv && vvp sim
```
No local simulator? Paste the file into [EDA Playground](https://www.edaplayground.com) and choose *Icarus Verilog*.

---

## Roadmap

| Part | Topic | Status |
|---|---|---|
| **A** | Logic design basics (needed before power makes sense) | ✅ done |
| **B** | Where power comes from: dynamic vs leakage, RTL choices | ✅ done |
| C | Low-power techniques: clock gating, power gating, isolation, retention, multi-voltage/DVFS, power sequencing | planned |
| D | UPF power intent + power-aware simulation + static low-power checks | planned |
| E | CPU context: low power in a CPU, RTL → physical with power intent | planned |

---

## Part A · Logic design basics

| # | Note | What's inside |
|---|---|---|
| 01 | [Logic basics: comb vs seq, flop vs latch, reset](01_Logic_Basics_FF_Latch_Reset.md) | latch vs flop waveforms, accidental latch + 3 fixes, enable flop (→ clock gating), sync vs async reset, reset synchronizer, which flops need reset |
| 02 | [Timing: setup, hold, pipelining](02_Timing_Setup_Hold_Pipelining.md) | setup/hold equations with numbers, slack, skew, pipelining trade-offs, timing ↔ power (V, f, Vt), metastability |
| 03 | [Clock domain crossing basics](03_CDC_Basics.md) | 2-FF sync rules, missed-pulse problem, toggle sync, multi-bit problem, req/ack handshake, async FIFO, summary table |

### Practice (Part A)

| File | Build | Variations inside |
|---|---|---|
| [A01_flop_variants.sv](practice/A01_flop_variants.sv) | no-reset / sync / async / enable flops | set-flop, N-bit, reset vs enable priority |
| [A02_latch_vs_flop.sv](practice/A02_latch_vs_flop.sv) | latch vs flop; fix an accidental latch | 3 fix styles, 2-output latch trap |
| [A03_reset_synchronizer.sv](practice/A03_reset_synchronizer.sv) | async-assert / sync-deassert | N stages, active-high |
| [A04_pipeline_adder.sv](practice/A04_pipeline_adder.sv) | 1-stage vs 2-stage adder with valid | 3 stages, data gating, stall |
| [A05_sync_2ff_edge_detect.sv](practice/A05_sync_2ff_edge_detect.sv) | 2-FF sync + edge detector | fall/any edge, 3 stages |
| [A06_toggle_pulse_sync.sv](practice/A06_toggle_pulse_sync.sv) | pulse crossing fast → slow (TB shows naive version missing pulses) | busy feedback, slow → fast |
| [A07_req_ack_handshake.sv](practice/A07_req_ack_handshake.sv) | 8-bit 4-phase handshake | 2-phase version |
| [A08_async_fifo.sv](practice/A08_async_fifo.sv) | 8-deep async FIFO, Gray pointers | almost-full, parameter depth, binary-pointer bug |

**Suggested order:** 01 → A01, A02, A03 → 02 → A04 → 03 → A05 … A08.

---

## Part B · Where power comes from

| # | Note | What's inside |
|---|---|---|
| 04 | [Power basics: dynamic, short-circuit, leakage](04_Power_Basics_Dynamic_Leakage.md) | CMOS inverter energy, **P = αCV²f** with worked numbers, why the clock is the biggest consumer, glitches, leakage vs V<sub>t</sub>/temperature, energy vs power, race-to-idle vs DVFS, technique ↔ term map |
| 05 | [Power-aware RTL coding](05_Power_Aware_RTL_Coding.md) | gateable enables, data gating, hold-vs-zero, operand isolation (3 styles), memory access, encoding, glitch reduction, cost of each trick, **power review checklist** |

### Practice (Part B): each testbench *measures* toggles so you can see the saving

| File | Build | Measured result |
|---|---|---|
| [B01_counter_encoding_toggles.sv](practice/B01_counter_encoding_toggles.sv) | binary vs Gray vs one-hot counters | 1.75 / 1.00 / 2.00 toggles per step |
| [B02_operand_isolation.sv](practice/B02_operand_isolation.sv) | multiplier with and without isolation | isolated = 8% of plain toggles |
| [B03_data_gating_pipeline.sv](practice/B03_data_gating_pipeline.sv) | 3-stage pipe, load only when valid | toggles 24%, clocked flop-edges 25% |
| [B04_glitch_chain_vs_tree.sv](practice/B04_glitch_chain_vs_tree.sv) | XOR chain vs tree with real gate delays | chain 1500 glitches, tree 0 |
| [B05_power_review_accumulator.sv](practice/B05_power_review_accumulator.sv) | **code review:** find & fix 5 power bugs | fixed version = 33% of toggles |

**Suggested order:** 04 → B04 → 05 → B01, B03, B02 → B05 (do this one last, as an interview-style review).
