# 🧠 ASIC Design — CPU Low-Power, UPF & Timing Interview Prep

> Study notes and interview questions built on Dr. Paul Franzon's *Digital ASIC Design* lectures (NCSU),
> pushed one or two steps further toward a **CPU low-power design engineer** interview (Qualcomm-style).

| 📘 Module | What's inside | Start here |
|---|---|---|
| ⚡ **[Low-Power Design](low-power.md)** | αCV²f + leakage, power vs energy, 4 scenarios, **DVFS**, the full picture of **clock gating & power gating**, idle states, useless-toggle reduction, **18 visual RTL coding questions** (glitch-free ICG, clock mux, auto clock gating, isolation, retention, power-controller FSM, Gray counter…), **5 SystemVerilog checker/calculator questions** | [The one equation](low-power.md#1--the-one-equation-you-must-own) · [RTL questions](low-power.md#13--rtl-coding-questions) |
| 🔌 **[UPF (power intent)](upf.md)** | From basics to advanced: power domains, supplies & supply sets, power switches, **isolation**, **retention**, **level shifters**, **power states (PST)**, a complete UPF file, power-aware simulation, static checks (CLP), implementation. Each section has an *optional* advanced coding question | [What UPF is](upf.md#1--what-upf-is-and-why-it-exists) |
| ⏱️ **[Timing Design](timing.md)** | Course mantras, **clock tree**, skew vs jitter, **one signed-skew equation for setup & hold**, latch **cycle stealing** (numericals), worked examples, pipelining/parallelism/**retiming**, synchronizers & **async FIFO** | [Misconceptions to fix first](timing.md#0-️-two-misconceptions-to-fix-first) |
| 🔀 Clock Domain Crossing | *Coming next* | — |
| 💾 Memories | *Coming later* | — |

## 📊 Lecture slides

The original decks are in [`slides/`](slides/): [LowPower.pdf](slides/LowPower.pdf) and [timing.pdf](slides/timing.pdf).
Inside the guides, each section has a collapsible **📊 Lecture slides** block showing the matching slides right next to the explanation.

**PDF versions:** [low-power.pdf](low-power.pdf) · [upf.pdf](upf.pdf) · [timing.pdf](timing.pdf). All answers and slides are printed open. To rebuild them after editing a guide, run `node make_pdfs.js` in this folder (needs pandoc and Playwright).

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
