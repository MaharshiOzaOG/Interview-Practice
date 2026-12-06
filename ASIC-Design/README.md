# 🧠 ASIC Design — CPU Low-Power, UPF & Timing Interview Prep

> Study notes and interview questions built on Dr. Paul Franzon's *Digital ASIC Design* lectures (NCSU),
> pushed one or two steps further toward a **CPU low-power design engineer** interview (Qualcomm-style).

| 📘 Module | What's inside | Start here |
|---|---|---|
| ⚡ **[Low-Power Design](low-power.md)** | αCV²f + leakage, power vs energy, 4 scenarios, **DVFS**, the full picture of **clock gating & power gating**, idle states, ⭐ **slides 22–26** (power estimation Method 1/2, smart design 1–4, useless toggling, toggling reduction, other alternatives), **13 visual RTL coding questions on clock and power gating** (glitch-free ICG, clock mux, auto clock gating, isolation, retention, power-controller FSM…) plus **5 toggle-reduction coding questions inside §10**, **5 SystemVerilog checker/calculator questions** | [The one equation](low-power.md#1--the-one-equation-you-must-own) · [⭐ Slides 22–26](low-power.md#10--slides-2226-every-topic-and-every-question) · [RTL questions](low-power.md#12--rtl-coding-questions) |
| 🔌 **[UPF (power intent)](upf.md)** | From basics to advanced: power domains, supplies & supply sets, power switches, **isolation**, **retention**, **level shifters**, **power states (PST)**, a complete UPF file, power-aware simulation, static checks (CLP), implementation. Each section has an *optional* advanced coding question | [What UPF is](upf.md#1--what-upf-is-and-why-it-exists) |
| 🧩 **[Power Gating, Block by Block](power-gating-example.md)** | One complete power-gated block, explained piece by piece in plain words first: the **power sequence** (5 steps down, 5 up, and why), the **PMU sequencer FSM** in the house RTL style, **power switches** with an ack, **isolation**, **retention**, the clock gate and the switchable domain. A big-picture diagram of every block and wire, **real simulation waveforms**, **6 SVA assertions**, **4 bugs to break it on purpose**, the matching UPF, and **14 interview questions** | [The story in one minute](power-gating-example.md#1--the-story-in-one-minute) · [The power sequence](power-gating-example.md#4--the-power-sequence-memorise-the-order-and-the-reasons) · [The PMU FSM](power-gating-example.md#10--block-6-pmu_fsm-the-manager) |
| ⚡ **[Low-Power IEEE 1801: Two-Day Revision](low-power-1801-revision/)** | The Cadence IEEE 1801 lab decoded (3 domains, power switch, isolation, 0.9 → 1.08 V level shifter, Conformal Low Power), each low-power cell broken down with **tested Verilog**, "if we want X, this is how" UPF scripts, the CLP flow and messages, **40 interview Q&A** and a memory sheet. Open `index.html` | [Open the page](low-power-1801-revision/index.html) · [Verilog models](low-power-1801-revision/verilog/) |
| ⏱️ **[Timing Design](timing.md)** | Course mantras, **clock tree**, skew vs jitter, **one signed-skew equation for setup & hold**, latch **cycle stealing** (numericals), worked examples, pipelining/parallelism/**retiming**, synchronizers & **async FIFO** | [Misconceptions to fix first](timing.md#0-️-two-misconceptions-to-fix-first) |
| 🔋 **[Power Management Verification](power-management-verification/)** | Word guide + runnable code: clock gating, power gating, UPF, DVFS/DCVS, throttling, reliability, power-aware UVM, ~100 questions | [Guide](power-management-verification/Power_Management_Verification_Guide.docx) |
| 🔀 Clock Domain Crossing | *Coming next* | — |
| 💾 Memories | *Coming later* | — |

## ⭐ Slides 22–26: direct links

All of slides 22–26 live in **one section: [low-power §10](low-power.md#10--slides-2226-every-topic-and-every-question)**. Every bullet of every slide has its own heading, and every question about a slide sits right under it ([map of the whole section](low-power.md#-map-of-this-section-every-slide-every-topic-every-question)).

| Slide | Topics (each one has its own heading) | Questions |
|:--:|---|---|
| **[22 · Estimating Power Through CAD](low-power.md#101-slide-22--estimating-power-through-cad)** | [What the tool needs](low-power.md#1011-what-the-cad-tool-needs-c_node-v_dd-f-and-n_switch) · [**Method 1**](low-power.md#1012-method-1--assume-a-fixed-n_switch-for-each-node) · [**Method 2**](low-power.md#1013-method-2--use-logic-simulation-to-calculate-n_switch) · [Method 1 vs 2](low-power.md#1014-method-1-vs-method-2-side-by-side) · [Tool flow](low-power.md#1015-method-2-in-practice--the-tool-flow-to-find-wasted-power) | [Q22.1](low-power.md#-q221--method-1-vs-method-2-in-numbers) · [Q22.2](low-power.md#-q222-optional--how-are-nodes-not-in-rtl-interpolated) · [S1](low-power.md#-s1--wasted-toggle-monitor) |
| **[23 · Reducing Power through Smart Design](low-power.md#102-slide-23--reducing-power-through-smart-design)** | [**Point 1**](low-power.md#1021-point-1--use-algorithms-that-require-fewer-high-energy-micro-operations) · [**Point 2**](low-power.md#1022-point-2--avoid-high-energy-micro-operations-in-detailed-design) · [**Point 3**](low-power.md#1023-point-3--avoid-wasted-toggling) · [**Point 4**](low-power.md#1024-point-4--use-synthesis-tools-that-focus-on-minimizing-power-not-area) | [Q23.1](low-power.md#-q231--a-mac-and-a-dram-read-per-loop-where-does-the-energy-go) · [Q23.2](low-power.md#-q232-optional-coding--symmetric-fir-filter-with-half-the-multipliers) · [Q23.3](low-power.md#-q233--multiply-by-1-2-4-or-8-without-a-multiplier) · [Q23.4](low-power.md#-q234--does-an-extra-pipeline-stage-raise-energy-per-operation) · [T4](low-power.md#-t4--register-file-read-port-gating) · [Q23.5](low-power.md#-q235-optional-coding--reuse-the-last-register-file-read) · [Q23.6](low-power.md#-q236--the-units-flops-are-all-clock-gated-can-it-still-waste-power) · [Q23.7](low-power.md#-q237--what-do-you-give-synthesis-so-it-minimizes-power) · [Q23.8](low-power.md#-q238--which-point-is-it) |
| **[24 · Reducing "Useless" toggling at logic level](low-power.md#103-slide-24--reducing-useless-toggling-at-logic-level)** | [The example](low-power.md#1031-the-example-an-adder-whose-result-is-used-only-when-c--1) · [Wasted power when C low](low-power.md#1032-wasted-power-when-c-low) · [Possible ways to reduce power](low-power.md#1033-possible-ways-to-reduce-power) | [Q24.1](low-power.md#-q241--what-toggles-when-c--0-and-which-of-it-is-wasted) · [Q24.2](low-power.md#-q242-optional--spot-the-useless-toggling) · [T2](low-power.md#-t2--the-flush-that-burns-power) |
| **[25 · Toggling Reduction](low-power.md#104-slide-25--toggling-reduction)** | [If C is low a lot](low-power.md#1041-if-c-is-low-a-lot--force-the-adder-inputs-to-0) · [Only useful if C low > 50 %](low-power.md#1042-only-useful-if-c-is-low-more-than-50--of-the-time) | [Q25.1](low-power.md#-q251--why-only-useful-if-c-is-low-more-than-50--of-the-time) · [Q25.2](low-power.md#-q252-optional--when-isolation-makes-it-worse) |
| **[26 · Other Alternatives](low-power.md#105-slide-26--other-alternatives)** | [Store previous value](low-power.md#1051-store-previous-value-of-a-and-b-in-a-register-used-instead-of-0-input-to-mux) · [Register overhead](low-power.md#1052-must-consider-power-overhead-of-register-including-extra-c_load-on-clock) · [Adder vs multiplier](low-power.md#1053-not-likely-to-be-beneficial-here-might-be-beneficial-for-a-larger-design-eg-multiplier) · [The two pictures](low-power.md#1054-the-two-pictures--energy-wasted-in-mult-and-ffs-that-freeze-its-inputs) | [Q26.1](low-power.md#-q261--why-not-for-the-adder-but-yes-for-the-multiplier) · [Q26.2](low-power.md#-q262--build-slide-26-on-the-slide-25-adder-and-measure-it) · [T1](low-power.md#-t1--a-multiplier-that-works-for-nothing-) · [Q26.3](low-power.md#-q263-optional-coding--same-freeze-with-one-latch-per-bit) |

## 📊 Lecture slides

The original decks are in [`slides/`](slides/): [LowPower.pdf](slides/LowPower.pdf) and [timing.pdf](slides/timing.pdf).
Inside the guides, each section starts with the matching **📊 lecture slides**, shown right next to the explanation.

**PDF versions:** [low-power.pdf](low-power.pdf) · [upf.pdf](upf.pdf) · [power-gating-example.pdf](power-gating-example.pdf) · [timing.pdf](timing.pdf). All answers are printed open, with the slides included. To rebuild them after editing a guide, run `node make_pdfs.js` in this folder (needs pandoc and Playwright).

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
