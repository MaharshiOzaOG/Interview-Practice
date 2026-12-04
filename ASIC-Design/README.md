# 🧠 ASIC Design — CPU Low-Power, UPF & Timing Interview Prep

> Study notes and interview questions built on Dr. Paul Franzon's *Digital ASIC Design* lectures (NCSU),
> pushed one or two steps further toward a **CPU low-power design engineer** interview (Qualcomm-style).

| 📘 Module | What's inside | Start here |
|---|---|---|
| ⚡ **[Low-Power Design](low-power.md)** | αCV²f + leakage, power vs energy, 4 scenarios, **DVFS**, the full picture of **clock gating & power gating**, idle states, ⭐ **slides 22–26** (power estimation Method 1/2, smart design 1–4, useless toggling, toggling reduction, other alternatives), **18 visual RTL coding questions** (glitch-free ICG, clock mux, auto clock gating, isolation, retention, power-controller FSM, Gray counter…), **5 SystemVerilog checker/calculator questions** | [The one equation](low-power.md#1--the-one-equation-you-must-own) · [⭐ Slides 22–26](low-power.md#10--slides-2226-estimating-power-and-reducing-it-by-design) · [RTL questions](low-power.md#13--rtl-coding-questions) |
| 🔌 **[UPF (power intent)](upf.md)** | From basics to advanced: power domains, supplies & supply sets, power switches, **isolation**, **retention**, **level shifters**, **power states (PST)**, a complete UPF file, power-aware simulation, static checks (CLP), implementation. Each section has an *optional* advanced coding question | [What UPF is](upf.md#1--what-upf-is-and-why-it-exists) |
| ⏱️ **[Timing Design](timing.md)** | Course mantras, **clock tree**, skew vs jitter, **one signed-skew equation for setup & hold**, latch **cycle stealing** (numericals), worked examples, pipelining/parallelism/**retiming**, synchronizers & **async FIFO** | [Misconceptions to fix first](timing.md#0-️-two-misconceptions-to-fix-first) |
| 🔀 Clock Domain Crossing | *Coming next* | — |
| 💾 Memories | *Coming later* | — |

## ⭐ Slides 22–26: direct links

| Slide | Topic | Go to |
|:--:|---|---|
| 22 | Estimating power through CAD: Method 1 and Method 2 | [low-power §10.1](low-power.md#101-slide-22-estimating-power-through-cad-method-1-and-method-2) |
| 23 | Reducing power through smart design: points 1, 2, 3, 4 | [low-power §10.2](low-power.md#102-slide-23-reducing-power-through-smart-design-points-14) |
| 24 | Reducing "useless" toggling at logic level | [low-power §10.3](low-power.md#103-slide-24-reducing-useless-toggling-at-logic-level) |
| 25 | Toggling reduction (operand isolation) | [low-power §10.4](low-power.md#104-slide-25-toggling-reduction-operand-isolation) |
| 26 | Other alternatives (freeze the inputs) | [low-power §10.5](low-power.md#105-slide-26-other-alternatives-freeze-the-inputs) |

Each one has the slide, what every point means, an interview question and an optional extra question.

## 📊 Lecture slides

The original decks are in [`slides/`](slides/): [LowPower.pdf](slides/LowPower.pdf) and [timing.pdf](slides/timing.pdf).
Inside the guides, each section starts with the matching **📊 lecture slides**, shown right next to the explanation.

**PDF versions:** [low-power.pdf](low-power.pdf) · [upf.pdf](upf.pdf) · [timing.pdf](timing.pdf). All answers are printed open, with the slides included. To rebuild them after editing a guide, run `node make_pdfs.js` in this folder (needs pandoc and Playwright).

## 🗺️ How to study

1. **Read** the concept table for a slide group.
2. **Cover the solution** and answer each ❓ question aloud, as you would at a whiteboard.
3. **Open** the ✅ fold and compare your *reasoning*, not just the number.
4. Finish each module with the ⚡ **rapid-fire** table.

## 🔗 Where the two modules connect (interviewers love these)

| Low-power decision | Timing consequence |
|---|---|
| Lower V<sub>DD</sub> (DVFS) | Gates slow down → setup gets harder; skew changes → **re-sign-off hold at every OPP** |
| Clock gating (ICG) | Enable has a **clock-gating setup check**, often critical ([CG2](low-power.md#-cg2--write-a-glitch-free-clock-gate-icg-), [CG3](low-power.md#-cg3--latch-based-vs-negedge-flop-based-gating)) |
| HVT cells for leakage | Slower → only on paths with slack |
| Operand isolation | Extra AND/mux on the datapath → may lengthen the critical path |
| Pipelining for low V | Shorter stages allow lower V, but flops add energy/op |
| Low-V synchronizers | τ grows → **MTBF collapses** at the lowest OPP |
