# 🧠 ASIC Design — CPU Low-Power & Timing Interview Prep

> Study notes and interview questions built on Dr. Paul Franzon's *Digital ASIC Design* lectures (NCSU),
> pushed one or two steps further toward a **CPU low-power design engineer** interview (Qualcomm-style).

| 📘 Module | What's inside | Start here |
|---|---|---|
| ⚡ **[Low-Power Design](low-power.md)** | αCV²f + leakage, power vs energy, 4 scenarios, **DVFS**, clock/power gating, **sleep transistors & idle states**, useless-toggle reduction, **6 tiny RTL questions**, **4 scripting questions** | [The one equation](low-power.md#1--the-one-equation-you-must-own) |
| ⏱️ **[Timing Design](timing.md)** | Course mantras, **clock tree**, skew vs jitter, **one signed-skew equation for setup & hold**, latch **cycle stealing** (numericals), worked examples, pipelining/parallelism/**retiming**, synchronizers & **async FIFO** | [Misconceptions to fix first](timing.md#0-️-two-misconceptions-to-fix-first) |
| 🔀 Clock Domain Crossing | *Coming next* | — |
| 💾 Memories | *Coming later* | — |

## 🗺️ How to study

1. **Read** the concept table for a slide group.
2. **Cover the solution** and answer each ❓ question aloud, as you would at a whiteboard.
3. **Open** the ✅ fold and compare your *reasoning*, not just the number.
4. Finish each module with the ⚡ **rapid-fire** table.

## 🔗 Where the two modules connect (interviewers love these)

| Low-power decision | Timing consequence |
|---|---|
| Lower V<sub>DD</sub> (DVFS) | Gates slow down → setup gets harder; skew changes → **re-sign-off hold at every OPP** |
| Clock gating (ICG) | Enable has a **clock-gating setup check**, often critical |
| HVT cells for leakage | Slower → only on paths with slack |
| Operand isolation | Extra AND/mux on the datapath → may lengthen the critical path |
| Pipelining for low V | Shorter stages allow lower V, but flops add energy/op |
| Low-V synchronizers | τ grows → **MTBF collapses** at the lowest OPP |
