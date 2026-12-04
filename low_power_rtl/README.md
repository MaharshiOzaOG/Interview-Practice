# Low-Power RTL Design: revision notes + hands-on labs

Revision notes for a **CPU low-power RTL design** role (power architecture, UPF power intent, power-aware RTL).
They start from the basics and go only as deep as the role needs.

**Two kinds of material:**
- **Notes** (`01_…md`, `02_…md`, …): concepts with diagrams, ❓ *Why?* questions, 🛑 *STOP* key points and a ✅ self-test.
- **Labs** (`labs/`): you **build** each concept yourself, in small steps.

📄 **Every `.md` has a `.pdf` next to it** (same name) for offline reading or printing. In the PDFs, the self-test answers are printed open and links jump to the other PDFs.
After editing a note, rebuild them with `node make_pdfs.js` (needs `pandoc` and Node `playwright`).

## How a lab works

Every lab is a folder with the same 4 files:

| File | What it is | Do you edit it? |
|---|---|---|
| `README.md` | what to build, a picture, **step-by-step guide** with code hints, expected output | read it |
| `starter.sv` | ports already written, `// TODO` where your code goes | ✏️ **yes** |
| `solution.sv` | the reference answer (short, commented) | peek only when stuck |
| `tb.sv` | the test: prints `ok` / `FAIL` lines you can read | no |

```bash
cd low_power_rtl/labs
./run.sh A01              # test YOUR starter.sv
./run.sh A01 solution     # run the reference answer
./run.sh all              # run every solution
```
Needs [Icarus Verilog](https://steveicarus.github.io/iverilog/) (`sudo apt install iverilog` / `brew install icarus-verilog`).
Each run also saves `wave.vcd`, which you can open in GTKWave to see the waveforms.
No local install? Paste `tb.sv` + your `starter.sv` into [EDA Playground](https://www.edaplayground.com) and choose *Icarus Verilog*.

**Tip:** do one step, run, see more `ok` lines, then do the next step. Small wins keep it fun.

---

## Roadmap

| Part | Topic | Status |
|---|---|---|
| **A** | Logic design basics (needed before power makes sense) | ✅ done |
| **B** | Where power comes from: dynamic vs leakage, RTL choices | ✅ done |
| C | Low-power techniques: clock gating, power gating, isolation, retention, multi-voltage/DVFS, power sequencing | next |
| D | UPF power intent + power-aware simulation + static low-power checks | planned |
| E | CPU context: low power in a CPU, RTL → physical with power intent | planned |

---

## Part A · Logic design basics

| # | Note | What's inside |
|---|---|---|
| 01 | [Logic basics: comb vs seq, flop vs latch, reset](01_Logic_Basics_FF_Latch_Reset.md) | latch vs flop waveforms, accidental latch + fixes, enable flop (→ clock gating), sync vs async reset, reset synchronizer |
| 02 | [Timing: setup, hold, pipelining](02_Timing_Setup_Hold_Pipelining.md) | setup/hold with numbers, slack, skew, pipelining trade-offs, timing ↔ power, metastability |
| 03 | [Clock domain crossing basics](03_CDC_Basics.md) | 2-FF sync rules, missed pulses, toggle sync, multi-bit problem, req/ack, async FIFO |

| Lab | You build | Steps |
|---|---|---|
| [A01](labs/A01_flops/) | 4 flops: plain, sync reset, async reset, enable | 4 |
| [A02](labs/A02_latch_vs_flop/) | latch vs flop + fix an accidental latch | 3 |
| [A03](labs/A03_reset_sync/) | reset synchronizer | 3 |
| [A04](labs/A04_pipeline/) | 4-number adder, 1-stage vs 2-stage with valid | 4 |
| [A05](labs/A05_sync_2ff/) | 2-flop synchronizer + edge detector | 3 |
| [A06](labs/A06_pulse_sync/) | pulse synchronizer (test shows the naive one losing pulses) | 3 |
| [A07](labs/A07_handshake/) | send a byte across clocks with req/ack | 6 |
| [A08](labs/A08_async_fifo/) | async FIFO with Gray pointers | 5 |

**Order:** 01 → A01, A02, A03 → 02 → A04 → 03 → A05 … A08.

---

## Part B · Where power comes from

| # | Note | What's inside |
|---|---|---|
| 04 | [Power basics: dynamic, short-circuit, leakage](04_Power_Basics_Dynamic_Leakage.md) | **P = αCV²f** with numbers, why the clock is the biggest consumer, glitches, leakage, energy vs power, technique ↔ term map |
| 05 | [Power-aware RTL coding](05_Power_Aware_RTL_Coding.md) | gateable enables, data gating, hold-vs-zero, operand isolation, memories, encoding, glitches, **review checklist** |

Every Part B test **measures toggles**, so you see your power saving as a number.

| Lab | You build | Measured result |
|---|---|---|
| [B01](labs/B01_counters/) | binary vs Gray vs one-hot counters | 1.75 / 1.00 / 2.00 toggles per step |
| [B02](labs/B02_operand_isolation/) | isolate an idle multiplier | 8% of the toggles |
| [B03](labs/B03_data_gating/) | pipeline that loads only when valid | 25% of the toggles |
| [B04](labs/B04_glitches/) | XOR tree (vs given chain) with real gate delays | chain 1500 glitches, tree 0 |
| [B05](labs/B05_power_review/) | **code review:** find & fix 4 power problems | 33% of the toggles |

**Order:** 04 → B04 → 05 → B01, B03, B02 → B05 last (mock interview question).
