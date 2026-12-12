# ⚡ Low-Power RTL + UPF Concepts: the One-Day Guide

> **What this is:** every low-power topic a **Low Power RTL Design Engineer** interview asks about, on one page, built around **one small chip** and **one house**.
>
> **Each section has the same parts:**
> - 🏠 **House analogy**: the idea in everyday words
> - 📱 **Real chip**: where you meet it in a real SoC
> - 💡 **Concept in brief**: what you must be able to say in 30 seconds
> - 🔍 **In detail**: the rules, the reasons and the traps
> - 🧾 **RTL**: what you write in Verilog (or "RTL not required", and the one thing RTL still does)
> - 🔌 **UPF**: what you write in the power-intent file (or "no UPF")
> - ❓ **Interview questions**: basic → tricky, answer hidden under each question
>
> **Everything here was run:**
> - All RTL was simulated (Icarus Verilog; Verilator for the SVA checker) and linted with slang.
> - Every table of cycles, toggle counts and waveforms is real simulation output.
> - Every UPF option name was checked by a script.
>
> **The RTL style** follows `coding_style/02_Verilog_RTL.md`:
> - every FSM has a control path that picks a `_sel` code (`CLR / SET / HOLD`) for each output
> - a datapath has one register per output
> - signals are named `source__dest__name`

<br>

## 📑 Contents

| # | Section | In one line |
|:--:|---|---|
| 0 | [🗓️ The one-day plan](#s0) | What to read when, and what you can do after each block |
| 1 | [🔋 Power basics](#s1) | Where power goes, and which trick attacks which part |
| 2 | [🏠 The example chip and the RTL ↔ UPF link](#s2) | One chip used everywhere; who writes what; how UPF finds RTL nets |
| 3 | [🧱 UPF basics: domains and supplies](#s3) | Power domains, supply ports, nets and supply sets |
| 4 | [🔌 Power gating and the power switch](#s4) | Header/footer, rush current, ack, break-even time |
| 5 | [🔁 The power sequence and the PMU FSM ⭐](#s5) | The 4 + 4 steps, why that order, the full FSM, a real trace |
| 6 | [🚧 Isolation](#s6) | Clamp values, location, supply, the X that RTL sim hides |
| 7 | [🔊 Level shifters and multi-voltage](#s7) | Low→high, high→low, enable level shifters, `-rule both` |
| 8 | [💾 Retention](#s8) | Save/restore, the always-on latch, what to retain |
| 9 | [📋 Power states and the PST](#s9) | Legal combinations, `add_power_state`, simstates |
| 10 | [⏸️ Clock gating](#s10) | The ICG, the glitch it prevents, the clock-gating check |
| 11 | [🔄 Dynamic power, activity and operand isolation](#s11) | Toggles, VCD/SAIF, glitch power, a 74 % cut |
| 12 | [💧 Leakage and multi-Vt](#s12) | HVT/SVT/LVT, temperature, what RTL can do |
| 13 | [🎚️ DVFS](#s13) | Voltage first then frequency; the controller FSM |
| 14 | [🏗️ Physical implementation with power intent](#s14) | Synthesis and place-and-route with UPF; always-on buffers |
| 15 | [🔍 Verification: power-aware sim, SVA, CLP, LEC](#s15) | Three kinds of checks and what each one catches |
| 16 | [🧾 Everything together: full UPF, memory sheet, rapid fire](#s16) | The whole UPF, the rules on one screen, 25 quick questions |
| 17 | [🧰 Miscellaneous: PMU gaps, clock crossing, clock switching, dividers](#s17) | The PMU's 4 gaps closed; 200 → 150 MHz with demux and merge; fast ↔ slow clock mux; even and odd dividers |

<br>

---

<a id="s0"></a>

## 0. 🗓️ The one-day plan

About **10 hours with breaks**. Do not skip the ❓ questions: say each answer **out loud** before you open it.

| Block | Time | Section | After this you can… |
|---|---|---|---|
| 🌅 Morning 1 | 09:00 – 09:40 | [§1 Power basics](#s1) | write P = αCV²f + leakage and say which technique attacks which term |
| | 09:40 – 10:20 | [§2 The example chip](#s2) | draw the chip and say who writes what (RTL, UPF or tool) |
| | 10:20 – 11:00 | [§3 UPF basics](#s3) | write domains, supply nets and supply sets from memory |
| ☕ | 11:00 – 11:10 | break | |
| 🌤️ Morning 2 | 11:10 – 11:50 | [§4 Power switch](#s4) | explain header vs footer, rush current and the ack |
| | 11:50 – 13:00 | [§5 Sequence + PMU FSM ⭐](#s5) | write the sequence and the FSM on a whiteboard |
| 🍽️ | 13:00 – 13:45 | lunch | |
| ☀️ Afternoon | 13:45 – 14:25 | [§6 Isolation](#s6) | choose clamp value, location and supply for any crossing |
| | 14:25 – 15:00 | [§7 Level shifters](#s7) | say when LS is needed and which kind |
| | 15:00 – 15:35 | [§8 Retention](#s8) | state the save/restore rules and what to retain |
| | 15:35 – 16:10 | [§9 Power states](#s9) | write a PST and `add_power_state` |
| ☕ | 16:10 – 16:20 | break | |
| | 16:20 – 17:00 | [§10 Clock gating](#s10) | draw the ICG and explain the glitch and the timing check |
| | 17:00 – 17:35 | [§11 Dynamic power](#s11) | explain activity, operand isolation and glitch power |
| | 17:35 – 18:00 | [§12 Leakage](#s12) | explain multi-Vt and the temperature effect |
| 🍽️ | 18:00 – 18:45 | dinner | |
| 🌙 Evening | 18:45 – 19:30 | [§13 DVFS](#s13) | explain the V/f order and write the controller |
| | 19:30 – 20:15 | [§14 Implementation](#s14) | explain what synthesis and P&R do with the UPF |
| | 20:15 – 21:00 | [§15 Verification](#s15) | say what PA-sim, SVA, CLP and LEC each catch |
| | 21:00 – 21:40 | [§16 Everything together](#s16) | rewrite the full UPF from memory; answer the rapid fire |

> [!TIP]
> **If you only have 3 hours:** §1 (brief), §2, §5, §6, §10, §13, then the [memory sheet](#s16-memory).
>
> **After the day:** [§17](#s17) goes deeper on the PMU, clock crossings, clock switching and dividers (about 2 hours).

<br>

---

<a id="s1"></a>

## 1. 🔋 Power basics: where the power goes and who fixes it

> **🏠 House analogy:** Your electricity bill has two parts.
> - **Using things** costs energy every time you use them: flicking switches, running the fan. That is **dynamic power**.
> - **Things left plugged in** cost energy even when nobody uses them: the TV on standby, a dripping hot-water tap. That is **leakage**.
>
> The saving tricks are the same as at home:
> - stop what is not needed (**clock gating**)
> - unplug rooms nobody is in (**power gating**)
> - run some rooms on a weaker supply (**multi-voltage**)
> - turn the supply up only when you need full speed (**DVFS**)

> **📱 Real chip:** In a phone, **gaming** is limited by dynamic power and heat (CPU and GPU at high voltage and frequency). **Standby** (screen off, waiting for a message) is limited by leakage: the chip sits idle for hours, and every leaking transistor drains the battery. A phone SoC fights both at once:
> - clock gating almost everywhere
> - power gating of idle CPU cores, GPU and DSPs
> - DVFS on the CPU and GPU
> - a small **always-on** island that stays awake to wake everyone else

### 1.1 💡 Concept in brief

```text
P_total   = P_dynamic + P_leakage        (+ a small short-circuit part)

P_dynamic = α · C · V² · f       α = activity: how often a node switches per clock cycle
                                 C = capacitance that is charged (wires + gate inputs)
                                 V = supply voltage
                                 f = clock frequency

P_leakage = V · I_leak           I_leak = current through transistors that are "off";
                                 it grows fast when Vt is low and when the chip is hot
```

| Technique | Term it attacks | Who writes it | Section |
|---|---|---|:--:|
| Clock gating | α of idle flops and of the clock tree | RTL (the enable) or synthesis (auto ICG) | [§10](#s10) |
| Operand isolation, toggle reduction | α in the datapath | RTL | [§11](#s11) |
| Multi-Vt cells | leakage | synthesis / P&R (library choice) | [§12](#s12) |
| Power gating | leakage of a whole idle block | RTL: PMU + controls · UPF: switch, isolation, retention | [§4](#s4)–[§8](#s8) |
| Multi-voltage (MSV) | V² of blocks that need not be fast | UPF: domains, supplies, level shifters | [§7](#s7) |
| DVFS | V and f at run time | RTL: controller · software: governor · UPF: states | [§13](#s13) |

### 1.2 🔍 In detail

**Energy vs power.** Energy per task = power × time.
- The **battery** cares about energy.
- **Heat** and **peak current** care about power.
- Interviewers like to mix the two, so always ask yourself which one the question is about.

**Worked numbers** (dynamic part only, same task):

| Change | Power | Time for the task | Dynamic energy per task |
|---|:--:|:--:|:--:|
| V: 1.0 → 0.8 V | × 0.64 | same | × 0.64 |
| f: 800 → 400 MHz | × 0.5 | × 2 | **× 1** (no saving!) |
| Both (DVFS) | × 0.32 | × 2 | × 0.64 |

- **Halving f alone does not save energy.** Each operation still costs αCV². The task just takes longer, and leakage energy (leakage power × the longer time) grows.
- Only a **lower V** cuts energy per operation. That is why DVFS lowers V together with f.

**Why the clock matters so much.**
- The clock net switches every cycle (α = 1, the highest possible).
- It has a huge C: the whole clock tree plus the clock pin of every flop.
- So it is often a third or more of dynamic power.
- Clock gating near the **root** of the tree saves the most, because a whole subtree stops.

**Leakage parts:**
- **Subthreshold** leakage is the main one. It is exponential in Vt and rises steeply with temperature.
- **Gate** leakage (tunnelling through thin oxide) and **junction** leakage add to it.
- Leakage exists whenever the supply is on, even with the clock stopped. **Only removing the supply (power gating) removes it.**

**Short-circuit (crowbar) current.**
- During a transition, PMOS and NMOS conduct together for a moment, so current flows straight from VDD to ground.
- Normally this is small.
- A gate whose input **floats mid-rail** sits in this state **all the time**. That is one of the two reasons isolation exists ([§6](#s6)).

**What each technique costs:**

| Technique | Saves | Costs |
|---|---|---|
| Clock gating | dynamic power of idle flops and of the clock tree below the gate | ICG cells; the enable has a timing check |
| Operand isolation | datapath toggles | hold flops or AND gates; a little delay |
| Multi-Vt | leakage | speed (HVT cells are slower) |
| Power gating | almost all leakage of the block | switch cells (area, IR drop), isolation, retention, a PMU, wake-up latency |
| Multi-voltage | V² on slower blocks | level shifters, more rails, more sign-off corners |
| DVFS | V² and f at run time | regulator, PLL or clock mux, controller, sign-off at every operating point |

### 1.3 🧾 RTL

**RTL not required** for this section: it is the theory. Every later section shows the RTL for its own technique.

### 1.4 🔌 UPF

**No UPF** here. UPF describes power **structure** (domains, supplies, switches, protection cells), not power numbers.

### 1.5 ❓ Interview questions

**Q1.1 (basic) Write the dynamic power equation. Which term does clock gating reduce, and which ones does DVFS reduce?**

<details><summary>Answer</summary>

P = α·C·V²·f.
- **Clock gating** cuts **α**: the gated clock and the flops behind it stop switching.
- **DVFS** cuts **V and f**. V counts twice, because it is squared.

</details>

**Q1.2 (basic) What is the difference between dynamic power and leakage? When does each one dominate?**

<details><summary>Answer</summary>

- **Dynamic power** is spent only when nodes switch, so it follows activity and frequency.
- **Leakage** is spent whenever the supply is on, even when nothing switches.
- Dynamic dominates in heavy use (gaming, video).
- Leakage dominates in long idle time (phone standby), in big chips with many idle blocks, at high temperature and with low-Vt cells.

</details>

**Q1.3 (medium) If I halve the clock frequency, does the battery last longer for the same task?**

<details><summary>Answer</summary>

Not by itself.
- Dynamic energy per operation is αCV², which does not depend on f. The task just takes twice as long.
- Leakage energy grows, because leakage power is paid for twice the time.
- Lowering f helps only if it lets you **lower V** too (DVFS), or if the frequency was being wasted on spin loops.

</details>

**Q1.4 (medium) Clock gating vs power gating: what does each save, what does each cost, how fast does each wake up?**

<details><summary>Answer</summary>

| | Clock gating | Power gating |
|---|---|---|
| Saves | dynamic power only | leakage (and dynamic) |
| State | kept | lost, unless retained |
| Wake-up | one or two cycles | microseconds (switch ramp, restore) |
| Hardware | ICG cells | switches, isolation, retention, a PMU sequence |
| Use for | short idle periods | long idle periods |

</details>

**Q1.5 (tricky) The clock is gated, nothing toggles, yet the block still burns power. Name every reason you can.**

<details><summary>Answer</summary>

1. **Leakage**: the supply is still on.
2. **The clock tree above the ICG** still toggles.
3. **Logic on other clocks** in the block (ungated or free-running clocks).
4. **Combinational logic driven by changing inputs** from other blocks: it toggles even without a clock.
5. **Analog parts** with static current (PLL, regulators, sensors).
6. **Memories** that are not in a sleep mode.
7. **Floating inputs** from a powered-off neighbour without isolation: crowbar current.

</details>

<br>

---

<a id="s2"></a>

## 2. 🏠 The example chip and the RTL ↔ UPF link

> **🏠 House analogy:** The chip is a house with two rooms.
> - **The hall** never goes dark. The **house manager** sits there and keeps the master switch board.
> - **The guest room** runs on a weaker supply and can be switched off when nobody uses it.
>
> Two documents describe the house:
> - The **furniture list** (RTL) says what each room does.
> - The **electrical blueprint** (UPF) says which room is on which circuit, where the switches are, which doors need a guard, and what must be written down before the lights go out.
>
> The manager's switch board (the PMU) is **furniture**: it is in the RTL. The blueprint only says "the guard at the guest-room door obeys the wire called `iso_en`".

> **📱 Real chip:** A phone SoC has an **always-on (AON) island** that never turns off. It holds the power controller, the real-time clock and the wake-up interrupt logic. Many **switchable islands** are powered up only when needed: CPU cores, GPU, video, camera, DSPs, the modem. Our example is the smallest version of that: one AON domain, one switchable domain.

### 2.1 💡 Concept in brief

```text
                                soc_top
 ┌────────────────────────────────────────────────────────────────────────────┐
 │ PD_TOP : always on, 1.0 V (SS_AON)                                         │
 │                                                                            │
 │  sleep_req ──►┌─────────┐ pmu__dsp__clk_en  ┌───────────┐                  │
 │  wake_req  ──►│  u_pmu  ├──────────────────►│ u_dsp_icg ├──── dsp_gclk ─┐  │
 │               │(pmu_fsm)│                   └───────────┘               │  │
 │               │         ├─ pmu__dsp__iso_en ──► ISO cells (UPF)         │  │
 │               │         ├─ pmu__dsp__save ────► retention (UPF)         │  │
 │               │         ├─ pmu__dsp__restore ─► retention (UPF)         │  │
 │               │         ├─ pmu__psw__sw_en ───► switch SW_DSP (UPF)     │  │
 │               │         │◄─ psw__pmu__ack ───── switch SW_DSP (UPF)     │  │
 │               └─────────┘                                               │  │
 │                                                                         │  │
 │  result_R ◄── ISO + LS (UPF) ◄──── dsp__top__count / dsp__top__valid ─┐ │  │
 │                                                                       │ │  │
 ├───────────────────────────────────────────────────────────────────────│─│──┤
 │ PD_DSP : switchable, 0.8 V (SS_DSP = VDDL_SW, made by SW_DSP)         │ │  │
 │                                                     ┌─────────────────┴─▼┐ │
 │  cpu__dsp__count_en ──── LS (UPF) ─────────────────►│       u_dsp        │ │
 │                                                     │ (dsp_blk, counter) │ │
 │                                                     └────────────────────┘ │
 └────────────────────────────────────────────────────────────────────────────┘
```

| House | Chip | Where it lives |
|---|---|---|
| The house | `soc_top` | RTL |
| The hall (never dark) | `PD_TOP`, always on, 1.0 V | UPF |
| The guest room | `PD_DSP`, switchable, 0.8 V | UPF |
| The house manager | `u_pmu` (`pmu_fsm`) | **RTL** |
| The guest room's main switch | `SW_DSP` (header switch cells) | UPF |
| The "room is live" lamp | `psw__pmu__ack` | UPF drives it; the RTL reads it |
| The guard at the door | isolation cells | UPF |
| The interpreter at the door | level shifters | UPF |
| The notebook in the battery box | retention latches | UPF |
| The room's metronome switch | `u_dsp_icg` (clock gate) | **RTL** |

**Who writes what:**

| Item | In RTL? | In UPF? | Who builds it |
|---|:--:|:--:|---|
| PMU FSM and its control registers | ✅ | named by net | you |
| Clock gate (ICG) and its enable | ✅ instance | ❌ | you (or synthesis auto-gating) |
| Isolation cells | ❌ | ✅ `set_isolation` | synthesis inserts them |
| Level shifters | ❌ | ✅ `set_level_shifter` | synthesis inserts them |
| Retention flops | ❌ (plain flops) | ✅ `set_retention` | synthesis maps plain flops to retention flops |
| Power switch cells | ❌ | ✅ `create_power_switch` | place-and-route inserts them |
| Always-on buffers, power pins | ❌ | implied | place-and-route |
| Domains, supplies, power states | ❌ | ✅ | — |

### 2.2 🔍 In detail: how UPF finds the RTL

The **only** link between the two files is the **net name**:

```text
   RTL (soc_top.v)                     UPF (soc.upf)
   ───────────────                     ─────────────
   wire pmu__dsp__iso_en;   ◄──────    set_isolation ... -isolation_signal pmu__dsp__iso_en
   wire pmu__dsp__save;     ◄──────    set_retention ... -save_signal {pmu__dsp__save high}
   wire pmu__psw__sw_en;    ◄──────    create_power_switch ... -control_port {sw_en pmu__psw__sw_en}
   wire psw__pmu__ack;      ◄──────    create_power_switch ... -ack_port {ack psw__pmu__ack {sw_en}}
```

How the tools use it:
1. The tool reads the RTL and builds the hierarchy.
2. It reads the UPF **at a scope**, here `soc_top`. The names in the UPF are looked up from that scope.
3. When it inserts an isolation cell, it connects the cell's **enable pin** to the net called `pmu__dsp__iso_en`.

So the PMU register `iso_en_R` really drives the clamps, although no RTL line connects them.

Every tool reads the same two files and does a different job:

| Tool | What it does with RTL + UPF |
|---|---|
| Power-aware simulator | turns PD_DSP to X when its supply is off, models the clamps, retention and switch, checks the sequence |
| Synthesis | inserts ISO and LS cells, maps retention flops, uses the 0.8 V library for PD_DSP, writes an updated UPF |
| Place-and-route | places switches and always-on buffers, builds a power grid per domain, routes secondary power pins |
| CLP (static) | checks that every crossing is protected, in every legal power state |
| LEC | proves the netlist equals the RTL, with the power intent applied on both sides |

**Rules this puts on the RTL designer:**
- **One power domain = whole RTL instances.** Never split a module across two domains. `u_dsp` is entirely in PD_DSP.
- **The PMU and the clock gate for PD_DSP live in the always-on domain.** They must work while PD_DSP is off.
- **Keep the control nets' names stable.** Make them flop outputs and do not put logic between the PMU and the cells. If a net is renamed, the UPF points at nothing (a script check is in [§15](#s15-script)).
- **The `ack` net has no driver in RTL.** The switch made by the UPF drives it. Lint will warn: waive it with a comment.

### 2.3 🧾 RTL

`soc_top.v` connects the three pieces. Note what is **missing**: no isolation, level-shifter, retention or switch cell.

```verilog
// ============================================================
// soc_top : the whole example chip
//   PD_TOP (always on, 1.0 V) : u_pmu, u_dsp_icg, result register
//   PD_DSP (switchable, 0.8 V): u_dsp
//   No isolation, level-shifter, retention or switch cell is written
//   here. The UPF adds them and wires them to the PMU nets by NAME.
// ============================================================
module soc_top(
//---------------------------------------------------------------------------
//System signals (always-on)
  input  wire       reset_n                ,
  input  wire       clk                    ,

//---------------------------------------------------------------------------
//Software controls (CPU registers in the real chip)
  input  wire       cpu__pmu__sleep_req    ,
  input  wire       cpu__pmu__wake_req     ,
  input  wire       cpu__dsp__count_en     ,

//---------------------------------------------------------------------------
//Result read by software
  output wire [7:0] top__cpu__result
);
  //PMU control nets (UPF: -isolation_signal pmu__dsp__iso_en, -save_signal pmu__dsp__save, ...)
  wire       pmu__dsp__clk_en  ;
  wire       pmu__dsp__iso_en  ;
  wire       pmu__dsp__save    ;
  wire       pmu__dsp__restore ;
  wire       pmu__psw__sw_en   ;
  wire       psw__pmu__ack     ;   // driven by the switch chain that UPF creates (-ack_port)

  wire       dsp_gclk          ;
  wire [7:0] dsp__top__count   ;
  wire       dsp__top__valid   ;
  reg  [7:0] result_R          ;

  //cpu ----> u_pmu ----> control nets ----> (UPF cells) ----> PD_DSP
  pmu_fsm u_pmu(
    .reset_n             (reset_n            ),
    .clk                 (clk                ),
    .cpu__pmu__sleep_req (cpu__pmu__sleep_req),
    .cpu__pmu__wake_req  (cpu__pmu__wake_req ),
    .psw__pmu__ack       (psw__pmu__ack      ),
    .pmu__dsp__clk_en    (pmu__dsp__clk_en   ),
    .pmu__dsp__iso_en    (pmu__dsp__iso_en   ),
    .pmu__dsp__save      (pmu__dsp__save     ),
    .pmu__dsp__restore   (pmu__dsp__restore  ),
    .pmu__psw__sw_en     (pmu__psw__sw_en    )
  );

  //clk ----> u_dsp_icg (en = pmu clk_en) ----> dsp_gclk ----> u_dsp
  icg_cell u_dsp_icg(
    .clk                 (clk                ),
    .en                  (pmu__dsp__clk_en   ),
    .se                  (1'b0               ),
    .gclk                (dsp_gclk           )
  );

  dsp_blk u_dsp(
    .reset_n             (reset_n            ),
    .clk                 (dsp_gclk           ),
    .top__dsp__count_en  (cpu__dsp__count_en ),
    .dsp__top__count     (dsp__top__count    ),
    .dsp__top__valid     (dsp__top__valid    )
  );

  //Result_Logic (always-on receiver of the PD_DSP outputs)
  always @(posedge clk) begin
    if(!reset_n)               result_R <= 8'd0;
    else if(dsp__top__valid)   result_R <= dsp__top__count;
    else                       result_R <= result_R;        // hold
  end
  assign top__cpu__result = result_R;

endmodule
```

`dsp_blk.v` is the switchable block. A counter stands in for real work. Nothing low-power is written here either:

```verilog
// ============================================================
// dsp_blk : the switchable block (PD_DSP, 0.8 V)
//   A counter stands in for real work. Nothing low-power is written
//   here: isolation, level shifters and retention come from the UPF.
// ============================================================
module dsp_blk(
//---------------------------------------------------------------------------
//System signals (gated clock from the ICG, chip reset)
  input  wire       reset_n                ,
  input  wire       clk                    ,

//---------------------------------------------------------------------------
//Input from PD_TOP (1.0 V -> 0.8 V crossing: high-to-low level shifter)
  input  wire       top__dsp__count_en     ,

//---------------------------------------------------------------------------
//Outputs to PD_TOP (0.8 V -> 1.0 V and off -> on: isolation + level shifter)
  output wire [7:0] dsp__top__count        ,
  output wire       dsp__top__valid            // 1 = count is new this cycle
);
  reg [7:0] count_R;
  reg       valid_R;

  //Count_Logic
  always @(posedge clk) begin
    if(!reset_n)                  count_R <= 8'd0;
    else if(top__dsp__count_en)   count_R <= count_R + 8'd1;
    else                          count_R <= count_R;       // hold
  end
  assign dsp__top__count = count_R;

  //Valid_Logic
  always @(posedge clk) begin
    if(!reset_n)                  valid_R <= 1'b0;
    else if(top__dsp__count_en)   valid_R <= 1'b1;
    else                          valid_R <= 1'b0;
  end
  assign dsp__top__valid = valid_R;

endmodule
```

The PMU (`pmu_fsm.v`) is in [§5](#s5), the clock gate (`icg_cell.v`) in [§10](#s10).

### 2.4 🔌 UPF

These are the UPF lines that **name RTL nets**. They are the whole link. The full file is in [§16](#s16).

```tcl
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_DSP}    ;# RTL instance name

create_power_switch SW_DSP -domain PD_DSP \
    -input_supply_port  {vin   VDDL} \
    -output_supply_port {vout  VDDL_SW} \
    -control_port       {sw_en pmu__psw__sw_en} \
    -ack_port           {ack   psw__pmu__ack {sw_en}} \
    -on_state           {on_s  vin {sw_en}} \
    -off_state          {off_s {!sw_en}}

set_isolation iso_dsp_out -domain PD_DSP -applies_to outputs -clamp_value 0 \
    -isolation_signal pmu__dsp__iso_en -isolation_sense high \
    -isolation_supply_set SS_AON -location parent

set_retention ret_dsp -domain PD_DSP -retention_supply_set SS_LAON \
    -save_signal {pmu__dsp__save high} -restore_signal {pmu__dsp__restore high}
```

### 2.5 ❓ Interview questions

**Q2.1 (basic) Do you write isolation cells in the RTL?**

<details><summary>Answer</summary>

Normally no.
- The UPF asks for them (`set_isolation`) and synthesis inserts them.
- The RTL provides only the **enable**, a flop in the always-on PMU, and the UPF points at that net by name.

If a team does hand-instantiate library isolation cells in RTL, the UPF must still describe them, so that simulators, CLP and implementation tools know they are isolation cells.

Writing plain AND gates in RTL as "isolation" is a bug:
- the tools do not know those gates must stay powered
- synthesis may restructure them
- CLP still reports the crossing as unprotected

</details>

**Q2.2 (basic) Which domain must the PMU be in, and why?**

<details><summary>Answer</summary>

The always-on domain.
- It must keep driving `iso_en`, `sw_en` and the retention controls **while PD_DSP is off**.
- It must be awake to see the wake request.

A PMU inside the domain it switches off would switch itself off and could never wake up.

</details>

**Q2.3 (medium) The clock gate that feeds PD_DSP: which domain does it go in?**

<details><summary>Answer</summary>

The always-on domain (PD_TOP), as `u_dsp_icg` is here. There are three reasons:
1. Its enable comes from the PMU and must hold the clock off through the whole power-down and power-up. If the ICG were inside PD_DSP, its latch would lose power and go X, and the gated clock would be X during power-up.
2. The clock must be stopped **before** isolation and save, and must stay stopped while PD_DSP's supply is ramping.
3. An ICG in the always-on domain sends a clean 0 into PD_DSP. An ICG inside PD_DSP would itself be an off-domain output: unknown during power-up.

</details>

**Q2.4 (medium) How does the UPF "find" `pmu__dsp__iso_en`? What breaks it?**

<details><summary>Answer</summary>

The UPF is applied at a scope (`soc_top` here, set with `set_scope` or `load_upf -scope`), and the tool looks the name up in the RTL hierarchy from that scope.

It breaks if:
- someone **renames** the net in RTL
- the name is at a different level of hierarchy than the UPF scope
- the net is **optimized away or merged** before the power intent is applied

Prevention:
- keep control nets as named flop outputs
- run a name check: the tool reports unresolved UPF objects, and a script check is in [§15](#s15-script)
- let synthesis apply the power intent before it optimizes

</details>

**Q2.5 (tricky) `psw__pmu__ack` has no driver in the RTL. What happens in lint, in plain RTL simulation, and in power-aware simulation?**

<details><summary>Answer</summary>

- **Lint:** "undriven net" warning. Waive it with a comment that points to `-ack_port` in the UPF.
- **Plain RTL simulation (no UPF):**
  - The net is `z`. `if (psw__pmu__ack)` and `if (!psw__pmu__ack)` both take the **else** branch, so the PMU hangs in `S_SW_OFF` or `S_SW_ON`.
  - Fix it in the testbench: model the switch and drive (or `force`) the ack. The testbench of this guide does exactly that.
- **Power-aware simulation:** the simulator builds the switch from `create_power_switch` and drives `ack` from the `-ack_port` expression (`{sw_en}`), optionally after `-ack_delay`.

</details>

<br>

---

<a id="s3"></a>

## 3. 🧱 UPF basics: power domains and supplies

> **🏠 House analogy:** The blueprint first lists:
> - **the rooms**: the power domains
> - **the sockets on the outside wall** where the street power comes in: the supply ports
> - **the cables inside the walls**: the supply nets
>
> Every room needs a **pair** of wires, live and neutral. UPF calls that pair a **supply set** (power + ground). A room's main pair is its **primary** supply set.

> **📱 Real chip:** A phone SoC has many power domains:
> - each CPU core, the CPU cluster's shared cache, the GPU, video, camera, DSPs, the modem, the always-on island
>
> They share a handful of rails from the PMIC (the power-management chip on the board), for example:
> - a CPU rail, a GPU rail, a main "core" rail, a memory rail, an always-on rail, and 1.8 V for I/O
>
> Domains that share a rail but are switched separately each get their own switch, so each has its own switched net.

### 3.1 💡 Concept in brief

| UPF object | What it is | In our chip |
|---|---|---|
| **Power domain** | a group of instances that share one primary supply and power up/down together | `PD_TOP`, `PD_DSP` |
| **Supply port** | a supply pin on a scope boundary (or on a switch) | `VDD`, `VDDL`, `VSS`; switch ports `vin`, `vout` |
| **Supply net** | a wire that carries a supply | `VDD`, `VDDL`, `VDDL_SW`, `VSS` |
| **Supply set** | a bundle of functions: `power`, `ground` (and optional `nwell`, `pwell`) | `SS_AON`, `SS_LAON`, `SS_DSP` |
| **Primary supply set** | the supply set every cell of the domain is connected to | `PD_DSP.primary = SS_DSP` |
| **Scope** | the RTL instance the UPF commands apply to | `soc_top` |

```text
  VDD  (1.0 V) ─────────────────────────────── SS_AON  ── PD_TOP.primary
  VDDL (0.8 V) ──┬──────────────────────────── SS_LAON ── retention latches of PD_DSP
                 │      ┌───────────┐
                 └─ vin ┤  SW_DSP   ├ vout ─── VDDL_SW ─── SS_DSP ── PD_DSP.primary
                        └─────▲─────┘
                         pmu__psw__sw_en
  VSS  ──────────────────────────────────────── ground of all three sets
```

### 3.2 🔍 In detail

- **Domain membership:**
  - `-elements {u_dsp}` puts that instance (and everything under it) in PD_DSP.
  - `-elements {.}` puts the **current scope itself** in PD_TOP.
  - Child instances that are not listed anywhere **inherit** their parent's domain. That is why `u_pmu` and `u_dsp_icg` are in PD_TOP without being named.
- **Implicit connection:** every cell in a domain gets its VDD/VSS pins tied to the domain's primary supply automatically. The RTL never has power pins.
- **Domain boundary:** the ports of the domain's root instances. A signal that crosses the boundary is a **crossing**. Isolation and level-shifter rules apply to crossings (`-applies_to inputs | outputs | both`).
- **Why supply sets?**
  - A strategy can say "the parent's primary" without knowing which net that is.
  - Power and ground travel together.
  - The UPF of an IP can be written with **supply set handles** before the SoC decides the real nets.
- **Two ways to give a domain its primary supply** (use one style):
  - in `create_power_domain`: `-supply {primary SS_DSP}`
  - later: `associate_supply_set SS_DSP -handle PD_DSP.primary`
  - Old UPF 1.0 style: `set_domain_supply_net PD_DSP -primary_power_net VDDL_SW -primary_ground_net VSS`
- **Hierarchical UPF:** each IP has its own UPF file, loaded at its instance with `load_upf ip.upf -scope u_ip`. The SoC UPF then connects the IP's supply ports to SoC nets.
- **Supply states in simulation:**
  - A supply net carries a **state** (`FULL_ON`, `OFF`, `PARTIAL_ON`, `UNDETERMINED`) and a **voltage**.
  - The testbench drives the top supply ports with the UPF package functions, for example `supply_on("VDD", 1.0)` and `supply_off("VDDL")` (`import UPF::*;`).
- **Versions:** UPF 1.0 (Accellera, 2007) → IEEE 1801-2009 (UPF 2.0) → 1801-2013 (2.1) → 1801-2015 (3.0) → 1801-2018 (3.1), and later revisions. The commands in this guide are 2.x style, which every current tool reads. CPF is the older Cadence/Si2 format for the same purpose.
- **How tools load it:** the simulator, synthesis, P&R and CLP all read the **same** UPF. Simulator switches are, for example:
  - `xrun -lps_1801 soc.upf`
  - `vcs -upf soc.upf`
  - Questa `vopt -pa_upf soc.upf`

### 3.3 🧾 RTL

**RTL not required.** Domains and supplies are pure power intent.

What the RTL **does** decide: the **hierarchy**. A domain is made of whole instances, so the RTL must put each block that switches separately in **its own instance**. Here that is `u_dsp`. If the switchable logic were mixed into `soc_top`'s own always blocks, no `-elements` list could separate it.

### 3.4 🔌 UPF

```tcl
upf_version 2.1

# ---- supply ports and nets -------------------------------------------
create_supply_port VDD                  ;# 1.0 V pin, always on
create_supply_port VDDL                 ;# 0.8 V pin, always on (feeds the switch and the retention latches)
create_supply_port VSS

create_supply_net  VDD
create_supply_net  VDDL
create_supply_net  VDDL_SW              ;# 0.8 V after the switch = PD_DSP's rail
create_supply_net  VSS

connect_supply_net VDD  -ports VDD
connect_supply_net VDDL -ports VDDL
connect_supply_net VSS  -ports VSS

# ---- supply sets: power + ground bundled ----------------------------
create_supply_set SS_AON  -function {power VDD}     -function {ground VSS}
create_supply_set SS_LAON -function {power VDDL}    -function {ground VSS}
create_supply_set SS_DSP  -function {power VDDL_SW} -function {ground VSS}

# ---- power domains --------------------------------------------------
create_power_domain PD_TOP -elements {.}     -supply {primary SS_AON}
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_DSP}
```

### 3.5 ❓ Interview questions

**Q3.1 (basic) What is a power domain?**

<details><summary>Answer</summary>

A group of logic that shares the same **primary supply**, so it is powered on and off together and runs at the same voltage. Every domain boundary is a place where isolation and/or level shifting may be needed.

</details>

**Q3.2 (basic) Supply port, supply net, supply set: what is the difference?**

<details><summary>Answer</summary>

- **Port:** a supply pin on a boundary (the chip, a scope or a switch).
- **Net:** the wire that carries the supply between ports.
- **Supply set:** a named bundle of functions (`power`, `ground`, optionally wells) that strategies and domains refer to, so they do not have to name individual nets.

</details>

**Q3.3 (medium) `u_pmu` is not listed in any `-elements`. Which domain is it in?**

<details><summary>Answer</summary>

PD_TOP.
- `create_power_domain PD_TOP -elements {.}` puts the `soc_top` scope in PD_TOP.
- Every child that is not explicitly put in another domain inherits its parent's domain.
- Only `u_dsp` is moved to PD_DSP. So `u_pmu`, `u_dsp_icg` and `result_R` are in PD_TOP.

</details>

**Q3.4 (medium) Why do we need a separate `VDDL` and `VDDL_SW`? Couldn't PD_DSP use `VDDL` directly?**

<details><summary>Answer</summary>

`VDDL_SW` is the **output of the switch**: it goes to 0 when PD_DSP is off. `VDDL` is the **input of the switch** and stays on, for two reasons:
1. The switch needs an always-on input.
2. The **retention latches** of PD_DSP need an always-on 0.8 V supply (`SS_LAON`) to keep their data while `VDDL_SW` is off.

If PD_DSP used `VDDL` directly, it could never be switched off.

</details>

**Q3.5 (tricky) For each pair of domains, does the crossing need isolation, a level shifter, or both?**

| Case | A → B |
|---|---|
| (a) | both 0.8 V; A switchable, B always on |
| (b) | A 0.8 V, B 1.0 V; both always on |
| (c) | A 0.8 V switchable, B 1.0 V always on |
| (d) | A always on, B switchable; same voltage |

<details><summary>Answer</summary>

| Case | Isolation | Level shifter | Why |
|---|:--:|:--:|---|
| (a) | ✅ | ❌ | A can be off while B is on; same voltage |
| (b) | ❌ | ✅ | never off; different voltage |
| (c) | ✅ | ✅ | both reasons; often one **enable level shifter** cell ([§7](#s7)) |
| (d) | ❌ | ❌ | the driver is always on; a powered-off receiver needs no protection for correctness (some flows still clamp such inputs, to avoid sneak current into the unpowered gates) |

The rule: **isolation is about OFF → ON; the level shifter is about a voltage difference.** The power states ([§9](#s9)) tell the tool which combinations really happen.

</details>

<br>

---

<a id="s4"></a>

## 4. 🔌 Power gating and the power switch

> **🏠 House analogy:** When nobody uses the guest room, you switch it off **at the fuse box**. Now nothing in that room can waste power, not even the TV on standby.
> - If you threw one huge switch, everything in the room would start at once and the hall lights would flicker. So the "switch" is really **a row of small switches**, flipped one after another.
> - A little lamp on the fuse box lights when the **last** one is closed: "room is live". That lamp is the **ack**.

> **📱 Real chip:** A CPU core that stays idle long enough is **power-collapsed**.
> - Thousands of small **header switch cells**, spread in columns over the core, cut its supply.
> - On wake-up they are turned on as a **chain** over a few microseconds, so the inrush current does not pull down the supply of the neighbouring cores that are still running.
> - The power controller waits for the chain's **acknowledge** before it continues.

### 4.1 💡 Concept in brief

**Power gating** puts switch transistors between an always-on rail and the block's own rail. When the block is idle, the switches open and the block's leakage (almost) disappears.

```text
      Header switch (common)                    Footer switch

      VDDL (always on) ───────                  VDDL ─────────────────
               │                                        │
            [PMOS] ◄── sw_en                        [ block ]
               │                                        │
      VDDL_SW (virtual VDD)                     VSS_SW (virtual ground)
               │                                        │
           [ block ]                                [NMOS] ◄── sw_en
               │                                        │
      VSS ─────────────────────                 VSS ─────────────────
```

| | Header (PMOS on the VDD side) | Footer (NMOS on the VSS side) |
|---|---|---|
| Switched rail | virtual VDD (`VDDL_SW`) | virtual ground |
| Area for the same current | larger (PMOS is weaker) | smaller |
| Ground | **one common ground** for the whole chip | each gated block has its own ground |
| Used | **most SoCs** | rarely |

Headers win because:
- the chip keeps one clean common ground
- domains already differ on the VDD side (different voltages), so switching that side fits naturally

### 4.2 🔍 In detail

**What a switch cell looks like.** Each cell has:
- an input supply pin (to `VDDL`)
- an output supply pin (to `VDDL_SW`)
- an **enable in**
- a buffered **enable out**

Enable-out feeds the next cell's enable-in, which makes a **daisy chain**. The enable-out of the last cell is the **ack**.

```text
  sw_en ──► [SW 1] ──► [SW 2] ──► [SW 3] ── ... ──► [SW n] ──► ack
              │          │          │                 │
              └──────────┴──── VDDL_SW (PD_DSP rail) ─┘
```

**Rush (inrush) current.**
- Turning on charges the whole domain's capacitance: I = C · dV/dt.
- Turning on all switches at once makes a big current spike. That causes:
  - IR drop and ground bounce on the shared supply
  - a possible upset of **neighbouring blocks that are running**
- The fixes:
  - a daisy chain (each cell adds a delay)
  - **two chains**: a few **weak** "trickle" switches first to charge the rail slowly, then the **strong** switches for low resistance in operation
- Turning **off** has no inrush, so it can be fast.

**Sizing the switches.**
- All the switches in parallel have an on-resistance, which costs IR drop: typically a few percent of VDD.
- More switches mean less drop, but more area and more off-state leakage of the switches themselves.
- Switch cells are made with high-Vt or thick-oxide transistors so that they leak little when off.

**Why wait for the ack.**
- The turn-on time depends on process, voltage and temperature.
- The ack is the real "done": the enable has travelled through every cell.
- A fixed timer would have to be sized for the worst corner, and could still be wrong.
- Many PMUs also add a programmable settle delay after the ack, because the cell library may specify one.

**When the switches are open:**
- The virtual rail decays slowly towards 0 through leakage.
- On the way down it passes through "partially on" voltages.
- So the outputs of the block can be **anything** from the first moment. This is why isolation must already be on **before** the switches open.

**Break-even time.** Power gating costs energy:
- charging the domain capacitance again
- save and restore
- the PMU's own activity

It pays off only if the block stays off long enough:

```text
  t_break_even = E_overhead / (P_leak_when_on - P_leak_when_off)
```

If the expected idle time is shorter than this, clock gating is the better choice. The OS idle governor makes exactly this choice when it picks an idle state: each state has a "target residency" (its break-even time) and an exit latency.

### 4.3 🧾 RTL

**RTL not required for the switch itself.** The UPF creates it and place-and-route places the cells.

What the RTL does: the PMU **drives the enable from a flop** and **waits on the ack**.

```verilog
  //Switch_Enable_Logic
  always @(posedge clk) begin
    if(!reset_n)                   sw_en_R <= 1'b1;         // PD_DSP starts ON: switches closed
    else begin
           if(sw_en_sel == CLR)    sw_en_R <= 1'b0;
      else if(sw_en_sel == SET)    sw_en_R <= 1'b1;
      else                         sw_en_R <= sw_en_R;      // hold
    end
  end
  assign pmu__psw__sw_en = sw_en_R;
```

```verilog
      S_SW_ON   : begin
                    ...
                    sw_en_sel    =   SET;
                    if (psw__pmu__ack)        next_state = S_RESTORE;  // supply good
                    else                      next_state = S_SW_ON;    // wait (chain is turning on)
                  end
```

For plain RTL simulation, the testbench must stand in for the switch. This is the model the testbench of this guide uses: a 4-segment chain, so the ack follows `sw_en` 4 cycles later.

```verilog
  // ---- switch chain model: ack follows sw_en after 4 cycles (segments close one by one)
  reg [3:0] chain = 4'b1111;
  always @(posedge clk) chain <= {chain[2:0], dut.pmu__psw__sw_en};
  wire rail_on = chain[3];
  initial force dut.psw__pmu__ack = 1'b1;
  always @(rail_on) force dut.psw__pmu__ack = rail_on;
```

### 4.4 🔌 UPF

```tcl
create_power_switch SW_DSP -domain PD_DSP \
    -input_supply_port  {vin   VDDL} \
    -output_supply_port {vout  VDDL_SW} \
    -control_port       {sw_en pmu__psw__sw_en} \
    -ack_port           {ack   psw__pmu__ack {sw_en}} \
    -on_state           {on_s  vin {sw_en}} \
    -off_state          {off_s {!sw_en}}

map_power_switch SW_DSP -domain PD_DSP -lib_cells {HDR_SW_X4}     ;# which library cell to use (name is an example)
```

| Option | Meaning |
|---|---|
| `-input_supply_port {vin VDDL}` | the switch's input pin, on the always-on 0.8 V net |
| `-output_supply_port {vout VDDL_SW}` | the output pin; drives PD_DSP's rail |
| `-control_port {sw_en pmu__psw__sw_en}` | the control pin, connected to the PMU's RTL net |
| `-ack_port {ack psw__pmu__ack {sw_en}}` | the ack pin drives the PMU's RTL net; its value is the expression `{sw_en}` (after the chain delay) |
| `-ack_delay` (optional) | how long the ack takes in simulation |
| `-on_state {on_s vin {sw_en}}` | when `sw_en` = 1, the output follows `vin` |
| `-off_state {off_s {!sw_en}}` | when `sw_en` = 0, the output is off |
| `map_power_switch` | which library switch cell implements it |

The UPF describes **one logical switch**. Place-and-route turns it into hundreds or thousands of cells in rows or columns, and chains their enables.

### 4.5 ❓ Interview questions

**Q4.1 (basic) Why power gate? What does it save that clock gating cannot?**

<details><summary>Answer</summary>

Clock gating stops switching, but the supply is still on, so the block still **leaks**. Power gating removes the supply, so the block's leakage (almost) disappears.

In deep-submicron processes, leakage of idle blocks is a large part of standby power, so power gating is the main standby technique.

</details>

**Q4.2 (basic) Header or footer switch: which is more common, and why?**

<details><summary>Answer</summary>

**Header** (PMOS between VDD and the virtual VDD).
- The chip keeps **one common ground**. Signals, isolation cells and analog blocks all reference the same VSS.
- Domains already differ on the VDD side because of their different voltages.

Footers (NMOS) are smaller for the same current, because NMOS is stronger. But they create a separate virtual ground per block.

</details>

**Q4.3 (medium) What is rush current, why is it dangerous, and how is it controlled?**

<details><summary>Answer</summary>

**What it is:** the current that charges the domain's capacitance when the switches close: I = C·dV/dt.

**Why it is dangerous:** if all switches close at once, the spike causes IR drop and ground bounce on the shared rail. That can:
- make running neighbours fail timing
- reset always-on logic

**How it is controlled:**
- daisy-chained enables, so the switches turn on one after another
- a weak "trickle" chain first, then the strong chain
- the PMU waits for the ack before the next step
- dynamic IR analysis of the power-up event at sign-off

</details>

**Q4.4 (medium) Why does the PMU wait for an ack instead of counting a fixed number of cycles?**

<details><summary>Answer</summary>

The chain's delay varies with process, voltage and temperature, and the PMU clock may also change. The ack is the real signal that the last switch is on.

A fixed counter must be sized for the slowest corner:
- it wastes time in every other corner
- it fails silently if the estimate is wrong

The ack also tells the PMU when the domain is **really off**, before it reports "off" to software or accepts the next wake-up.

Good PMUs add a **timeout**: if the ack never comes, they raise an error instead of hanging.

</details>

**Q4.5 (tricky) The block is idle for 20 µs at a time. Should it be power gated?**

<details><summary>Answer</summary>

Compare the idle time with the **break-even time**: t_be = E_overhead / P_leak_saved.
- E_overhead is the energy to recharge the domain, plus save and restore, plus the PMU's work.
- If 20 µs is **shorter** than t_be, power gating **loses** energy, so use clock gating.

The **wake-up latency** must also fit the deadline. If the block must answer within 2 µs and power-up takes 10 µs, you cannot power gate however long the idle time is.

That is why systems have several idle states (clock-gated, retention, off), and a governor picks one based on the predicted idle time.

</details>

<br>

---

<a id="s5"></a>

## 5. 🔁 The power sequence and the PMU FSM ⭐

> **🏠 House analogy:** Before switching off the guest room, the house manager follows a checklist, one step at a time:
> 1. **Stop the metronome**, so nobody in the room moves (clock off).
> 2. **Post the guard** at the door, so nothing strange comes out (isolate).
> 3. **Copy the whiteboard** into the notebook in the battery box (save).
> 4. **Switch the room off** at the fuse box, and wait until the "live" lamp goes dark (switch off, wait ack = 0).
>
> Coming back is the mirror image:
> 1. Power on, and wait for the lamp.
> 2. Copy the notebook back to the whiteboard.
> 3. Send the guard away.
> 4. Start the metronome.
>
> The manager never skips a step and never changes the order.

> **📱 Real chip:** When a phone CPU core enters its deepest idle state, the OS asks the power controller to collapse it. The controller then:
> 1. stops the core's clock
> 2. clamps its outputs to the interconnect
> 3. saves the state that must survive (in retention flops, or by software into always-on memory)
> 4. opens the switches and waits for the acknowledge
>
> An interrupt wakes the core up, and the controller runs the same steps backwards.

### 5.1 💡 Concept in brief

```text
  POWER DOWN                                       POWER UP  (the mirror image)
  1. clock off     clk_en  = 0                     1. switch on     sw_en   = 1, wait ack = 1
  2. isolate       iso_en  = 1                     2. restore       restore = 1  (one-cycle pulse)
  3. save          save    = 1 (one-cycle pulse)   3. release iso   iso_en  = 0
  4. switch off    sw_en   = 0, wait ack = 0       4. clock on      clk_en  = 1

  "The last thing switched off is the first thing switched on."
```

| Step | Why it is here |
|---|---|
| Clock off **first** | nothing may change while we isolate and save; save needs a frozen state |
| Isolate **before** switch off | when the rail drops, the outputs go X / mid-rail; the clamp must already be there |
| Save **after** clock off, **before** switch off | it needs a frozen state **and** power still on |
| Switch off last, wait ack = 0 | only then is the domain really off (safe to report "off" or accept a new wake) |
| Switch on first, wait ack = 1 | nothing works until the supply is good |
| Restore **after** ack = 1 | the flops need power to take the restored value |
| Release isolation **after** restore | the receivers must see the restored, correct value, never garbage |
| Clock on **last** | the block starts from the restored state, with its outputs already visible |

> [!IMPORTANT]
> **Hard rules** (break them and the chip fails):
> - isolation is on **before** the supply goes off, and stays on until the supply is good **and** the state is restored
> - save happens with the **power on** and the **clock stopped**
> - restore happens with the **power good** and the **clock stopped**
>
> **Choices** (both orders are seen in real chips):
> - clock off before or after isolate
> - clock on before or after releasing isolation (some PMUs run the clock first so the block can finish an internal reset, then release the clamps)

### 5.2 🔍 In detail: the PMU

**What the PMU is.** An FSM in the **always-on** domain.
- **Inputs:** requests (sleep and wake, from software or from hardware idle/wake events) and acks.
- **Outputs:** one **register** per control wire.

```text
  POWER DOWN  ─────────────────────────────────────────────────────────────────────────►

  ┌──────┐ sleep_req ┌───────────┐   ┌──────────┐   ┌────────┐   ┌──────────┐ ack=0 ┌───────┐
  │ S_ON ├──────────►│ S_CLK_OFF ├──►│ S_ISO_ON ├──►│ S_SAVE ├──►│ S_SW_OFF ├──────►│ S_OFF │
  └──▲───┘           │ clk_en=0  │   │ iso_en=1 │   │ save=1 │   │ sw_en=0  │       └───┬───┘
     │               └───────────┘   └──────────┘   └────────┘   └──────────┘           │
     │                                                                         wake_req │
     │       ┌──────────┐   ┌───────────┐   ┌───────────┐  ack=1  ┌─────────┐           │
     └───────┤ S_CLK_ON │◄──┤ S_ISO_OFF │◄──┤ S_RESTORE │◄────────┤ S_SW_ON │◄──────────┘
             │ clk_en=1 │   │ iso_en=0  │   │ restore=1 │         │ sw_en=1 │
             └──────────┘   └───────────┘   └───────────┘         └─────────┘

  ◄─────────────────────────────────────────────────────────────────────────────  POWER UP
```

**Each state picks a `_sel` code for each control** (`CLR` = drive 0, `SET` = drive 1, `HOLD` = keep):

| State | clk_en | iso_en | save | restore | sw_en | Leaves when |
|---|:--:|:--:|:--:|:--:|:--:|---|
| `S_ON` | HOLD | HOLD | CLR | CLR | HOLD | `sleep_req` |
| `S_CLK_OFF` | **CLR** | HOLD | CLR | CLR | HOLD | next cycle |
| `S_ISO_ON` | HOLD | **SET** | CLR | CLR | HOLD | next cycle |
| `S_SAVE` | HOLD | HOLD | **SET** | CLR | HOLD | next cycle |
| `S_SW_OFF` | HOLD | HOLD | CLR | CLR | **CLR** | `ack` = 0 |
| `S_OFF` | HOLD | HOLD | CLR | CLR | HOLD | `wake_req` |
| `S_SW_ON` | HOLD | HOLD | CLR | CLR | **SET** | `ack` = 1 |
| `S_RESTORE` | HOLD | HOLD | CLR | **SET** | HOLD | next cycle |
| `S_ISO_OFF` | HOLD | **CLR** | CLR | CLR | HOLD | next cycle |
| `S_CLK_ON` | **SET** | HOLD | CLR | CLR | HOLD | next cycle |

Design points:
- **Registered outputs.** Every control is a flop output, so it cannot glitch. These wires fan out to many cells:
  - a glitch on `iso_en` lets garbage through
  - a glitch on `save` or `restore` corrupts retention
  - a glitch on `sw_en` half-powers the block
- **One-cycle pulses.** `save` and `restore` are `SET` in one state and `CLR` in every other state, so each is exactly one cycle long. If the cell library needs a longer pulse, add a counter state.
- **Outputs change one cycle after the state that asks for them**, because they are registered. In the trace below, `S_CLK_OFF` is in cycle 12 and `clk_en` = 0 appears in cycle 13.
- **Waits.** `S_SW_OFF` waits for `ack` = 0 and `S_SW_ON` waits for `ack` = 1. Nothing moves on a guess.
- **Reset (cold boot).**
  - The PMU resets into `S_ON` with `clk_en` = 1 and `sw_en` = 1, so PD_DSP starts powered.
  - Another valid choice is to start in `S_OFF` and let software power the block up.
  - Either way, the **reset values of `sw_en` and `iso_en` are a power decision**: they set what the switch and the clamps do the moment the always-on domain comes up.
- **Illegal state.** It goes to safe settings (clock off, isolation on, switches on) and then runs the normal power-up path through `S_SW_ON`.
- **Requests.**
  - `sleep_req` is looked at only in `S_ON`, and `wake_req` only in `S_OFF`. A one-cycle pulse that arrives in another state is **lost**.
  - In a real chip, requests are **levels** (a register bit held until the PMU's status says "done") or are latched in the PMU.

**What a production PMU adds:**
- **A timeout** on every ack wait, with an error interrupt.
- **An abort path:** a wake request during power-down goes straight to the power-up path.
- **Programmable delays** between steps, from the cell datasheets.
- **A status register** for software.
- **Domain reset** control, for flops that are not retained.
- **Bus quiescing before isolation.** The PMU asks the block or the interconnect to stop new transactions and waits until the outstanding ones finish. Otherwise the interconnect waits forever for a response that the clamped block can never send. Arm's low-power Q-channel and P-channel interfaces are standard handshakes for this.

> [!NOTE]
> ➡️ **Go deeper:** [§17.1](#s17-1) closes the four gaps of this FSM: a wake during power-down, a sleep during power-up, request pulses that get lost, and an ack that never comes. It also adds the quiesce handshake and the domain reset, with RTL, a state diagram and waveforms of each case.

### 5.3 🧾 RTL: `pmu_fsm.v`

```verilog
// ============================================================
// pmu_fsm : always-on power controller for PD_DSP
//   Control path : the FSM picks next_state and one _sel per control wire
//   Datapath     : one register per control wire -> every wire is a flop
//                  output, so it can never glitch
//   Power-down   : clock off -> isolate -> save -> switch off (wait ack = 0)
//   Power-up     : switch on (wait ack = 1) -> restore -> release iso -> clock on
// ============================================================
module pmu_fsm(
//---------------------------------------------------------------------------
//System signals (always-on clock and chip reset)
  input  wire reset_n                      ,
  input  wire clk                          ,

//---------------------------------------------------------------------------
//Requests from software (a CPU register in the real chip)
  input  wire cpu__pmu__sleep_req          ,
  input  wire cpu__pmu__wake_req           ,

//---------------------------------------------------------------------------
//Handshake from the power-switch chain (made by UPF create_power_switch)
  input  wire psw__pmu__ack                ,   // 1 = PD_DSP supply is really up

//---------------------------------------------------------------------------
//Controls to PD_DSP (the UPF strategies point at these nets by name)
  output wire pmu__dsp__clk_en             ,   // -> ICG                 : 1 = dsp clock runs
  output wire pmu__dsp__iso_en             ,   // -> set_isolation       : 1 = outputs clamped
  output wire pmu__dsp__save               ,   // -> set_retention       : pulse = save state
  output wire pmu__dsp__restore            ,   // -> set_retention       : pulse = restore state
  output wire pmu__psw__sw_en                  // -> create_power_switch : 1 = switches closed (power on)
);

  //_sel codes (same meaning for every control wire)
  localparam CLR  = 2'b00;   // drive 0
  localparam SET  = 2'b01;   // drive 1
  localparam HOLD = 2'b10;   // keep the value

  //States
  localparam S_ON      = 4'd0;   // PD_DSP runs; wait for a sleep request
  localparam S_CLK_OFF = 4'd1;   // down 1: stop the clock, so no flop changes from here on
  localparam S_ISO_ON  = 4'd2;   // down 2: clamp the outputs BEFORE they can go X
  localparam S_SAVE    = 4'd3;   // down 3: save pulse, flops -> retention latches
  localparam S_SW_OFF  = 4'd4;   // down 4: open the switches; wait until ack = 0
  localparam S_OFF     = 4'd5;   // PD_DSP off; wait for a wake request
  localparam S_SW_ON   = 4'd6;   // up 1  : close the switches; wait until ack = 1
  localparam S_RESTORE = 4'd7;   // up 2  : restore pulse, retention latches -> flops
  localparam S_ISO_OFF = 4'd8;   // up 3  : outputs are valid again, release the clamps
  localparam S_CLK_ON  = 4'd9;   // up 4  : restart the clock

  reg [3:0] current_state, next_state;

  reg [1:0] clk_en_sel  ;
  reg [1:0] iso_en_sel  ;
  reg [1:0] save_sel    ;
  reg [1:0] restore_sel ;
  reg [1:0] sw_en_sel   ;

  reg       clk_en_R    ;
  reg       iso_en_R    ;
  reg       save_R      ;
  reg       restore_R   ;
  reg       sw_en_R     ;

  // -------------------- Control path ------------------------
  always @(posedge clk) begin
    if(!reset_n) begin                 // synchronous reset
      current_state <= S_ON;           // chip reset: PD_DSP starts ON (supplies come up before reset ends)
    end else begin
      current_state <= next_state;
    end
  end

  always @(*) begin
    case (current_state)
      S_ON      : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    if (cpu__pmu__sleep_req)  next_state = S_CLK_OFF;
                    else                      next_state = S_ON;
                  end
      S_CLK_OFF : begin
                    clk_en_sel   =   CLR;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    next_state   =   S_ISO_ON;
                  end
      S_ISO_ON  : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   SET;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    next_state   =   S_SAVE;
                  end
      S_SAVE    : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   SET;          // CLR in every other state -> one-cycle pulse
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    next_state   =   S_SW_OFF;
                  end
      S_SW_OFF  : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   CLR;
                    if (!psw__pmu__ack)       next_state = S_OFF;      // supply really gone
                    else                      next_state = S_SW_OFF;   // wait
                  end
      S_OFF     : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    if (cpu__pmu__wake_req)   next_state = S_SW_ON;
                    else                      next_state = S_OFF;
                  end
      S_SW_ON   : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   SET;
                    if (psw__pmu__ack)        next_state = S_RESTORE;  // supply good
                    else                      next_state = S_SW_ON;    // wait (chain is turning on)
                  end
      S_RESTORE : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   SET;          // CLR in every other state -> one-cycle pulse
                    sw_en_sel    =   HOLD;
                    next_state   =   S_ISO_OFF;
                  end
      S_ISO_OFF : begin
                    clk_en_sel   =   HOLD;
                    iso_en_sel   =   CLR;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    next_state   =   S_CLK_ON;
                  end
      S_CLK_ON  : begin
                    clk_en_sel   =   SET;
                    iso_en_sel   =   HOLD;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   HOLD;
                    next_state   =   S_ON;
                  end
      default   : begin                    // illegal state: safe settings, then power up again
                    clk_en_sel   =   CLR;
                    iso_en_sel   =   SET;
                    save_sel     =   CLR;
                    restore_sel  =   CLR;
                    sw_en_sel    =   SET;
                    next_state   =   S_SW_ON;
                  end
    endcase
  end

  // -------------------- Datapath (one register per control wire) --------------------
  //Clock_Enable_Logic
  always @(posedge clk) begin
    if(!reset_n)                   clk_en_R <= 1'b1;        // PD_DSP starts ON: clock runs
    else begin
           if(clk_en_sel == CLR)   clk_en_R <= 1'b0;
      else if(clk_en_sel == SET)   clk_en_R <= 1'b1;
      else                         clk_en_R <= clk_en_R;    // hold
    end
  end
  assign pmu__dsp__clk_en = clk_en_R;

  //Isolation_Enable_Logic
  always @(posedge clk) begin
    if(!reset_n)                   iso_en_R <= 1'b0;
    else begin
           if(iso_en_sel == CLR)   iso_en_R <= 1'b0;
      else if(iso_en_sel == SET)   iso_en_R <= 1'b1;
      else                         iso_en_R <= iso_en_R;    // hold
    end
  end
  assign pmu__dsp__iso_en = iso_en_R;

  //Save_Logic
  always @(posedge clk) begin
    if(!reset_n)                   save_R <= 1'b0;
    else begin
           if(save_sel == CLR)     save_R <= 1'b0;
      else if(save_sel == SET)     save_R <= 1'b1;
      else                         save_R <= save_R;        // hold
    end
  end
  assign pmu__dsp__save = save_R;

  //Restore_Logic
  always @(posedge clk) begin
    if(!reset_n)                   restore_R <= 1'b0;
    else begin
           if(restore_sel == CLR)  restore_R <= 1'b0;
      else if(restore_sel == SET)  restore_R <= 1'b1;
      else                         restore_R <= restore_R;  // hold
    end
  end
  assign pmu__dsp__restore = restore_R;

  //Switch_Enable_Logic
  always @(posedge clk) begin
    if(!reset_n)                   sw_en_R <= 1'b1;         // PD_DSP starts ON: switches closed
    else begin
           if(sw_en_sel == CLR)    sw_en_R <= 1'b0;
      else if(sw_en_sel == SET)    sw_en_R <= 1'b1;
      else                         sw_en_R <= sw_en_R;      // hold
    end
  end
  assign pmu__psw__sw_en = sw_en_R;

endmodule
```

> [!CAUTION]
> ❌ **Do not decode a control from the state.** When the state register changes, several bits flip at slightly different times. For a moment the decode logic can see a state that does not exist, and `iso_en` pulses. The receivers can capture a clamped 0 in the middle of normal operation.
> ```verilog
> // isolation on in every state except the three "clock may run" states
> assign pmu__dsp__iso_en = (current_state != S_ON) && (current_state != S_CLK_OFF) &&
>                           (current_state != S_CLK_ON);
> ```

> [!TIP]
> ✅ **One flop per control**, as in `pmu_fsm`. The FSM picks `SET / CLR / HOLD`, and the flop output changes only on the clock edge, cleanly. The cost is one cycle of latency per step, which is nothing next to the microseconds of a switch ramp.

### 5.4 🎬 The real trace

One sleep and wake cycle of `soc_top`. The testbench plays the UPF simulator:
- a 4-cycle switch chain
- X on PD_DSP's flops while its rail is off
- clamps while `iso_en` = 1
- save and restore of the counter

```text
cyc | state     | req | clk_en iso_en save restore sw_en ack | dsp count | top sees | result
 11 | S_ON      | S-  |   1      0     0     0      1    1  |      8    |     8    |    7
 12 | S_CLK_OFF | --  |   1      0     0     0      1    1  |      9    |     9    |    8
 13 | S_ISO_ON  | --  |   0      0     0     0      1    1  |     10    |    10    |    9
 14 | S_SAVE    | --  |   0      1     0     0      1    1  |     10    |     0    |   10
 15 | S_SW_OFF  | --  |   0      1     1     0      1    1  |     10    |     0    |   10
 16 | S_SW_OFF  | --  |   0      1     0     0      0    1  |     10    |     0    |   10
 17 | S_SW_OFF  | --  |   0      1     0     0      0    1  |     10    |     0    |   10
 18 | S_SW_OFF  | --  |   0      1     0     0      0    1  |     10    |     0    |   10
 19 | S_SW_OFF  | --  |   0      1     0     0      0    1  |     10    |     0    |   10
 20 | S_SW_OFF  | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 21 | S_OFF     | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 22 | S_OFF     | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 23 | S_OFF     | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 24 | S_OFF     | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 25 | S_OFF     | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 26 | S_OFF     | -W  |   0      1     0     0      0    0  |      x    |     0    |   10
 27 | S_SW_ON   | --  |   0      1     0     0      0    0  |      x    |     0    |   10
 28 | S_SW_ON   | --  |   0      1     0     0      1    0  |      x    |     0    |   10
 29 | S_SW_ON   | --  |   0      1     0     0      1    0  |      x    |     0    |   10
 30 | S_SW_ON   | --  |   0      1     0     0      1    0  |      x    |     0    |   10
 31 | S_SW_ON   | --  |   0      1     0     0      1    0  |      x    |     0    |   10
 32 | S_SW_ON   | --  |   0      1     0     0      1    1  |      x    |     0    |   10
 33 | S_RESTORE | --  |   0      1     0     0      1    1  |      x    |     0    |   10
 34 | S_ISO_OFF | --  |   0      1     0     1      1    1  |     10    |     0    |   10
 35 | S_CLK_ON  | --  |   0      0     0     0      1    1  |     10    |    10    |   10
 36 | S_ON      | --  |   1      0     0     0      1    1  |     10    |    10    |   10
 37 | S_ON      | --  |   1      0     0     0      1    1  |     11    |    11    |   10
 38 | S_ON      | --  |   1      0     0     0      1    1  |     12    |    12    |   11
```

The same run as waves:

```text
cycle     11  13  15  17  19  21  23  25  27  29  31  33  35  37
clk_en    ¯¯¯¯\_____________________________________________/¯¯¯
iso_en    ______/¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯\_____
save      ________/¯\___________________________________________
restore   ______________________________________________/¯\_____
sw_en     ¯¯¯¯¯¯¯¯¯¯\_______________________/¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯
ack       ¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯\_______________________/¯¯¯¯¯¯¯¯¯¯¯
dsp count 080910101010101010XXXXXXXXXXXXXXXXXXXXXXXXXXXX10101011
```

How to read it:
- **Cycle 13:** the count freezes at 10. The last gated clock edge was at the end of cycle 12.
- **Cycle 14:** `iso_en` = 1. From here, PD_TOP sees 0 instead of the count.
- **Cycle 15:** the `save` pulse copies 10 into the retention latch.
- **Cycle 16:** the switches open. **Cycle 20:** the ack falls and the counter becomes X, but the top **never** sees X.
- **Cycle 26:** wake request. **Cycle 28:** the switches close. **Cycle 32:** ack = 1.
- **Cycle 34:** the `restore` pulse; the count is 10 again.
- **Cycle 35:** the clamps release. **Cycle 36:** the clock runs. **Cycle 37:** the count is 11.

The testbench's self-check, counted over the whole run:

```text
==== summary (USE_ISO=1) ====
save pulses 1, restore pulses 1, saved value 10
rail off while not isolated : 0
top sees X from PD_DSP      : 0
result X cycles             : 0
count moved while clock off : 0
save outside iso/clk-off    : 0
restore outside iso/rail-on : 0
clock on while isolated     : 0
restored value correct      : 1
counting resumed            : 1
```

### 5.5 🔌 UPF

**The UPF has no sequence.** It cannot say "isolate before switching off". It only names the nets: the switch control and ack, the isolation enable, and the save and restore signals ([§2.4](#s2)).

**The order lives in the RTL PMU** (or in firmware that drives the PMU). It is checked by:
- power-aware simulation
- assertions ([§15](#s15))

### 5.6 ❓ Interview questions

**Q5.1 (basic) Give the power-down and power-up sequences.**

<details><summary>Answer</summary>

- **Down:** clock off → isolation on → save → switches off (wait ack = 0).
- **Up:** switches on (wait ack = 1) → restore → isolation off → clock on.

The power-up is the mirror image of the power-down.

</details>

**Q5.2 (basic) Why must isolation be on before the switches open?**

<details><summary>Answer</summary>

The moment the rail starts to fall, the domain's outputs become unknown: logic X, or a mid-rail voltage. Without the clamp already in place, the always-on receivers see that garbage:
- they can capture a wrong value
- they can draw crowbar current

The clamp must be there **before** the first millivolt is lost.

</details>

**Q5.3 (medium) Why are the PMU outputs registered instead of decoded from the state?**

<details><summary>Answer</summary>

A decode of a multi-bit state can **glitch** while the state bits change. These controls go to many cells, and some of them react to any pulse:
- isolation is combinational
- retention save and restore are often level-sensitive
- the switch enables are analog

A glitch can clamp live data, corrupt retained state, or half-power the domain. A flop output changes only once, cleanly, on the clock edge.

</details>

**Q5.4 (medium) Why restore only after ack = 1, and why release isolation only after restore?**

<details><summary>Answer</summary>

- **Restore after ack = 1:** before the supply is good, the flops cannot hold the restored value. The restore would be lost, or would corrupt the latch.
- **Release isolation after restore:** until the restore, the flops hold random power-up values. Releasing earlier lets the receivers see those random values for at least a cycle, for example a false `valid`.

</details>

**Q5.5 (tricky) The wake request arrives while the PMU is in `S_SW_OFF`, waiting for ack = 0. What does this FSM do? What should a better PMU do?**

<details><summary>Answer</summary>

**This FSM:** it looks at `wake_req` only in `S_OFF`.
- If the request is a **level** held by software, the PMU finishes powering down, then powers straight back up.
- If it is a **one-cycle pulse**, it is **lost**, and the block stays off.

**A better PMU:**
1. **Latch** the request, or require a level that is held until the status says ON.
2. Add an **abort path** `S_SW_OFF → S_SW_ON`: close the switches again, wait for the ack, restore, release, run. It must still restore, because the state may already be corrupted by the partial power-down. The save happened earlier, so the retention latches hold the right data.

Careful: a direct `S_SW_OFF → S_SW_ON` jump is only safe if the ack can't be stale. [§17.1](#s17-1) shows the failure and the safer "finish the move, then reverse" version.

</details>

**Q5.6 (tricky) The DSP is a bus master on the interconnect. What must happen before the PMU isolates it?**

<details><summary>Answer</summary>

**Quiesce the bus traffic first.**
1. Stop the DSP from issuing new transactions.
2. Wait until all its outstanding transactions have completed.
3. Make sure nobody else has a pending transaction **to** it.

Otherwise, once the outputs are clamped:
- the interconnect may wait forever for a response that the DSP can never send
- a half-finished burst corrupts memory

This is done with a handshake, for example Arm's Q-channel or P-channel: a request to go idle, then an accept or deny from the block. The PMU's power-down starts only after the accept.

</details>

<br>

---

<a id="s6"></a>

## 6. 🚧 Isolation

> **🏠 House analogy:** When the guest room is dark, whatever comes out of its door is nonsense. A **guard** stands at the door on the **hall side**, because the hall always has light. While the room is off, he holds up a fixed sign ("nobody home" = 0) instead of letting anything through.
> - The guard gets his orders from the house manager (`iso_en`).
> - He must already stand there **before** the lights go out.
> - He leaves only **after** the room is back and tidy.

> **📱 Real chip:** The GPU is power-gated while you read a web page. Its outputs into the interconnect are clamped so that:
> - `valid` / `request` read 0: no fake transactions
> - its active-low interrupt line reads 1: no fake interrupt
> - nothing floats mid-rail into the always-on logic

### 6.1 💡 Concept in brief

When a domain is off, its outputs are **unknown**: logic X, or a floating voltage somewhere between 0 and VDD. This causes two problems:
1. **Wrong values:** the receivers capture garbage, such as a fake `valid` or a fake interrupt.
2. **Crowbar current:** a gate input sitting mid-rail turns on both its PMOS and NMOS, so current flows straight from VDD to ground for as long as the source is off.

An **isolation cell** sits on each output of the switchable domain. It is powered from an **always-on** supply. When `iso_en` = 1 it drives a fixed, known value (the **clamp**) instead of the input.

```text
   clamp 0 (AND type)                 clamp 1 (OR type)                  latch type
   out = data & ~iso_en               out = data | iso_en                out = last value before iso_en

   data ───────┐                      data ───────┐                      data ──►┌───────┐
               AND ──► out                        OR ──► out                     │ latch ├──► out
   iso_en ─o───┘                      iso_en ─────┘                      iso_en ─►│ (hold)│
   (iso_en = 1 → out = 0)             (iso_en = 1 → out = 1)                      └───────┘
```

### 6.2 🔍 In detail

**Choose the clamp value from what "inactive" means for that signal:**

| Signal | Clamp | Why |
|---|:--:|---|
| `valid`, `req`, `irq` (active high), write enable | **0** | "nothing is happening" |
| `reset_n`, `irq_n`, `cs_n` (active low) | **1** | a 0 would reset the always-on logic, or raise a fake interrupt or chip select |
| Data and address buses | 0 (usually) | "don't care" while `valid` = 0, but must not float |
| Status that the always-on side must keep reading | latch | keeps the last value |
| A clock leaving the domain | 0 | no glitches or X on a clock |

**Location: where the cell sits** (`-location`):

| Value | Where | Supply it needs |
|---|---|---|
| `self` | inside the switchable domain, at its output ports | an always-on **secondary** supply routed into the switchable domain |
| `parent` | in the parent domain, right outside the boundary | the parent's own supply (if the parent is always on: free) |
| `fanout` | at every receiver | the receivers' supplies; one cell per sink |

Our chip uses `parent`. PD_TOP is always on, so the cells just use PD_TOP's normal supply: no extra power routing.

**The isolation supply** must be **on whenever the source is off and the receiver is on**. Here that is `SS_AON`.

**The isolation enable must come from the always-on domain** (the PMU). If it came from the switchable domain, it would itself go X at the very moment it is needed.

**Only OFF → ON crossings need isolation:**
- Signals **into** an off domain from an on domain need nothing for correctness. The receiver is unpowered and does not care. (Some flows still clamp them, to avoid sneak current into unpowered gates.)
- Two domains that always switch together need nothing between them.
- The tool uses the **power states** ([§9](#s9)) to find which crossings can be OFF → ON. Options like `-diff_supply_only true`, `-source` and `-sink` narrow a rule.

**Isolation + level shifting:** if the crossing is also low → high voltage, the two are usually done by **one enable level shifter** cell ([§7](#s7)).

**Feedthroughs:** a PD_TOP signal that passes **through** PD_DSP and back to PD_TOP dies when PD_DSP is off. Route it around the domain, or buffer it with **always-on buffers** inside the domain ([§14](#s14)).

### 6.3 🧾 RTL

**RTL not required for the isolation cell.** The UPF asks for it and synthesis inserts it.

What the RTL does: the PMU **drives the enable from a flop** in the always-on domain.

```verilog
  //Isolation_Enable_Logic
  always @(posedge clk) begin
    if(!reset_n)                   iso_en_R <= 1'b0;
    else begin
           if(iso_en_sel == CLR)   iso_en_R <= 1'b0;
      else if(iso_en_sel == SET)   iso_en_R <= 1'b1;
      else                         iso_en_R <= iso_en_R;    // hold
    end
  end
  assign pmu__dsp__iso_en = iso_en_R;
```

To understand what the tool inserts, here is its behaviour as a **model** (never write this in your RTL):

```verilog
// model only: what set_isolation -clamp_value 0 builds on each PD_DSP output
assign count_to_top = dsp__top__count & {8{~pmu__dsp__iso_en}};   // AND type, clamp 0
assign valid_to_top = dsp__top__valid &    ~pmu__dsp__iso_en;
```

> [!CAUTION]
> ❌ **Isolation "written by hand" as plain AND gates in RTL.**
> - The tools do not know these gates must stay powered and must be isolation cells.
> - Synthesis may merge them into other logic.
> - Place-and-route may power them from the wrong supply.
> - CLP still reports the crossing as **unprotected**.

> [!TIP]
> ✅ **`set_isolation` in the UPF + the enable from a PMU flop.** Every tool knows the cell's role and its supply. Simulation models the clamp, and CLP checks it in every power state.

**What happens without isolation: a real experiment.** The same testbench was run with `USE_ISO=0`, as if `set_isolation` had been forgotten:

```text
==== summary (USE_ISO=0) ====
top sees X from PD_DSP      : 14        <-- PD_TOP's inputs were X for 14 cycles
result X cycles             : 0         <-- ...yet the result register never went X!
restored value correct      : 1
counting resumed            : 1
```

The always-on side saw X for 14 cycles, yet `result_R` stayed clean. Why? **X-optimism** in RTL simulation:

```verilog
    else if(dsp__top__valid)   result_R <= dsp__top__count;   // valid = X ...
    else                       result_R <= result_R;          // ... and if(X) takes the ELSE branch
```

`if (X)` is treated as false, so the register simply held its value and the test **passed with a real bug**. In gates or in silicon, a floating `valid` can be read as 1 and capture garbage.

Lessons:
- check for X **on the crossings themselves** (assertions)
- use power-aware simulation with X-propagation checks
- run CLP, which finds the missing isolation statically ([§15](#s15))

### 6.4 🔌 UPF

```tcl
set_isolation iso_dsp_out -domain PD_DSP \
    -applies_to           outputs \
    -clamp_value          0 \
    -isolation_signal     pmu__dsp__iso_en \
    -isolation_sense      high \
    -isolation_supply_set SS_AON \
    -location             parent
```

| Option | Meaning |
|---|---|
| `-domain PD_DSP -applies_to outputs` | every output port of PD_DSP |
| `-clamp_value 0` | AND-type cell (`1` = OR type, `latch` = hold the last value) |
| `-isolation_signal pmu__dsp__iso_en` | the RTL net that drives the enable |
| `-isolation_sense high` | the cell isolates when the enable is 1 |
| `-isolation_supply_set SS_AON` | the cell's supply: always on |
| `-location parent` | the cell sits in PD_TOP, just outside PD_DSP |

**If PD_DSP also had an active-low interrupt output**, a second rule with clamp 1 would cover just that port. The more specific rule (naming the port) wins over the general one:

```tcl
set_isolation iso_dsp_irq -domain PD_DSP \
    -elements             {u_dsp/dsp__top__irq_n} \
    -clamp_value          1 \
    -isolation_signal     pmu__dsp__iso_en \
    -isolation_sense      high \
    -isolation_supply_set SS_AON \
    -location             parent
```

### 6.5 ❓ Interview questions

**Q6.1 (basic) Why do we need isolation cells?**

<details><summary>Answer</summary>

When a domain is off, its outputs are X or float mid-rail. The isolation cell, powered from an always-on supply, forces a known value, so that:
1. the always-on receivers do not capture garbage
2. no receiver input sits mid-rail and draws crowbar current

</details>

**Q6.2 (basic) How do you choose the clamp value?**

<details><summary>Answer</summary>

Use the **inactive** value of the signal's protocol:
- `valid`, `req` and active-high interrupts clamp to **0**
- active-low resets, chip selects and interrupts clamp to **1**
- data buses usually clamp to 0, as "don't care, but not floating"
- latch type when the receiver must keep the last value

A clamp of 0 on an active-low reset would **reset the always-on logic** every time the domain switches off.

</details>

**Q6.3 (medium) Where can the isolation cell be placed, and which supply powers it in each case?**

<details><summary>Answer</summary>

| Location | Where | Supply |
|---|---|---|
| `self` | inside the switchable domain | an always-on **secondary** supply that must be routed into the domain, plus always-on buffering of `iso_en` |
| `parent` | in the receiving (parent) domain | the parent's primary supply if the parent is always on; simple |
| `fanout` | at each sink | each sink's supply; flexible, but more cells |

In all cases the isolation supply must be on whenever the source can be off while the sink is on.

</details>

**Q6.4 (medium) Can the isolation enable come from the switchable domain?**

<details><summary>Answer</summary>

No.
- When that domain turns off, the enable itself becomes X or floats, exactly when isolation is needed.
- The enable must come from an always-on domain (the PMU), and must be routed through always-on buffers if it enters a switchable region.

CLP flags "isolation enable driven from a switchable domain" as an error.

</details>

**Q6.5 (tricky) You forgot `set_isolation`, yet your RTL simulation passes. How is that possible, and how do you catch it?**

<details><summary>Answer</summary>

There are two reasons:
1. **Without UPF, nothing is ever corrupted.** A plain RTL simulator does not know the domain is off, so its outputs keep their last values.
2. **Even with corruption, RTL X-optimism hides it.** `if (valid)` with `valid` = X takes the else branch, so the receiving register holds its old value. The experiment in §6.3 shows it: the top saw X for 14 cycles, but `result` never went X.

To catch it:
- run power-aware simulation (the UPF corrupts the domain)
- add assertions that the always-on side never sees X, for example `!$isunknown(dsp__top__valid)` while the receiver is on
- enable X-propagation modes in the simulator
- run **CLP**, which reports the unprotected crossing statically, without any test

</details>

**Q6.6 (tricky) PD_DSP sends a reset to an always-on block, and a clock out to a debug block. What clamp values do you choose?**

<details><summary>Answer</summary>

- **Reset (active low, `rst_n`): clamp 1** (deasserted). Clamp 0 would reset the always-on block every time PD_DSP powers down.
- **Clock: clamp 0.** It is held low with no glitch.

Also make sure the isolation enable switches while the clock is low or stopped, so the clamp does not cut a clock pulse short. The power-down sequence stops the clock first, which guarantees this.

</details>

<br>

---

<a id="s7"></a>

## 7. 🔊 Level shifters and multi-voltage

> **🏠 House analogy:** The guest room people **whisper** (0.8 V); the hall people talk at **normal volume** (1.0 V).
> - A whisper going into the hall is too quiet to be heard clearly, so you need a **loudspeaker** at the door: a low-to-high level shifter.
> - Normal voice going into the guest room is loud enough, but too loud for comfort, so you may add a small **volume knob**: a high-to-low shifter.
> - If the guest room can also go **dark**, the loudspeaker must also play "nobody home" when it is off. That is a guard and a loudspeaker in one box: an **enable level shifter**.

> **📱 Real chip:**
> - The CPU cluster runs from 0.6 V to 1.0 V (DVFS), while the interconnect sits at a fixed 0.75 V. Sometimes the CPU is lower, sometimes higher, so the shifters must work **both ways**.
> - The I/O pads run at 1.8 V and need shifters from the core voltage.
> - A small always-on island often runs at the lowest voltage, to save leakage.

### 7.1 💡 Concept in brief

**Low → high** (0.8 V → 1.0 V) **needs a level shifter.**
- A 0.8 V "1" does not fully turn off the PMOS of a 1.0 V gate (its gate-source voltage is only 0.2 V below its source).
- The result is static current, slow edges, and possibly a wrong value.

**High → low** (1.0 V → 0.8 V) usually works logically. Many flows still insert a simple shifter, or a buffer powered by the low supply, for reliability and clean edges. Others skip it below a threshold.

| Shifter | Supplies it needs | Typical location |
|---|---|---|
| Low → high (LH) | **both**: the input (low) supply and the output (high) supply | the receiving (high) side |
| High → low (HL) | usually only the output (low) supply | the receiving (low) side |
| Enable LS (ELS) | both, plus an enable that clamps the output when the input side is off | the receiving side |

```text
  PD_DSP (0.8 V, switchable)              PD_TOP (1.0 V, always on)

  count_R ── dsp__top__count ──┤ ELS ├──── count_to_top ──► result_R
                                 │  │
                       VDDL_SW ──┘  └── VDD, iso_en (clamp when PD_DSP is off)
```

### 7.2 🔍 In detail

- **Multi-voltage (MSV)** = different domains on different **fixed** voltages: slow blocks low, fast blocks high. **DVFS** = a domain's voltage **changes** at run time ([§13](#s13)).
- **The `-rule` value:**
  - `low_to_high`, `high_to_low`
  - `both`: when the relation can flip, for example a DVFS domain at 0.7–1.0 V talking to a fixed 0.9 V domain
- **`-threshold`:** ignore differences smaller than this. CLP has a similar option, so that tiny differences are not flagged.
- **The library decides what is possible.** Shifter cells are characterized for **input and output voltage ranges**.
  - If no cell covers a crossing (for example 0.6 → 1.3 V when the cells cover 0.8–1.2 V), insertion is **skipped with a warning**.
  - That warning must be fixed, never ignored.
- **Placement:** close to the domain boundary, with both supplies available. The LH cell's input-side supply arrives on a **secondary power pin**.
- **Timing:** a shifter adds delay, and that delay changes with both voltages. Sign off every voltage combination.
- **Isolation + shifting on the same wire:**
  - With **separate** cells, the isolation must be powered by a supply that is on while the source is off.
    - Either clamp **after** the shifter, on the high side.
    - Or clamp **before** it, powered from an always-on **low** supply (and then the shifter's input supply must also be that always-on supply).
  - A plain LH shifter whose input supply is off has a floating internal node, and can draw crowbar current.
  - The clean answer is an **ELS**. The UPF asks for both strategies, and `use_interface_cell` can name the combined cell.

### 7.3 🧾 RTL

**RTL not required.** Nothing in the RTL changes for level shifting: `dsp__top__count` is just a port.

What RTL can do to help: keep domain crossings **simple, registered ports**.
- no combinational paths that cross a boundary several times
- no logic split across two domains

Every crossing costs a shifter, and every shifter costs delay.

### 7.4 🔌 UPF

```tcl
set_level_shifter ls_dsp_out -domain PD_DSP -applies_to outputs -rule low_to_high -location parent
set_level_shifter ls_dsp_in  -domain PD_DSP -applies_to inputs  -rule high_to_low -location self
```

Optional: ask for **one** combined cell for the isolation + LS on the outputs (the cell name is an example):

```tcl
use_interface_cell els_dsp_out -domain PD_DSP \
    -strategy  {iso_dsp_out ls_dsp_out} \
    -lib_cells {ELS_LH_AND_X1}
```

If PD_TOP ran at 0.9 V and PD_DSP moved between 0.8 and 1.0 V with DVFS, the outputs would need `-rule both`:

```tcl
set_level_shifter ls_dsp_out -domain PD_DSP -applies_to outputs -rule both -location parent
```

### 7.5 ❓ Interview questions

**Q7.1 (basic) Why is a level shifter needed from 0.8 V to 1.0 V?**

<details><summary>Answer</summary>

A 0.8 V "high" at a 1.0 V gate leaves the PMOS slightly on, because its gate is only 0.2 V below its source. The result:
- static current from VDD to ground
- slow and weak edges
- with bigger differences, a wrong logic value

The shifter regenerates a full 1.0 V swing.

</details>

**Q7.2 (basic) Is a high-to-low shifter always needed?**

<details><summary>Answer</summary>

Not functionally. A 1.0 V input to a 0.8 V gate still switches it correctly. Many flows insert a simple HL cell (a buffer powered by the low supply) anyway, for:
- reliability (oxide stress)
- clean edges
- a defined place to cut timing

Others skip it below a threshold (`-threshold`, or the CLP equivalent). Follow the library and the methodology.

</details>

**Q7.3 (medium) What supplies does a low-to-high shifter need, and where do you place it?**

<details><summary>Answer</summary>

**Both.**
- The **input** (low) supply drives its input stage.
- The **output** (high) supply drives its output stage.

It is usually placed in the **receiving (high)** domain, close to the boundary. The low supply comes in on a secondary power pin. If the low domain can switch off, use an **enable level shifter** so the output is clamped when the input side is off.

</details>

**Q7.4 (medium) The crossing is both OFF → ON and low → high. With separate isolation and LS cells, in which order and on which supplies?**

<details><summary>Answer</summary>

The isolation cell must be powered by a supply that is on while the source is off:
- **Option 1: LS first, then isolation on the high side** (powered by VDD).
  - Works logically.
  - But the LS's input stage is unpowered while the source is off, and its internal node can float and draw current.
- **Option 2: isolation first, on the low side.**
  - It must be powered from an **always-on low** supply (here `VDDL`, not `VDDL_SW`), and the LS's input supply must be that always-on supply too.
- **Best: one ELS cell.** It clamps and shifts, and is designed for its input supply being off. In UPF, give both strategies and let the tool combine them, or use `use_interface_cell`.

</details>

**Q7.5 (tricky) A DVFS CPU runs at 0.6–1.0 V and talks to a fixed 0.8 V interconnect. What changes in the UPF and in sign-off?**

<details><summary>Answer</summary>

**UPF:**
- The shifters must use `-rule both`, because the CPU is sometimes below and sometimes above 0.8 V.
- The chosen cell must cover the whole input range (0.6–1.0 V) and output 0.8 V.
- The power states must list every CPU voltage, so the tools know all the combinations.

**Sign-off:**
- timing at each operating point, including the shifter's delay at each voltage pair
- hold at the fastest corner
- the crossing between the domains is usually **asynchronous** (different, changing clocks), so it needs CDC synchronizers too

</details>

<br>

---

<a id="s8"></a>

## 8. 💾 Retention

> **🏠 House analogy:** Before the guest room goes dark, you copy the **whiteboard** into a **notebook** kept in a small **battery-powered box** in the room. When the lights come back, you copy the notebook back onto the whiteboard and carry on where you stopped, instead of starting the day again.
> - The box is small, so you copy only the **important** lines, not every scribble.

> **📱 Real chip:**
> - A modem or sensor hub keeps its timers and control state in **retention flops** while it sleeps between radio slots, so it can wake in microseconds.
> - A CPU core often does the opposite. Software saves its registers to always-on memory before power-collapse and restores them after. That is slower, but needs no special flops.
> - **Memories** have their own retention mode: the array is kept at a low voltage and the periphery is switched off.

### 8.1 💡 Concept in brief

A **retention flop** is a normal flop plus a small **always-on storage latch** (the "balloon" latch), powered by the **unswitched** supply.
- `save` copies the flop's value into the latch before power-off.
- `restore` copies it back after power-on.

```text
                 ┌──────────────────────────────────────┐
   D ──────────► │  master ──► slave ──────────────────►├──► Q       (on VDDL_SW: lost when off)
   CK ─────────► │                ▲   │                 │
                 │       restore  │   │ save            │
                 │                │   ▼                 │
                 │        ┌───────┴──────────┐          │
                 │        │  balloon latch   │          │           (on VDDL: always on)
                 │        └──────────────────┘          │
                 └──────────────────────────────────────┘
       save, restore: from the PMU (always on)     supplies: VDDL_SW (main), VDDL (balloon)
```

### 8.2 🔍 In detail

**Two common cell styles:**

| Style | Controls | How it works |
|---|---|---|
| Balloon latch, two pins | `SAVE`, `RESTORE` | separate save and restore pulses, as in our PMU |
| Single pin (live slave) | one `RET` / `NRETAIN` pin | the slave latch is on the always-on supply. Entering retention keeps the value, leaving it releases the value. |

**The retention supply** is the always-on version of the domain's supply. Here that is `SS_LAON` = `VDDL`, the input side of the switch.

**What must be true at save and at restore:**

| At save | At restore |
|---|---|
| clock **stopped** (usually parked **low**) | clock **still stopped** |
| power **on** | power **good** (ack = 1) |
| outputs isolated | outputs still isolated |
| | the reset of retained flops **not** active (or it would wipe the restored value) |

An AND-type ICG parks the gated clock **low**. That is exactly what most retention cells require.

**What to retain** (it costs area, leakage and always-on routing):
- ✅ **Retain:** configuration registers, FSM states, counters and timers, anything software cannot easily rebuild.
- ❌ **Don't retain:** pipelines, FIFOs and data buffers. Flush or drain them before power-off, and reset them after.

**Partial retention:**
- `-elements {...}` retains only the listed registers.
- The non-retained flops come up **random**. The PMU must hold a **domain reset** during power-up and release it after the restore.
- That reset must not hit the retained flops after the restore.

**Synthesis does the mapping.** You write a plain flop. Synthesis replaces it with a retention flop from the library, because the UPF says so.
- If a register uses a feature the retention library lacks (for example an asynchronous set), it may not map.
- Check the report, and CLP.

**Alternatives to retention flops:**
- software save and restore to always-on RAM: slow, cheap in area
- no retention: re-initialize from reset, then reprogram from software

### 8.3 🧾 RTL

**RTL not required for the retention flop.** You write ordinary flops, like `count_R` in `dsp_blk`, and the UPF turns them into retention flops.

What the RTL does: the PMU makes one-cycle **save** and **restore** pulses from flops, at the right moments of the sequence.

```verilog
  //Save_Logic
  always @(posedge clk) begin
    if(!reset_n)                   save_R <= 1'b0;
    else begin
           if(save_sel == CLR)     save_R <= 1'b0;
      else if(save_sel == SET)     save_R <= 1'b1;        // SET only in S_SAVE -> one-cycle pulse
      else                         save_R <= save_R;      // hold
    end
  end
  assign pmu__dsp__save = save_R;
```

`Restore_Logic` is the same, with `restore_sel` = SET only in `S_RESTORE`.

How the testbench stands in for the retention latches in plain RTL simulation (what `set_retention` does in power-aware simulation):

```verilog
  // ---- retention latches (what set_retention adds)
  reg [7:0] shadow_count; reg shadow_valid;
  always @(posedge dut.pmu__dsp__save)    begin shadow_count = dut.u_dsp.count_R; shadow_valid = dut.u_dsp.valid_R; end
  always @(posedge dut.pmu__dsp__restore) begin dut.u_dsp.count_R = shadow_count; dut.u_dsp.valid_R = shadow_valid; end
```

The result in the trace of [§5.4](#s5): saved 10 in cycle 15, restored 10 in cycle 34, counted 11 in cycle 37.

### 8.4 🔌 UPF

```tcl
set_retention ret_dsp -domain PD_DSP \
    -retention_supply_set SS_LAON \
    -save_signal          {pmu__dsp__save    high} \
    -restore_signal       {pmu__dsp__restore high}
```

Partial retention: keep only the counter, and pick the library cell (the cell name is an example):

```tcl
set_retention ret_dsp_cnt -domain PD_DSP \
    -elements             {u_dsp/count_R} \
    -retention_supply_set SS_LAON \
    -save_signal          {pmu__dsp__save    high} \
    -restore_signal       {pmu__dsp__restore high}

map_retention_cell ret_dsp_cnt -domain PD_DSP -lib_cells {RDFF_X1}
```

| Option | Meaning |
|---|---|
| `-retention_supply_set SS_LAON` | the always-on supply of the balloon latch |
| `-save_signal {net high}` | the RTL net and its active level for save |
| `-restore_signal {net high}` | the same for restore |
| `-elements` | only these registers are retained (default: all in the domain) |
| `map_retention_cell` | which library retention flop to use |

Power-aware simulation uses these options to:
- copy the value on save
- corrupt the non-retained flops while off
- copy back on restore

### 8.5 ❓ Interview questions

**Q8.1 (basic) What is a retention flop, and why use one?**

<details><summary>Answer</summary>

A flop with an extra always-on latch. Before power-off, `save` copies its value into the latch. After power-on, `restore` copies it back.

It lets the block resume quickly from where it stopped, without software re-initialization. That is microseconds instead of a long reboot and reprogramming.

</details>

**Q8.2 (basic) Which supply powers the retention latch?**

<details><summary>Answer</summary>

An **always-on** supply, usually the unswitched version of the domain's own supply. Here that is `VDDL` (`SS_LAON`), the input side of the switch, while the rest of the flop is on `VDDL_SW`.

It must be at a voltage the latch can hold data at. Sometimes this is lower than the normal supply, which saves even more.

</details>

**Q8.3 (medium) Why not retain every flop?**

<details><summary>Answer</summary>

Retention flops are bigger, the balloon latches leak all the time, and they need always-on supply routing and always-on control buffers.

Pipelines, FIFOs and datapath registers can be **flushed** before power-off and **reset** after, so retaining them is waste. Retain only the architectural state: configuration, FSM states, timers.

</details>

**Q8.4 (medium) What conditions must hold when `save` and `restore` are pulsed?**

<details><summary>Answer</summary>

**At save:**
- the clock is stopped, usually parked low
- the power is on
- the state is stable (clock stopped, inputs quiet)

**At restore:**
- the supply is good (ack = 1)
- the clock is still stopped
- the reset of the retained flops is not active

In both cases the outputs are still isolated. The PMU sequence guarantees all of this, and assertions check it ([§15](#s15)).

</details>

**Q8.5 (tricky) After wake-up the block works, but one configuration register comes back as 0. List the possible causes.**

<details><summary>Answer</summary>

1. That register is **not retained**: it is missing from `-elements`, so it was reset at power-up.
2. A **domain reset** was released **after** the restore, or was still active during it, and wiped the restored value.
3. The **restore came too early**: the ack arrived before the rail was really stable, or the restore pulse was too short for the cell.
4. The **clock was running** during save or restore, so a clock edge overwrote the value.
5. Synthesis **did not map** that flop to a retention cell (an unsupported feature, or it became a latch). Check the synthesis report and the CLP retention checks.
6. The register is in **another domain** than you think, and no retention rule covers it.

</details>

<br>

---

<a id="s9"></a>

## 9. 📋 Power states and the PST

> **🏠 House analogy:** The house has a **rulebook** that lists every allowed combination of lights:
> - "hall on + guest room on": allowed
> - "hall on + guest room off": allowed
> - "hall off + guest room on": **never** (the manager sits in the hall)
>
> The electrician reads the rulebook to know where guards and loudspeakers are needed. The inspector reads it to check every allowed combination.

> **📱 Real chip:** A phone SoC has a handful of system modes, such as ACTIVE, IDLE, SUSPEND and OFF. Each one fixes which rails are on and at what voltage. That table drives:
> - where isolation and level shifters go
> - which corners are signed off
> - which transitions the power controller is allowed to make

### 9.1 💡 Concept in brief

**Power states** list the **legal combinations** of supply states (on or off, and the voltage). The tools use them to decide:
- where **isolation** is needed: a crossing whose source can be OFF while its sink is ON in **some** legal state
- where **level shifters** are needed: different voltages in some state
- what to **check**: CLP checks every crossing in every legal state, and simulation flags illegal states

| State | `VDD` | `VDDL` | `VDDL_SW` | PD_TOP | PD_DSP |
|---|:--:|:--:|:--:|:--:|:--:|
| `ALL_ON` | 1.0 V | 0.8 V | 0.8 V | ON | RUN |
| `DSP_OFF` | 1.0 V | 0.8 V | **OFF** | ON | SLEEP (state retained) |
| *(illegal)* | OFF | any | ON | — | — |

The PMU's stable states map onto these: `S_ON` ↔ `ALL_ON`, `S_OFF` ↔ `DSP_OFF`. The other PMU states are the transitions between them.

### 9.2 🔍 In detail

**Two ways to write power states:**

| | Legacy PST (UPF 1.0) | `add_power_state` (UPF 2.x) |
|---|---|---|
| Describes | a flat table of **supply port/net states** | states of **supply sets, domains** (and groups, instances) |
| Commands | `add_port_state`, `create_pst`, `add_pst_state` | `add_power_state` (with `-supply_expr`, `-logic_expr`, `-simstate`) |
| Hierarchy | flat | hierarchical; IP states can be refined later with `-update` |
| Simulation | voltage only | adds **simstate**: how logic behaves in that state |

Most tools read both. Use **one** style in a design.

**Simstates** tell the simulator how logic behaves in a supply state:

| Simstate | Logic behaviour |
|---|---|
| `NORMAL` | works normally |
| `CORRUPT` | all outputs and registers go to X |
| `CORRUPT_ON_ACTIVITY` | holds while inputs are quiet; corrupts on any input change |
| `CORRUPT_STATE_ON_CHANGE` | logic works, but a register is corrupted when its value would change (models a supply too low to write reliably) |
| `CORRUPT_STATE_ON_ACTIVITY` | logic works, but a register is corrupted on any activity at its inputs |
| `NOT_NORMAL` | a degraded state; treated like `CORRUPT` unless the tool is told otherwise |

**State transitions:** newer UPF can also mark which transitions between states are legal (`add_state_transition`) and group states. The simulator can then flag a sequence that jumps illegally.

**Why states matter for structure:**
- If no legal state has PD_DSP off while PD_TOP is on, no isolation is needed.
- If both always run at the same voltage, no shifter is needed.
- Missing or wrong states cause **missing cells** (a silicon bug) or **extra cells** (area and delay).

### 9.3 🧾 RTL

**RTL not required.** Power states are pure intent.

RTL connection: the PMU's FSM is what actually **moves** the chip between these states. Each stable PMU state must match a legal power state, and the transitions must follow the sequence of [§5](#s5).

### 9.4 🔌 UPF

**UPF 2.x style** (used in the full file):

```tcl
add_power_state SS_AON \
    -state {ON  -supply_expr {power == `{FULL_ON, 1.0} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}
add_power_state SS_LAON \
    -state {ON  -supply_expr {power == `{FULL_ON, 0.8} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}
add_power_state SS_DSP \
    -state {ON  -supply_expr {power == `{FULL_ON, 0.8} && ground == `{FULL_ON, 0.0}} -simstate NORMAL} \
    -state {OFF -supply_expr {power == `{OFF}}                                     -simstate CORRUPT}

add_power_state PD_DSP -domain \
    -state {RUN   -logic_expr {SS_DSP == ON}} \
    -state {SLEEP -logic_expr {SS_DSP == OFF}}

add_power_state PD_TOP -domain \
    -state {ALL_ON  -logic_expr {SS_AON == ON && SS_LAON == ON && PD_DSP == RUN}} \
    -state {DSP_OFF -logic_expr {SS_AON == ON && SS_LAON == ON && PD_DSP == SLEEP}}
```

**Legacy PST style** (the same information; do not mix it with the style above in one design):

```tcl
add_port_state VDD         -state {HV 1.0}
add_port_state VDDL        -state {LV 0.8}
add_port_state SW_DSP/vout -state {LV 0.8} -state {OFF off}

create_pst soc_pst -supplies {VDD VDDL VDDL_SW}
add_pst_state ALL_ON  -pst soc_pst -state {HV LV LV}
add_pst_state DSP_OFF -pst soc_pst -state {HV LV OFF}
```

### 9.5 ❓ Interview questions

**Q9.1 (basic) What is a power state table, and why is it needed?**

<details><summary>Answer</summary>

It is the list of **legal combinations** of supply states and voltages. The tools need it to know:
- which crossings can be OFF → ON (isolation)
- which have different voltages (level shifters)
- which states to check (CLP) and to flag as illegal (simulation)

Without it, a tool must assume the worst case or cannot decide.

</details>

**Q9.2 (basic) What does `-simstate CORRUPT` do in simulation?**

<details><summary>Answer</summary>

While the supply set is in that state, the simulator drives every register and logic output of the domain to **X**, as if the power were off. When the state returns to NORMAL, the logic works again. The registers stay X until they are written, reset or restored from retention.

</details>

**Q9.3 (medium) How does a tool decide whether a crossing needs isolation?**

<details><summary>Answer</summary>

It looks at every **legal** power state. If there is at least one state where the **driver's supply is OFF** and the **receiver's supply is ON**, the crossing needs isolation.

If no such state exists (they always switch together, or the driver is always on), it does not. CLP reports both a missing isolation and a redundant one.

</details>

**Q9.4 (medium) `add_power_state` vs the PST: what is the difference?**

<details><summary>Answer</summary>

**PST** (UPF 1.0): a flat table of supply **port** states and voltages.

**`add_power_state`** (UPF 2.x):
- defines states on **supply sets and domains**, with logic and supply expressions
- has **simstates** that tell simulation how logic behaves
- can be refined hierarchically (`-update`), so an IP defines its states and the SoC combines them
- can mark states legal or illegal

Both describe the same thing: the legal power configurations.

</details>

**Q9.5 (tricky) Marketing adds a low-power mode where PD_TOP drops to 0.8 V while PD_DSP is off. What changes?**

<details><summary>Answer</summary>

**UPF:** a new supply state for `VDD` (0.8 V), a new system state, and every PD_TOP cell must work at 0.8 V.

**Level shifters:**
- In that mode PD_TOP (0.8 V) and PD_DSP's always-on parts (0.8 V) are equal.
- The existing LH shifters must also work for 0.8 → 0.8 V, so check their characterized ranges.
- Any crossing from PD_TOP into other 1.0 V domains now becomes low → high and may need new shifters.

**Implementation:**
- a new sign-off corner (PD_TOP timing at 0.8 V)
- isolation cells powered by `SS_AON` must work at 0.8 V
- the PMU may now run slower

**RTL:** a DVFS-like sequence for `VDD` (frequency down before voltage down), and the PMU must not touch PD_DSP while `VDD` is moving.

</details>

<br>

---

<a id="s10"></a>

## 10. ⏸️ Clock gating

> **🏠 House analogy:** Each room has a **metronome**, and the workers take one step per tick. If a room has no work, stop its metronome: nobody moves and no energy is spent on steps. The lights stay on (the room still leaks), and everyone stays exactly where they were (the state is kept).
> - The rule for the stop button: **press it only between ticks**, while the arm is on the low side.
> - Then you never cut a tick in half.

> **📱 Real chip:**
> - A UART or I2C controller with nothing to send has its clock gated in hardware.
> - A CPU gates the clocks of execution units that have no instruction this cycle.
> - Synthesis inserts **thousands** of clock gates automatically, one per group of flops that share an enable.
> - The power controller gates a whole block's clock as **step 1** of power-down.

### 10.1 💡 Concept in brief

**Clock gating** stops the clock of flops that do not need to change. Their clock pins and internal nodes stop toggling (α → 0), and so does the clock tree **below** the gate. The state is kept, and **leakage is not reduced**.

The safe way is the **ICG cell** (integrated clock gate). It is a **latch** that is transparent while `clk` is low, followed by an **AND** gate.
- The enable is sampled while `clk` is low, and frozen while `clk` is high.
- So a change of `en` can never cut a high pulse short.

```text
               ┌──────────────┐
   en ───┐     │    latch     │ en_latch
         OR ──►│ D          Q ├─────────┐
   se ───┘     │   open when  │         AND ───► gclk
               │   clk = 0    │   clk ──┘
   clk ──────o►│ G            │
               └──────────────┘
```

### 10.2 🔍 In detail

**Why not a plain AND gate?**

If `en` changes while `clk` is high, `clk & en` produces a **shortened pulse** (a runt or glitch). A runt can:
- clock some flops and not others
- violate their minimum pulse width
- cause metastability

Measured in the simulation of this guide. `en` changes four times: twice while `clk` is high (7.5 and 47.5 ns), twice while it is low:

```text
t (ns)    0       10      20      30      40      50      60      70
clk       ____/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯
en        ______/¯¯¯¯¯¯¯¯¯¯¯\_______/¯¯¯¯¯¯¯¯¯¯¯\_________________________
latch Q   ________/¯¯¯¯¯¯¯¯¯\_______/¯¯¯¯¯¯¯¯¯¯¯¯¯\_______________________
clk & en  ______/¯\___/¯¯¯\___________/¯¯¯\___/¯\_________________________
ICG gclk  ____________/¯¯¯\___________/¯¯¯\___/¯¯¯\_______________________
```

```text
==== summary ====
AND gate : 4 rising edges, 2 short pulses (glitch / runt)
ICG      : 3 rising edges, 0 short pulses
```

- **At 7.5 ns** `en` rises while `clk` is high. The AND gate sends a half pulse. The ICG waits for the next full pulse.
- **At 47.5 ns** `en` falls while `clk` is high. The AND gate cuts the pulse short. The ICG finishes the full pulse, because its latch is closed.

**The clock-gating timing check.** The ICG latch closes when `clk` rises, so `en` must be stable **before** that edge: a setup check, plus a hold check after the edge. This check is often **critical**:

```text
   launch flop                                     ICG (near the ROOT of the clock tree)
   ┌────┐      enable logic                        ┌────────────┐
   │ FF ├──────────────────────────────── en ─────►│ latch + AND├──► gclk ──► many flops
   └─▲──┘                                          └─────▲──────┘
     │ clk arrives LATE (deep in the tree)               │ clk arrives EARLY
```

- The flop that launches `en` sits deep in the tree, so its clock arrives **late**.
- The ICG sits near the root, so its clock arrives **early**.
- So the enable path gets **less than a full cycle**.
- Fixes: compute `en` one cycle earlier, simplify the enable logic, or move the ICG closer to the leaves.

**Auto clock gating by synthesis.**
- Write a register with an enable and a **hold** branch: `if (en) q <= d; else q <= q;`.
- Synthesis replaces the hold mux with an ICG that feeds those flops.
- It gates only **banks of at least N bits** (often 3–4). For one flop, the ICG costs more than it saves.
- Tool switches:
  - Genus: `set_db lp_insert_clock_gating true` (set before elaborate)
  - Design Compiler: `compile_ultra -gate_clock`

**Test (`se`).**
- In scan shift, every flop must get the clock, whatever the functional enable is.
- So the scan enable is **ORed** into the enable **before the latch**.
- Without it, scan chains break wherever `en` = 0.

**Gate as high in the tree as you can.** One ICG at the root of a block stops the whole subtree. That saves far more than many ICGs at the leaves, but its enable must be known earlier.

**Negative-edge flops** use the **OR type**: the latch is transparent while `clk` is high, and the gated clock parks **high**.

**The AND-type ICG parks `gclk` low.** That is exactly what retention cells want during save and restore ([§8](#s8)).

### 10.3 🧾 RTL

**The ICG model.** In a real chip, you instantiate the library ICG. This is its behaviour:

```verilog
// ============================================================
// icg_cell : integrated clock gate (latch + AND)
//   The latch is open only while clk is LOW, so en may change at any
//   time without cutting a high pulse short (no glitch on gclk).
//   In a real chip you instantiate the library ICG; this is its model.
// ============================================================
module icg_cell(
  input  wire clk                          ,
  input  wire en                           ,   // functional enable (from the PMU or from RTL logic)
  input  wire se                           ,   // scan enable: clock always runs in test mode
  output wire gclk
);
  reg en_latch_R;

  // latch: transparent while clk = 0, closed while clk = 1
  always @(*) begin
    if (!clk) en_latch_R <= en | se;
  end

  assign gclk = clk & en_latch_R;

endmodule
```

**Block-level gating (manual)**, as in `soc_top`: the PMU's `clk_en` drives the ICG in the always-on domain.

```verilog
  icg_cell u_dsp_icg(
    .clk                 (clk                ),
    .en                  (pmu__dsp__clk_en   ),
    .se                  (1'b0               ),   // tie to the scan-enable in a real chip
    .gclk                (dsp_gclk           )
  );
```

**Fine-grain gating (automatic)**: just write the hold branch, and synthesis does the rest.

```verilog
  //Count_Logic   (the hold branch lets synthesis put an ICG on count_R)
  always @(posedge clk) begin
    if(!reset_n)                  count_R <= 8'd0;
    else if(top__dsp__count_en)   count_R <= count_R + 8'd1;
    else                          count_R <= count_R;       // hold -> clock gate
  end
```

> [!CAUTION]
> ❌ **Gating with a plain AND (or OR) gate in RTL.** It glitches whenever `en` changes while `clk` is high: 2 runt pulses in the simulation above. Timing tools also cannot check it as a clock gate.
> ```verilog
> assign gclk = clk & en;
> ```

> [!TIP]
> ✅ **Instantiate the library ICG** (or let synthesis insert it). The latch freezes `en` during the high phase: 0 runt pulses. The tools recognise the cell and run the clock-gating setup and hold checks on its enable.

### 10.4 🔌 UPF

**No UPF.** Clock gating is not power intent. UPF has no command for it.

The one power-intent rule: **the ICG that feeds a switchable domain must sit in the always-on domain** (`u_dsp_icg` is in PD_TOP). Its latch must keep `en` = 0 through the whole power-down and power-up.

> [!NOTE]
> ➡️ **Go deeper:** the same "change the enable only while the clock is low" idea builds the glitch-free clock mux ([§17.3](#s17-3)). [§17.5](#s17-5) compares a divided clock with an ICG enabled every other cycle ([§17.4](#s17-4)).

### 10.5 ❓ Interview questions

**Q10.1 (basic) Why can't you gate a clock with a plain AND gate?**

<details><summary>Answer</summary>

If `en` changes while `clk` is high, the AND output becomes a shortened pulse, a glitch. Some flops may capture and some not. The pulse may violate minimum pulse width or cause metastability. The simulation above shows 2 runt pulses for the AND gate and 0 for the ICG.

</details>

**Q10.2 (basic) Draw an ICG and explain how it prevents glitches.**

<details><summary>Answer</summary>

A latch, transparent while `clk` is low, then an AND gate with `clk`.
- While `clk` is low, the AND output is 0 whatever the latch passes.
- While `clk` is high, the latch is **closed**, so the AND sees a constant enable.

The gated clock is therefore either a full pulse or nothing. Scan enable is ORed into the latch input.

</details>

**Q10.3 (medium) What is the clock-gating setup check, and why is it often critical?**

<details><summary>Answer</summary>

The enable must arrive at the ICG before the clock edge that closes its latch (the rising edge, for an AND-type ICG). That is a setup check, and there is a matching hold check.

It is often critical because the ICG sits **early** in the clock tree (its clock arrives early), while the flops that compute the enable sit **late** (their clock arrives late). So the enable path gets less than a full cycle.

Fixes:
- generate the enable a cycle earlier, or from flops close to the ICG
- simplify the enable logic
- move the ICG further down the tree

</details>

**Q10.4 (medium) How does synthesis insert clock gating, and why is there a minimum bank width?**

<details><summary>Answer</summary>

**How:** it finds registers whose next value is "hold" under some condition (`if (en) q <= d; else q <= q;`). It removes the feedback mux and drives those flops from an ICG with that enable. A gated register also loses its mux, which saves area.

**Minimum width:** an ICG has its own area, power and clock load. For one or two flops it costs more than it saves, so tools gate only banks above a set width (often 3–4 bits).

</details>

**Q10.5 (tricky) What is the ICG's test-enable pin for? What happens in scan without it?**

<details><summary>Answer</summary>

**Purpose:** in scan shift, the chain must be clocked on every cycle, whatever the functional enables are. Those enables are random or 0 during shift. The test enable is ORed into the latch input and forces the clock on.

**Without it:**
- every flop behind a disabled ICG would not shift, and the scan chains would break
- or it needs a test-only bypass mux on the clock, which is worse for timing

</details>

**Q10.6 (tricky) The block uses negative-edge flops. What clock gate do you use, and where does the gated clock park?**

<details><summary>Answer</summary>

An **OR-type** ICG: the latch is transparent while `clk` is **high**, and the gate is `clk | ~en_latch`.
- When disabled, the gated clock parks **high**.
- The active (falling) edges disappear cleanly.

The enable is then sampled during the high phase and frozen during the low phase, the mirror image of the AND type.

</details>

<br>

---

<a id="s11"></a>

## 11. 🔄 Dynamic power, switching activity and operand isolation

> **🏠 House analogy:** Every press of a button costs a little energy. A **calculator** in the guest room keeps getting its buttons pressed by people walking past, but nobody reads the screen most of the time. That energy is wasted.
> - **Operand isolation** = put a cover over the buttons and lift it only when someone actually needs an answer.
> - **Switching activity** = a count of how many times each button was pressed in a day.

> **📱 Real chip:**
> - A DSP's multipliers keep crunching while the filter is in **bypass** mode and nobody uses the result.
> - Power engineers run real use cases (video playback, a phone call) on the RTL and dump the activity.
> - RTL power tools then show which blocks toggle **without doing useful work**. Designers fix those hot spots in RTL.

### 11.1 💡 Concept in brief

Dynamic power follows **activity**: P = α·C·V²·f, summed over every node. **α (alpha)** is the probability that a node switches 0 → 1 in a cycle:
- the clock has α = 1
- a data bit that changes every other cycle has α ≈ 0.25

**Where α comes from:**
- **vector-based:** simulate real workloads, then feed the activity to a power tool
- **vectorless:** assume a default toggle rate, for early estimates

**Useless toggling** is the target: logic that switches but whose result is not used.

| Technique | What it stops |
|---|---|
| **Clock gating** ([§10](#s10)) | flops and clock tree when the register holds |
| **Operand isolation** | a big combinational unit (multiplier, adder tree) toggling while its result is unused |
| **Memory access reduction** | reads and writes that are not needed (gate the chip select, reuse the last read) |
| **Low-toggle encoding** | Gray code for counters and addresses (1 bit per step instead of ~2 on average), bus-invert coding |
| **Glitch reduction** | spurious toggles from unequal path delays: balance paths, register the inputs of deep logic |

### 11.2 🔍 In detail

**Operand isolation.**
- Hold the inputs of the unit **still** when its result will not be used. If the inputs don't change, nothing inside toggles.
- **The hold registers:** enable-flops on the inputs. They get clock-gated too, so the hold costs little.
- **The AND variant:** force the inputs to 0 with AND gates when unused. It is cheaper in flops, but going to 0 and back is itself a toggle.
- **It pays off only when:**
  - the unit is **large** compared with the extra flops or gates
  - the result is **unused most of the time**
- For a small adder that is used half the time, the extra logic can cost more than it saves.
- It also adds a gate or mux on the path, so check timing.

**Glitch power.**
- In deep combinational logic (multipliers, adder chains), inputs arrive at different times.
- Outputs therefore switch several times before settling. Each extra transition costs C·V².
- Multipliers are the classic case.
- Fixes:
  - register the inputs together (aligned arrival)
  - balance path delays
  - pipeline
  - reorder so that the late-arriving signals feed the last stage

**Activity files:**

| Format | What it holds | Used for |
|---|---|---|
| **VCD** | every value change with its time (huge) | debug, detailed or peak power |
| **FSDB** | the same, compressed (vendor format) | debug, power |
| **SAIF** | per net: toggle count, time at 0 / 1 / X (small) | **average** power in synthesis and sign-off |
| **TCF** | toggle counts and probabilities (Cadence) | average power |

- SAIF and TCF give average power.
- VCD and FSDB give time-based power (peaks, power over time, IR-drop vectors).

**RTL power estimation.** Tools such as Joules, PowerArtist or PrimePower RTL estimate power from RTL plus activity, early. They also report **wasted toggles**:
- registers loaded with the same value
- datapaths whose result is discarded

These are the cheapest power fixes: done in RTL, before the layout exists.

### 11.3 🧾 RTL: operand isolation in front of a multiplier

```verilog
// ============================================================
// mul_opiso : operand isolation in front of a multiplier
//   The product is only used when mul_use = 1. Holding the inputs
//   the rest of the time stops the multiplier's logic from toggling.
// ============================================================
module mul_opiso #(parameter OPISO = 1) (
//---------------------------------------------------------------------------
//System signals
  input  wire        reset_n               ,
  input  wire        clk                   ,

//---------------------------------------------------------------------------
//Operands and their "result is needed" flag
  input  wire [7:0]  a                     ,
  input  wire [7:0]  b                     ,
  input  wire        mul_use               ,
  output wire [15:0] product
);
  reg [7:0] mul_a_R;
  reg [7:0] mul_b_R;

  //Mul_A_Logic
  always @(posedge clk) begin
    if(!reset_n)                 mul_a_R <= 8'd0;
    else if(mul_use || !OPISO)   mul_a_R <= a;
    else                         mul_a_R <= mul_a_R;   // hold: multiplier inputs stay still
  end

  //Mul_B_Logic
  always @(posedge clk) begin
    if(!reset_n)                 mul_b_R <= 8'd0;
    else if(mul_use || !OPISO)   mul_b_R <= b;
    else                         mul_b_R <= mul_b_R;   // hold
  end

  assign product = mul_a_R * mul_b_R;

endmodule
```

`OPISO = 0` is the "before" version: the inputs load every cycle. The testbench feeds the **same random traffic** into both versions for 1000 cycles, with the result needed in about 25 % of cycles, and counts bit toggles:

```text
cycles 1000, result used 253 times, product mismatches when used: 0
multiplier input toggles : raw 8006  isolated 2093  (74% fewer)
product bit toggles      : raw 7418  isolated 1878  (75% fewer)
```

**Three quarters of the multiplier's switching was useless**, and the results are identical every time they are used. The hold branch also lets synthesis clock-gate `mul_a_R` and `mul_b_R`, so the extra registers barely toggle themselves.

> [!CAUTION]
> ❌ **Loading the multiplier inputs every cycle** "because the result is ignored anyway". The result is ignored, but the multiplier still switches and burns αCV²f.
> ```verilog
> always @(posedge clk) mul_a_R <= a;     // toggles the multiplier every cycle
> ```

> [!TIP]
> ✅ **Load only when the result is needed** (`if (mul_use) ... else hold`). There is no toggling inside the multiplier when idle, and the hold branch becomes an ICG for free.

### 11.4 🔌 UPF

**No UPF.** Activity and operand isolation are RTL and analysis topics. UPF does not describe switching.

### 11.5 ❓ Interview questions

**Q11.1 (basic) What is switching activity, and how do you get it?**

<details><summary>Answer</summary>

The activity factor α of a node is how often it switches per cycle. The clock has α = 1.

You get it in one of two ways:
- by **simulating real workloads** and dumping VCD, FSDB, SAIF or TCF, which the power tool reads
- by assuming **default toggle rates** (vectorless), for early estimates

Real use-case activity matters: power numbers from the wrong test can be off several times.

</details>

**Q11.2 (basic) What is operand isolation?**

<details><summary>Answer</summary>

Holding (or zeroing) the inputs of a large combinational unit when its output will not be used. Its internal nodes then stop toggling.

It is done with enable registers (hold) or AND gates on the inputs, controlled by a "result needed" signal. In the experiment above, a multiplier used in 25 % of cycles toggled **74–75 % less** with identical results.

</details>

**Q11.3 (medium) When does operand isolation not pay off?**

<details><summary>Answer</summary>

- When the unit is **small** (a narrow adder), so the extra flops or gates and their clock load cost about as much as they save.
- When the result is **needed most of the time**, so there is little idle time to save.
- When the AND variant forces inputs to 0 and back often, which itself adds toggles.
- When the added gate or mux breaks **timing** on a critical path.

Measure with activity from real tests before and after.

</details>

**Q11.4 (medium) VCD or SAIF for power analysis: which, and why?**

<details><summary>Answer</summary>

- **SAIF (or TCF)** for **average** power. It stores only toggle counts and time at each value per net: small, fast, and enough for synthesis and sign-off average power.
- **VCD or FSDB** when you need power **over time**: peak power, a power waveform, vectors for dynamic IR drop, or debugging which cycle burns power.

VCD files are huge, so you usually dump a window of interest.

</details>

**Q11.5 (tricky) What is glitch power? Where is it large, and how do you reduce it?**

<details><summary>Answer</summary>

**What it is:** extra transitions that happen because a gate's inputs arrive at different times, so the output switches several times before settling. Each spurious transition costs C·V², like a real one.

**Where it is large:** deep arithmetic, such as multipliers, long adder and carry chains, and XOR-heavy logic.

**How to reduce it:**
- register the inputs so they arrive together
- balance path delays
- pipeline to cut the logic depth
- restructure so that late signals feed the end of the logic cone
- operand isolation, so nothing toggles when the unit is unused

</details>

<br>

---

<a id="s12"></a>

## 12. 💧 Leakage and multi-Vt

> **🏠 House analogy:** A **dripping tap** wastes water all day, even when nobody uses it.
> - Taps with **tight washers** (high-Vt cells) drip very little, but they are stiff and slow to open.
> - **Loose washers** (low-Vt cells) open fast but drip a lot.
> - Use loose ones only where you must be fast.
> - Closing the **main valve** of an empty room (power gating) stops every drip in that room.
> - Hot water drips more: **leakage rises with temperature**.

> **📱 Real chip:**
> - Phone **standby time** is set mostly by leakage.
> - A phone left in the sun drains faster, because leakage rises steeply with temperature.
> - In a CPU, most cells are high-Vt or standard-Vt. Low-Vt cells are used only on the few critical paths that set the maximum frequency.

### 12.1 💡 Concept in brief

**Leakage** is current through transistors that are "off". The main part, **subthreshold** leakage, grows **exponentially** when:
- the threshold voltage (Vt) is **lower**
- the **temperature** is higher

It also grows with the supply voltage. Gate leakage and junction leakage add to it. Leakage flows whenever the supply is on, **clock or no clock**.

**Multi-Vt libraries** offer the same cells, with the same function and footprint, at different thresholds:

| Cell flavour | Speed | Leakage | Use it for |
|---|---|---|---|
| **HVT** (high Vt) | slowest | lowest | everything with timing slack (most of the design) |
| **SVT / RVT** (standard) | medium | medium | paths with little slack |
| **LVT** (low Vt) | fast | high (often around 10× HVT; it depends on the node) | critical paths only |
| **ULVT** | fastest | highest | the very few hardest paths |

### 12.2 🔍 In detail

- **How synthesis and P&R use multi-Vt:**
  1. Map with HVT or SVT first.
  2. Swap to LVT only where timing fails.
  3. Run **leakage recovery**: swap back to HVT wherever slack allows.
  4. Track the result as the **Vt mix**: the percentage of LVT cells or area, often a few percent at most.
- **Temperature and corners:**
  - Leakage is worst at **fast process, high voltage, high temperature**. That is the leakage sign-off corner.
  - Timing is usually worst at the slow process and low voltage. At advanced nodes, low temperature can be slower ("temperature inversion").
  - So the two are signed off at **different corners**.
- **Other leakage tools:**
  - longer-channel cell variants
  - transistor stacking
  - lower V (DVFS also cuts leakage)
  - **body biasing** (reverse body bias raises Vt in standby, mainly on FD-SOI)
  - memory sleep modes (light sleep, deep sleep, shut-down)
  - **power gating**, the strongest: removes leakage of the whole block
- **Power gating vs multi-Vt:**
  - multi-Vt lowers leakage **while running**
  - power gating removes it **while idle**
  - real chips use both

### 12.3 🧾 RTL

**RTL not required.** The Vt choice is made by synthesis and P&R from the libraries.

What RTL can do to lower leakage:
- **Give timing slack:** fewer logic levels and no needless deep cones. Every path with slack can stay HVT.
- **Less area:** no oversized FIFOs or duplicated logic. Every gate leaks.
- **Partition for power gating:** put logic that is idle at the same time in its own instance, so it can be its own domain ([§3](#s3)).
- **Drive the memories' sleep pins.** Memories leak a lot. Put them in light sleep when idle, for example `assign mem__sram__ls = !blk__mem__busy;` (the pin names depend on the memory compiler).

### 12.4 🔌 UPF

**No UPF** for multi-Vt: it is a library choice. The UPF features that **do** cut leakage are power domains, switches and power states ([§3](#s3)–[§9](#s9)).

### 12.5 ❓ Interview questions

**Q12.1 (basic) What is leakage, and why doesn't clock gating fix it?**

<details><summary>Answer</summary>

Current that flows through "off" transistors, mainly subthreshold current, plus gate and junction leakage. It depends on the supply being **on**, not on switching.

Clock gating stops switching only, so leakage continues. Only removing or lowering the supply (power gating, lower V) or using higher-Vt transistors cuts it.

</details>

**Q12.2 (basic) HVT vs LVT: what is the trade-off, and where do you use each?**

<details><summary>Answer</summary>

- **HVT:** low leakage, but slower.
- **LVT:** fast, but leaks much more (often around 10×; it depends on the node).

Use HVT everywhere timing allows, and LVT only on critical paths. Tools swap cells automatically (Vt swapping) and then recover leakage by swapping back where slack exists.

</details>

**Q12.3 (medium) Why does leakage get worse when the chip is hot, and what does that mean for sign-off?**

<details><summary>Answer</summary>

**Why:** subthreshold current rises exponentially with temperature (more thermal energy, and Vt drops as temperature rises).

**What it means:**
- Leakage power must be signed off at the hot, fast, high-voltage corner.
- Thermal design must avoid runaway: more heat → more leakage → more heat.
- The worst **timing** corner may be different (slow process, low V, and sometimes low temperature at advanced nodes).

</details>

**Q12.4 (medium) As an RTL designer, how can you reduce leakage?**

<details><summary>Answer</summary>

- Give the tools **timing slack**, so more cells can be HVT: fewer logic levels, pipelining where needed.
- Write **less logic**: no oversized buffers or duplicated logic.
- **Partition** so that idle blocks can be power gated, and add the PMU control.
- Use **memory sleep modes** (drive the sleep pins when idle).
- Support **DVFS** (a lower V also lowers leakage).

</details>

**Q12.5 (tricky) Compare power gating, multi-Vt, body bias and voltage scaling for leakage.**

<details><summary>Answer</summary>

| Method | Leakage cut | When | Cost |
|---|---|---|---|
| Power gating | almost all of the block | idle only | switches, isolation, retention, sequence, wake-up latency |
| Multi-Vt | large, in the running design | always | speed on swapped paths |
| Body bias (reverse) | moderate | standby or slow modes | bias generators, well taps; mostly FD-SOI |
| Lower V (DVFS) | moderate | low-performance modes | regulator, sequence, lower f |

Real chips combine them: multi-Vt everywhere, DVFS for active modes, power gating for idle blocks.

</details>

<br>

---

<a id="s13"></a>

## 13. 🎚️ DVFS: dynamic voltage and frequency scaling

> **🏠 House analogy:** The cook (the logic) and the gas flame (the voltage).
> - **Speeding up:** before you ask the cook to work faster (frequency), **turn the gas up and wait until the flame is really high**.
> - **Slowing down:** **first ask the cook to slow down**, then turn the gas down.
> - If you rush the cook on a low flame, the food comes out raw. That is a timing failure.

> **📱 Real chip:**
> - When you open the camera, the CPU governor raises the CPU's operating point. The PMIC raises the rail, which takes microseconds. Then the clock moves to the higher frequency.
> - When the screen is static, it steps down: frequency first, then voltage.
> - Some vendors call this **DCVS** (dynamic clock and voltage scaling).

### 13.1 💡 Concept in brief

Run each block only as fast as the work needs, at the **lowest voltage** that supports that speed. Because P ∝ V²·f, lowering both saves a lot (the ×0.32 power in [§1](#s1)).

The pairs (V, f) are **operating points** (OPPs), for example:

| OPP | Voltage | Frequency |
|---|---|---|
| SLOW | 0.8 V | 400 MHz |
| FAST | 1.0 V | 800 MHz |

```text
  SPEED UP:   raise V ──► wait until V is really there ──► raise f
  SLOW DOWN:  lower f ──► wait until f is really lower ──► lower V

  rule: the clock must never be faster than what the CURRENT voltage supports
```

### 13.2 🔍 In detail

**The pieces:**

| Piece | Job |
|---|---|
| Governor (OS software) | decides the target OPP from the load |
| DVFS controller (RTL FSM or firmware on a power microcontroller) | runs the safe order and waits for the status signals |
| Regulator / PMIC | moves the rail at a limited slew rate (mV/µs); reports "power good" |
| PLL / clock divider / **glitch-free clock mux** | changes f; a mux between two clocks switches in a few cycles, a PLL relock takes microseconds |

**Wait on real status, not on "request sent".**
- The controller waits for `v_high` (the rail **has reached** 1.0 V) and `f_high` (the block **is on** the fast clock).
- A timer, or an echo of the request, can be **stale**. In the trace below, a new speed-up request arrives at cycle 26, just after the rail was told to go down.
  - The rail is still at 1000 mV at that moment.
  - A controller that trusted "rail was at 1.0 V" would raise f while the rail falls.
  - This one waits: `v_high` drops to 0 at cycle 28 (975 mV), and only at cycle 31 (1000 mV again) does it move on.
- **Best practice:** the status should mean "the rail is at the level I asked for, measured **after** my request". For example, the regulator's power-good is cleared whenever a new level is requested. Then an old "good" can never be mistaken for the answer to a new request.

**Adaptive voltage scaling (AVS).** On-chip sensors (ring oscillators, critical-path monitors) measure how fast **this** chip really is. The voltage is then trimmed per chip and per temperature, below the worst-case table value.

**What DVFS changes in implementation and sign-off:**
- timing sign-off at **every OPP** (setup at the lowest V for each f; hold at every corner)
- level shifters with `-rule both` when the relation to neighbours flips ([§7](#s7))
- clock domain crossings to other blocks are **asynchronous** (the ratio changes), so they need synchronizers. At low V their MTBF drops.
- IR-drop and EM checks at the highest V and f

**Two ways to change f:**
- **stop the clock**, switch, restart: simple, but costs time
- **switch on the fly** with a glitch-free mux: no stop, but a careful mux design

> [!NOTE]
> ➡️ **Go deeper:** [§17.3](#s17-3) has waveforms of both directions (slow → fast and fast → slow) for one PLL and for two PLLs. [§17.4](#s17-4) shows how the clocks are made (even and odd dividers). [§17.2](#s17-2) shows how data crosses between the two speeds (200 → 150 MHz: demux, FIFO, merge).

### 13.3 🧾 RTL: `dvfs_ctrl.v`

```verilog
// ============================================================
// dvfs_ctrl : moves PD_DSP between two operating points
//   SLOW = 0.8 V / 400 MHz      FAST = 1.0 V / 800 MHz
//   Speed up  : raise V first, wait until it is there, THEN raise f
//   Slow down : lower f first, wait until it is done,  THEN lower V
//   So the clock is never faster than the voltage can support.
// ============================================================
module dvfs_ctrl(
//---------------------------------------------------------------------------
//System signals (always-on)
  input  wire reset_n                      ,
  input  wire clk                          ,

//---------------------------------------------------------------------------
//Request from software (the DVFS governor)
  input  wire cpu__dvfs__perf_req          ,   // 1 = want FAST, 0 = want SLOW

//---------------------------------------------------------------------------
//Status from the regulator and the clock mux (they report what is REAL)
  input  wire vreg__dvfs__v_high           ,   // 1 = rail has reached 1.0 V
  input  wire cmux__dvfs__f_high           ,   // 1 = block is now on the 800 MHz clock

//---------------------------------------------------------------------------
//Requests to the regulator and the clock mux
  output wire dvfs__vreg__vsel             ,   // 0 = 0.8 V, 1 = 1.0 V
  output wire dvfs__cmux__fsel                 // 0 = 400 MHz, 1 = 800 MHz
);

  localparam CLR  = 2'b00;
  localparam SET  = 2'b01;
  localparam HOLD = 2'b10;

  localparam S_SLOW   = 3'd0;   // 0.8 V / 400 MHz; wait for perf_req = 1
  localparam S_V_UP   = 3'd1;   // ask for 1.0 V; wait until the rail is really there
  localparam S_F_UP   = 3'd2;   // now it is safe: ask for 800 MHz; wait until switched
  localparam S_FAST   = 3'd3;   // 1.0 V / 800 MHz; wait for perf_req = 0
  localparam S_F_DOWN = 3'd4;   // ask for 400 MHz first; wait until switched
  localparam S_V_DOWN = 3'd5;   // now it is safe: ask for 0.8 V

  reg [2:0] current_state, next_state;
  reg [1:0] vsel_sel;
  reg [1:0] fsel_sel;
  reg       vsel_R;
  reg       fsel_R;

  // -------------------- Control path ------------------------
  always @(posedge clk) begin
    if(!reset_n) current_state <= S_SLOW;
    else         current_state <= next_state;
  end

  always @(*) begin
    case (current_state)
      S_SLOW   : begin
                   vsel_sel   =   HOLD;
                   fsel_sel   =   HOLD;
                   if (cpu__dvfs__perf_req)   next_state = S_V_UP;
                   else                       next_state = S_SLOW;
                 end
      S_V_UP   : begin
                   vsel_sel   =   SET;
                   fsel_sel   =   HOLD;
                   if (vreg__dvfs__v_high)    next_state = S_F_UP;
                   else                       next_state = S_V_UP;    // rail still ramping
                 end
      S_F_UP   : begin
                   vsel_sel   =   HOLD;
                   fsel_sel   =   SET;
                   if (cmux__dvfs__f_high)    next_state = S_FAST;
                   else                       next_state = S_F_UP;
                 end
      S_FAST   : begin
                   vsel_sel   =   HOLD;
                   fsel_sel   =   HOLD;
                   if (!cpu__dvfs__perf_req)  next_state = S_F_DOWN;
                   else                       next_state = S_FAST;
                 end
      S_F_DOWN : begin
                   vsel_sel   =   HOLD;
                   fsel_sel   =   CLR;
                   if (!cmux__dvfs__f_high)   next_state = S_V_DOWN;
                   else                       next_state = S_F_DOWN;  // still on the fast clock
                 end
      S_V_DOWN : begin
                   vsel_sel   =   CLR;          // slow clock is safe while the rail falls
                   fsel_sel   =   HOLD;
                   next_state =   S_SLOW;
                 end
      default  : begin                          // illegal state: slow clock first
                   vsel_sel   =   HOLD;
                   fsel_sel   =   CLR;
                   next_state =   S_F_DOWN;
                 end
    endcase
  end

  // -------------------- Datapath ----------------------------
  //Voltage_Select_Logic
  always @(posedge clk) begin
    if(!reset_n)                 vsel_R <= 1'b0;
    else begin
           if(vsel_sel == CLR)   vsel_R <= 1'b0;
      else if(vsel_sel == SET)   vsel_R <= 1'b1;
      else                       vsel_R <= vsel_R;   // hold
    end
  end
  assign dvfs__vreg__vsel = vsel_R;

  //Frequency_Select_Logic
  always @(posedge clk) begin
    if(!reset_n)                 fsel_R <= 1'b0;
    else begin
           if(fsel_sel == CLR)   fsel_R <= 1'b0;
      else if(fsel_sel == SET)   fsel_R <= 1'b1;
      else                       fsel_R <= fsel_R;   // hold
    end
  end
  assign dvfs__cmux__fsel = fsel_R;

endmodule
```

**The trace.** The regulator model ramps 25 mV per cycle. The clock mux switches 2 cycles after `fsel`. The request goes up at cycle 5, down at cycle 21, and **up again at cycle 26**, while the rail is about to fall:

```text
cyc | state    | req | vsel rail_mV v_high | fsel f_high
  5 | S_SLOW   |  1  |  0     800     0    |  0     0
  6 | S_V_UP   |  1  |  0     800     0    |  0     0
  7 | S_V_UP   |  1  |  1     800     0    |  0     0      <- ask for 1.0 V
  8 | S_V_UP   |  1  |  1     825     0    |  0     0
 ...  (rail ramps 25 mV per cycle)
 15 | S_V_UP   |  1  |  1    1000     1    |  0     0      <- rail really at 1.0 V
 16 | S_F_UP   |  1  |  1    1000     1    |  0     0
 17 | S_F_UP   |  1  |  1    1000     1    |  1     0      <- only now ask for 800 MHz
 19 | S_F_UP   |  1  |  1    1000     1    |  1     1
 20 | S_FAST   |  1  |  1    1000     1    |  1     1
 21 | S_FAST   |  0  |  1    1000     1    |  1     1      <- slow-down request
 22 | S_F_DOWN |  0  |  1    1000     1    |  1     1
 23 | S_F_DOWN |  0  |  1    1000     1    |  0     1      <- frequency first
 25 | S_F_DOWN |  0  |  1    1000     1    |  0     0
 26 | S_V_DOWN |  1  |  1    1000     1    |  0     0      <- new speed-up request arrives
 27 | S_SLOW   |  1  |  0    1000     1    |  0     0      <- voltage goes down
 28 | S_V_UP   |  1  |  0     975     0    |  0     0      <- rail is falling: v_high = 0
 29 | S_V_UP   |  1  |  1     950     0    |  0     0
 30 | S_V_UP   |  1  |  1     975     0    |  0     0
 31 | S_V_UP   |  1  |  1    1000     1    |  0     0      <- back at 1.0 V, then f goes up
```

The testbench also runs a **naive** controller that sets `vsel = fsel = perf_req` at the same time, and counts cycles on the fast clock with the rail below 1.0 V:

```text
==== summary ====
dvfs_ctrl : cycles on fast clock below 1.0 V = 0
naive     : cycles on fast clock below 1.0 V = 10
```

> [!CAUTION]
> ❌ **Changing V and f together.** The clock mux is faster than the regulator, so the block runs at 800 MHz on a rail that is still at 0.8–0.975 V: **10 cycles of timing violations** in the test above.
> ```verilog
> assign dvfs__vreg__vsel = cpu__dvfs__perf_req;
> assign dvfs__cmux__fsel = cpu__dvfs__perf_req;
> ```

> [!TIP]
> ✅ **V before f going up; f before V going down; wait on real status** (`v_high`, `f_high`): 0 cycles of violation, even when the request flips back in the middle of a transition.

#### 13.3.1 🧾 RTL: the glitch-free clock mux (what `fsel` drives)

`dvfs_ctrl` only asks for a frequency with `fsel`. The block that really switches the clock is the **clock mux**, and it reports back with `f_high`.

**Why a plain mux is not enough.** `fsel` can change at any moment, even in the middle of a high pulse of the clock. The mux then cuts that pulse short and jumps to the other clock, so the block sees one very short pulse (a "runt"). The flops cannot work with a pulse that short, and they can capture garbage.

> [!CAUTION]
> ❌ **A plain mux on a clock.** In the test below it made **155 runt pulses in 200 switches**.
> ```verilog
> // one plain mux: sel can flip at any moment, even in the middle of a high pulse
> assign cmux__dsp__clk = dvfs__cmux__fsel ? clk_fast : clk_slow;
> ```

**The fix: one gate per clock, and one rule.**
- Each clock has its own gate, the same idea as the ICG of §10: the gate's enable changes only **while its own clock is low**, so it can never cut a high pulse.
- **Rule:** a gate turns on only if it is selected **and** the other gate is already off.
- So the switch is always: old clock off → a short pause (output stays low) → new clock on. The two clocks are never on together.
- The two gated clocks are ORed. Only one enable is ever 1, so the OR passes exactly one clock.

**Case 1: related clocks** (`clk_slow` is `clk_fast` divided by 2, so their edges line up)

```verilog
// ============================================================
// clk_mux_gf : glitch-free clock mux, related clocks
//   clk_slow is made by dividing clk_fast, so their edges line up
//   Rule : a gate turns ON only if it is selected AND the other gate is OFF
//   Each gate changes on the FALLING edge of its own clock -> no chopped pulse
// ============================================================
module clk_mux_gf(
  input  wire reset_n                      ,
  input  wire clk_fast                     ,   // e.g. 800 MHz, from the PLL
  input  wire clk_slow                     ,   // e.g. 400 MHz, clk_fast divided by 2
  input  wire dvfs__cmux__fsel             ,   // 1 = fast, 0 = slow
  output wire cmux__dvfs__f_high           ,   // 1 = block is really on the fast clock
  output wire cmux__dsp__clk                   // the clock the block sees
);
  reg en_fast_R;
  reg en_slow_R;
  //Fast_Gate_Logic : on only if selected AND the slow gate is already off
  always @(negedge clk_fast or negedge reset_n) begin
    if(!reset_n)  en_fast_R <= 1'b0;
    else          en_fast_R <= dvfs__cmux__fsel & ~en_slow_R;
  end
  //Slow_Gate_Logic : the mirror image (start on the slow clock)
  always @(negedge clk_slow or negedge reset_n) begin
    if(!reset_n)  en_slow_R <= 1'b1;
    else          en_slow_R <= ~dvfs__cmux__fsel & ~en_fast_R;
  end
  assign cmux__dvfs__f_high = en_fast_R;
  assign cmux__dsp__clk     = (clk_fast & en_fast_R) | (clk_slow & en_slow_R);
endmodule
```

How one switch looks (slow to fast):

```text
fsel 0 -> 1 in the middle of a slow high pulse (real simulation)

fsel      ______/¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯
clk_slow  ¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯¯¯\___/¯
en_slow   ¯¯¯¯¯¯¯¯¯¯\_____________________________________
clk_fast  __/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯
en_fast   ____________/¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯
clk_out   ¯¯\___/¯¯¯\___/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯\_/¯

1. en_slow drops at the falling edge of clk_slow (the slow pulse already finished whole)
2. en_fast rises at the next falling edge of clk_fast (slow is now off)
3. clk_out: last slow pulse whole, then fast pulses; no runt
```

Why a falling-edge **flop** and not a latch, like the ICG? The two enables watch each other. When both clocks are low together, two latches would both be open, and each would react to the other at once, so they can chase each other in a loop (a combinational loop). A flop takes one "snapshot" of the other enable at its edge, so there is no loop. It is still glitch-free: the enable changes exactly when its clock goes low.

**Case 2: unrelated clocks** (two separate PLLs)

The other gate's enable now belongs to a clock with no fixed relation to ours, so it can change at any moment. Reading it directly could make a flop metastable. So each side first passes it through a **2-flop synchronizer** on its own clock, and only then uses it.

```verilog
// ============================================================
// clk_mux_gf_async : glitch-free clock mux, UNRELATED clocks (two PLLs)
//   Same rule as clk_mux_gf, but the other gate's enable belongs to
//   another clock, so it first goes through a 2-flop synchronizer
//   posedge flops (s1, s2) : synchronizer, settle metastability
//   negedge flop  (en)     : the gate itself, changes only while its clock is low
// ============================================================
module clk_mux_gf_async(
  input  wire reset_n                      ,
  input  wire clk_a                        ,   // e.g. 800 MHz, PLL 1
  input  wire clk_b                        ,   // e.g. 400 MHz, PLL 2 (no relation to clk_a)
  input  wire dvfs__cmux__fsel             ,   // 1 = clk_a, 0 = clk_b
  output wire cmux__dvfs__f_high           ,   // 1 = block is really on clk_a
  output wire cmux__dsp__clk
);
  reg a_s1_R, a_s2_R, en_a_R;
  reg b_s1_R, b_s2_R, en_b_R;
  //clk_a side : synchronize "selected AND B is off" into clk_a
  always @(posedge clk_a or negedge reset_n) begin
    if(!reset_n) begin a_s1_R <= 1'b0; a_s2_R <= 1'b0; end
    else begin
      a_s1_R <= dvfs__cmux__fsel & ~en_b_R;   // en_b_R is on clk_b -> sync it
      a_s2_R <= a_s1_R;
    end
  end
  always @(negedge clk_a or negedge reset_n) begin
    if(!reset_n)  en_a_R <= 1'b0;
    else          en_a_R <= a_s2_R;
  end
  //clk_b side : the mirror image (start on clk_b)
  always @(posedge clk_b or negedge reset_n) begin
    if(!reset_n) begin b_s1_R <= 1'b1; b_s2_R <= 1'b1; end
    else begin
      b_s1_R <= ~dvfs__cmux__fsel & ~en_a_R;  // en_a_R is on clk_a -> sync it
      b_s2_R <= b_s1_R;
    end
  end
  always @(negedge clk_b or negedge reset_n) begin
    if(!reset_n)  en_b_R <= 1'b1;
    else          en_b_R <= b_s2_R;
  end
  assign cmux__dvfs__f_high = en_a_R;
  assign cmux__dsp__clk     = (clk_a & en_a_R) | (clk_b & en_b_R);
endmodule
```

- the **posedge** flops (`s1`, `s2`) are the synchronizer: they give the random-timed signal a full cycle to settle
- the **negedge** flop (`en`) is the gate: it changes only while its clock is low, as in Case 1
- mixing edges is fine, because all three flops are on the same clock

| | Case 1 (divider) | Case 2 (two PLLs) |
|---|---|---|
| Flops per side | 1 | 3 |
| Switch time | about 1 cycle per side | about 3 cycles per side |
| Safe for unrelated clocks? | ❌ | ✅ |

Case 2 also works for related clocks; it only switches more slowly. If unsure, use Case 2.

> [!IMPORTANT]
> **Do not change `fsel` again until the switch is finished.** In Case 2 a request is still "in flight" in the synchronizer for a few cycles. If `fsel` flips back during that time, both sides can decide to turn on, and both clocks pass together. `dvfs_ctrl` follows this rule because it waits on `f_high` before it moves on.

The test (Icarus Verilog): 800 MHz fast clock, a 400 MHz divided clock for Case 1, an unrelated ~388 MHz clock for Case 2, and 200 switches at random times. A "runt" is any high or low pulse shorter than half of the fast period.

```text
==== summary (200 random switches) ====
                                 runt pulses   both gates on
plain mux, related clocks      :      155            -
plain mux, two PLLs            :      169            -
clk_mux_gf, related clocks     :        0            0
clk_mux_gf_async, two PLLs     :        0            0
clk_mux_gf_async, fsel flipped
  again before the switch ends :        2           11
```

> [!NOTE]
> ➡️ **Go deeper:** [§17.3](#s17-3) shows real waveforms of these two muxes switching slow → fast and fast → slow, next to a plain mux making a runt.

### 13.4 🔌 UPF

UPF does not change V or f; the regulator and the clock mux do that. **UPF declares the voltages that can exist**, so that:
- level shifters are chosen for every combination
- isolation and shifters are checked in each state
- simulation knows the legal states

If PD_DSP's rail (VDDL, and so VDDL_SW) can run at 0.8 V **or** 1.0 V:

```tcl
add_power_state SS_LAON -update \
    -state {HIGH -supply_expr {power == `{FULL_ON, 1.0} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}
add_power_state SS_DSP -update \
    -state {HIGH -supply_expr {power == `{FULL_ON, 1.0} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}

add_power_state PD_DSP -domain -update \
    -state {RUN_FAST -logic_expr {SS_DSP == HIGH}}
```

The system states on PD_TOP then also need versions with `SS_LAON == HIGH`.

The level shifters stay valid:
- the outputs go 0.8 → 1.0 V (low to high) or 1.0 → 1.0 V (no shift needed; the cell must pass it)
- if PD_TOP were at 0.9 V instead, the outputs would need `-rule both` ([§7.4](#s7))

### 13.5 ❓ Interview questions

**Q13.1 (basic) What is DVFS, and why does it save energy?**

<details><summary>Answer</summary>

Changing a block's supply voltage and clock frequency at run time to match the workload. Dynamic power is αCV²f, so running slower **at a lower voltage** cuts:
- power: V² × f
- energy per operation: V²

Frequency scaling alone does not cut energy per operation.

</details>

**Q13.2 (basic) In what order do you change V and f, and why?**

<details><summary>Answer</summary>

- **Going up:** raise V, wait until it has settled, then raise f.
- **Going down:** lower f, wait until the switch is done, then lower V.

The logic can run at frequency f only if the voltage supports it. Any other order makes the block run too fast for its voltage for a while, which means setup violations and silent data corruption.

</details>

**Q13.3 (medium) Why does the controller wait for `v_high` / `f_high` instead of a timer, or the echo of its own request?**

<details><summary>Answer</summary>

**A timer:**
- The regulator's slew and the PLL lock time vary with load, process and temperature.
- A timer sized for the worst case wastes time.
- A timer sized for the typical case fails.

**A request echo** says what was **asked**, not what **is**. In the trace, a new speed-up arrived while the rail was being told to go down. The rail was still at 1000 mV for a moment, and a stale "voltage is high" would let the controller raise f while the rail falls. Waiting for `v_high` to be **true again** avoids it.

</details>

**Q13.4 (medium) What does a DVFS domain change in implementation and sign-off?**

<details><summary>Answer</summary>

- **Timing:** sign-off at every operating point (setup at each V/f pair, hold at all corners).
- **Level shifters:** must cover the whole voltage range; `-rule both` if the relation to neighbours flips.
- **CDC:** crossings to other domains become asynchronous and need synchronizers. MTBF must be checked at the lowest voltage.
- **Power integrity:** IR drop and EM at the highest V and f.
- **Power states:** every OPP must be listed in the UPF.

</details>

**Q13.5 (tricky) "Race to idle" vs DVFS: when is it better to run fast and then power off, rather than run slow?**

<details><summary>Answer</summary>

**Race to idle wins when leakage and fixed costs are large:**
- a leaky process, a hot chip
- the rest of the system (DRAM, fabric, other rails) burning power while the task runs
- a cheap power-off with a short break-even time

Finishing fast and power-gating avoids paying that static power for a long time.

**DVFS (slow and low) wins when dynamic power dominates**, the deadline is loose, and the voltage can actually drop. Below a minimum voltage, lowering f saves nothing more, because V cannot follow.

Real governors combine both, using energy models of each OPP.

</details>

**Q13.6 (medium) Why can a clock mux glitch, and how do you make it glitch-free?**

<details><summary>Answer</summary>

A plain mux switches the moment `sel` changes. If that happens in the middle of a high pulse, the output gets a cut-short pulse (a runt) that the flops cannot handle.

Glitch-free mux:
- one gate per clock, whose enable changes only while its own clock is low (falling-edge flop)
- a gate turns on only if it is selected **and** the other gate is already off
- so: old clock off, short pause, new clock on; never both

</details>

**Q13.7 (tricky) What changes in the glitch-free mux when the two clocks come from two separate PLLs?**

<details><summary>Answer</summary>

Each side reads the other side's enable, which now changes at random times relative to its own clock. So each side passes it through a **2-flop synchronizer** (posedge flops) before the final falling-edge gate flop.

Costs and rules:
- the switch takes about 3 cycles per side instead of 1
- `sel` must stay steady until the switch is finished; flipping it back while a request is in the synchronizer can turn both clocks on
- MTBF of those synchronizers is checked at the lowest voltage (slowest flops)

</details>

<br>

---

<a id="s14"></a>

## 14. 🏗️ Physical implementation with power intent

> **🏠 House analogy:** The **electrician** builds the house from the furniture list (RTL) and the blueprint (UPF). He:
> - orders parts from a **catalogue** for each circuit (libraries for each voltage)
> - installs the **guards and loudspeakers** at the doors (isolation and level shifters)
> - swaps the normal whiteboards for ones with a **battery notebook** (retention flops)
> - lays the **rows of small switches** across the guest-room floor (switch cells)
> - runs a separate **always-live cable** through the guest room for anything that must keep working when the room is dark (always-on buffers, secondary power pins)

> **📱 Real chip:** The same UPF that passed RTL simulation goes into synthesis and place-and-route.
> - P&R builds a separate power grid for each domain and places columns of header switches over each CPU core.
> - It routes the always-on supply to every retention flop and to the isolation cells.
> - Sign-off checks IR drop, including the wake-up rush, and runs the static low-power check on the final netlist with its real power pins.

### 14.1 💡 Concept in brief

```text
   RTL + UPF ("golden" intent)
           │
           ▼
   ┌────────────────┐  libraries per voltage (0.8 V for PD_DSP, 1.0 V for PD_TOP) + LP cells
   │   Synthesis    │  inserts ISO + LS, maps retention flops, keeps the control nets
   └───────┬────────┘  writes: gate netlist + implementation UPF
           ▼
   ┌────────────────┐  domain regions, a power grid per domain, switch cells + enable chain,
   │ Place & route  │  always-on buffers, secondary power pins, ISO/LS near the boundary
   └───────┬────────┘  writes: physical netlist (with power pins) + UPF
           ▼
   ┌────────────────┐  timing per mode and corner, power per mode, IR drop (incl. power-up rush),
   │    Sign-off    │  EM, CLP on the physical netlist, LEC, DRC/LVS with several supplies
   └────────────────┘
```

| Step | What it does with the power intent | If the UPF is wrong |
|---|---|---|
| Synthesis | per-domain libraries; inserts ISO/LS; maps retention; preserves control nets | missing or extra cells; wrong library at the wrong voltage |
| P&R | regions, grids, switches, always-on buffers, PG routing | a dead control net when the domain is off; the wrong rail on a cell |
| Sign-off | checks every mode and corner, rush current, structure | a chip that fails in some modes only |

### 14.2 🔍 In detail

**Libraries know the low-power cells.** Liberty marks them, so the tools can find and check them:
- attributes such as `is_isolation_cell`, `is_level_shifter`, `retention_cell`, `switch_cell_type`, `always_on`
- `pg_pin` groups with a `pg_type` (primary power, backup power, internal power)
- the related power pin of each signal pin

Each domain is bound to the libraries characterized at its voltage.

**Commit before optimization.**
- Synthesis applies the power intent **early**: ISO/LS cells are inserted and retention is mapped before the big optimization steps.
- So the PMU's control nets get their real loads, and they are not optimized away.
- The inserted cells are timed and optimized with everything else.

**The implementation UPF.**
- After synthesis, the tool writes a UPF that matches the netlist: the inserted cells, the supply connections and the mapping.
- The **golden UPF** stays the reference for RTL.
- P&R, CLP and LEC on the netlist use the implementation UPF, and LEC checks the two agree.

**Always-on (AON) buffers.** Some nets must stay alive **inside** a switchable region while it is off:
- an `iso_en` going to self-located isolation cells
- the switch enable chain
- the retention save and restore nets
- feedthroughs that cross the region

Normal buffers there would die with the domain. AON buffers are powered from the always-on **secondary** pin. P&R ("always-on synthesis") chooses them where needed.

**Secondary power pins.** These cells take a second supply, which P&R must route:

| Cell | Primary supply | Secondary supply |
|---|---|---|
| Retention flop | `VDDL_SW` (switched) | `VDDL`: the balloon latch |
| ISO cell at `self` | the switchable domain's | always on: the clamp |
| LH level shifter | output (high) side | input (low) side |
| AON buffer | the switchable domain's region | always on |
| Switch cell | — | input `VDDL`, output `VDDL_SW` |

**Switch placement.**
- **Columns or a grid** spread over the domain: a short distance to every cell, so low IR drop.
- **A ring** around the domain: simpler, but a higher drop in the middle.
- The chain order sets the turn-on profile. The last cell drives the ack.
- Rush current is checked with dynamic IR analysis of the power-up event.

**Sign-off in every mode.**
- STA runs per mode and corner (multi-mode multi-corner): DSP on, DSP off, and each DVFS point.
- When PD_DSP is off, its paths are not timed, but the always-on paths around it are.

**Cadence and Synopsys names for the same steps:**

| Step | Cadence | Synopsys |
|---|---|---|
| Synthesis | Genus: `read_power_intent`, `apply_power_intent`, `commit_power_intent` | Design Compiler / Fusion Compiler: `load_upf`, `compile_ultra`, `save_upf` |
| P&R | Innovus: `read_power_intent`, `commit_power_intent`, `addPowerSwitch` | IC Compiler II / Fusion Compiler: `load_upf`, `commit_upf`, `create_power_switch_array` |
| Static LP check | Conformal Low Power (CLP) | VC LP |
| Equivalence | Conformal LEC (with power intent) | Formality (with UPF) |
| Power-aware simulation | Xcelium (`-lps_1801`) | VCS NLP (`-upf`) |
| Power analysis | Joules, Voltus | PrimePower, PrimeTime PX |

A typical Genus run for this chip. Command names are from the Genus Common UI; options vary by version:

```tcl
# Genus : RTL + UPF -> gate netlist + implementation UPF
read_libs         {lib_1v0.lib lib_0v8.lib lp_cells.lib}  ;# with MSV, each domain is bound to its own library set
read_hdl          {pmu_fsm.v icg_cell.v dsp_blk.v soc_top.v}
elaborate         soc_top
read_power_intent -1801 soc.upf -module soc_top
apply_power_intent
commit_power_intent                                       ;# inserts ISO / LS, maps retention flops
syn_generic
syn_map
syn_opt
report_power_intent_instances                             ;# list every inserted low-power cell
write_hdl > soc_top.vg
write_power_intent -1801 -base_name soc_impl
```

```tcl
# Innovus : place & route with the same intent
read_power_intent -1801 soc_impl.upf
commit_power_intent
# create the PD_DSP region, insert the header-switch columns (addPowerSwitch),
# and chain their enables from pmu__psw__sw_en to psw__pmu__ack
verifyPowerDomain
```

### 14.3 🧾 RTL

**RTL not required.** But RTL choices decide how easy implementation is:
- **One domain = whole instances.** No module is split across domains.
- **Control nets are named flop outputs**, with no logic between the PMU and the cells they drive.
- **Domain-crossing signals are registered ports**, so the crossings are clean and easy to time through ISO/LS.
- **Use the library ICG** through a wrapper module, so every tool recognises it.
- **No feedthroughs** through a switchable block if it can be avoided.
- **Keep `ack` and the other UPF-driven nets** as named wires in the right scope.

### 14.4 🔌 UPF

**The golden UPF does not change** for implementation. Implementation may add **mapping** commands, for example `map_power_switch` ([§4](#s4)), `map_retention_cell` ([§8](#s8)) and `use_interface_cell` ([§7](#s7)), which pick the library cells. The tool then **writes** the implementation UPF (`write_power_intent`).

### 14.5 ❓ Interview questions

**Q14.1 (basic) What does synthesis do with the UPF?**

<details><summary>Answer</summary>

- It binds each domain to the libraries for its voltage.
- It **inserts** isolation and level-shifter cells where the strategies and power states require them.
- It **maps** retained registers to retention flops.
- It keeps the control nets (enables, save and restore) intact.
- It optimizes with the low-power cells in place.
- It writes out the netlist plus an implementation UPF that describes what it built.

</details>

**Q14.2 (basic) What is an always-on buffer, and where is it needed?**

<details><summary>Answer</summary>

A buffer powered from an always-on **secondary** supply pin, so it keeps working while the region it sits in is switched off.

It is needed for nets that must stay alive **through** a switchable region:
- isolation enables going to self-located isolation cells
- retention save and restore
- the switch enable chain
- feedthroughs

</details>

**Q14.3 (medium) What are secondary power pins? Which cells have them, and why?**

<details><summary>Answer</summary>

A second supply pin, beside the cell's primary supply, for the part of the cell that must work on another rail:
- **Retention flops:** the balloon latch on the always-on rail.
- **Isolation cells at `self`:** the clamp on the always-on rail.
- **Low-to-high shifters:** the input stage on the low rail.
- **AON buffers:** the always-on rail.
- **Switch cells:** an input rail and an output rail.

P&R must route these pins to the right nets, and CLP on the physical netlist checks them.

</details>

**Q14.4 (medium) Why does synthesis write out a new UPF? Which UPF does each later step use?**

<details><summary>Answer</summary>

The netlist now **contains** the isolation, level-shifter and retention cells, and their supply connections. The implementation UPF describes that reality, so that later tools do not try to insert cells again and can check the real connections.
- **RTL simulation and the golden side of LEC** use the golden UPF.
- **P&R, gate-level simulation, CLP on the netlist and the revised side of LEC** use the implementation UPF.

LEC and CLP confirm that the two are consistent.

</details>

**Q14.5 (tricky) P&R buffered `pmu__dsp__iso_en` with normal buffers placed inside PD_DSP's region. What happens? How is it caught and prevented?**

<details><summary>Answer</summary>

**What happens:** when PD_DSP switches off, those buffers lose power, so the isolation enable after them becomes X or floats, exactly when the clamps are needed. The PD_DSP outputs leak garbage into PD_TOP.

**Caught by:**
- **CLP**: "isolation enable driven through a switchable domain", or "always-on net buffered by non-always-on cells"
- **Gate-level power-aware simulation**

**Prevented by:**
- isolation at `parent`, so `iso_en` never enters PD_DSP
- the tool's always-on net handling, which uses AON buffers
- marking such nets as always-on
- running CLP after every netlist change

</details>

**Q14.6 (tricky) Synthesis reports that it could not insert a level shifter on some crossings. What do you do?**

<details><summary>Answer</summary>

**Do not continue.** A skipped shifter is a silicon bug that CLP will flag at sign-off anyway, only later and at a higher cost.
1. Read which rule and which crossings were skipped.
2. Check the candidate library cells:
   - their **voltage ranges** (input and output)
   - their direction (LH or HL)
   - their allowed location
   - the library binding of the domain
   - whether they are marked `dont_use`
3. Check the rule itself: `-location`, `-applies_to`, the domains, and the power states.
4. Fix the UPF or the library setup, commit again until it is clean, then confirm with CLP.

</details>

<br>

---

<a id="s15"></a>

## 15. 🔍 Verification: power-aware simulation, SVA, CLP and LEC

> **🏠 House analogy:** Three different checks.
> 1. **A rehearsal day** (power-aware simulation): live in the house and switch the guest room off and on many times, watching that nothing strange happens.
> 2. **The building inspector** (CLP) walks every door with the blueprint and the code book, without switching anything on. Is there a guard on every door that needs one? Is he powered from the hall? Does he hold the right sign? Is there an interpreter where the voltages differ?
> 3. **The final walk-through** (LEC) compares the built house with the drawing, light by light.

> **📱 Real chip:** A classic silicon bug: an isolation enable was buffered through the switchable domain.
> - It passed plain RTL simulation, which has no UPF.
> - In silicon, the clamps let go as soon as the domain powered down, and garbage reached the interconnect.
> - A static low-power check of the netlist flags this in seconds. That is why every tape-out runs CLP.

### 15.1 💡 Concept in brief

| Check | How | Catches | Misses |
|---|---|---|---|
| **Power-aware simulation** | RTL or gates + UPF + testbench; the off domain is corrupted; ISO, LS, retention and switches are modelled | sequence bugs, wrong clamp values under real traffic, missing restore, software/PMU protocol, X leaks in the tested scenarios | states and paths the tests never reach |
| **Assertions (SVA)** | rules on the PMU signals, checked every cycle (in simulation or formal) | order violations, at the exact cycle | only the rules you wrote |
| **CLP** (static) | design + UPF + libraries, **no tests** | missing, extra or wrong ISO/LS/retention; enables from the wrong domain; wrong supplies; illegal voltages; in **every** legal state | timing and sequencing (dynamic behaviour) |
| **LEC with power intent** | golden vs revised, each with its UPF | synthesis or P&R changed the function or an LP control (an inverted enable, swapped switch enables) | intent errors that exist on both sides |

### 15.2 🔍 In detail

**What a power-aware simulator adds:**
- When a supply set goes OFF (`-simstate CORRUPT`), all registers and outputs of the domain go **X**.
- Isolation outputs take the clamp value while the enable is active.
- Retention: copy on save, hold while off, copy back on restore. Non-retained registers stay X.
- Switches: the output supply follows the `-on_state` / `-off_state` expressions; the ack follows `-ack_port`.
- The testbench drives the top supply ports with the UPF package:

```systemverilog
import UPF::*;
initial begin
  supply_on ("VDD",  1.0);
  supply_on ("VDDL", 0.8);
  supply_on ("VSS",  0.0);
end
```

**Power-aware coverage** you should close:
- every power state and every legal transition
- wake during power-down (abort)
- back-to-back sleep and wake
- reset while off
- a long and a short off time
- traffic in flight when sleep is requested

**X-optimism.** RTL `if (X)` takes the else branch, so missing isolation can pass (the experiment in [§6.3](#s6)). Counter it with:
- assertions on the crossings: `!$isunknown(...)` while the receiver is on
- the simulator's X-propagation modes
- gate-level power-aware simulation

**What CLP checks:**
- **Library:** do the LP cells' Liberty attributes agree with their use?
- **Intent quality:** rules that match nothing, conflicting rules, missing supplies.
- **Structure:** is every needed ISO/LS/retention cell present, on the right supplies, with legal voltages, with its enable from an always-on source? CLP traces through buffers and inverters.
- **Rules:** isolation clamp value and enable polarity, retention control polarity, switch enable connections, and your own rules (for example "every OFF → ON crossing is isolated").
- **On the physical netlist:** the real power-pin connections.

**What power-aware LEC adds:**
- Both sides read their power intent.
- The golden RTL gets isolation inserted exactly as the rules say, so both sides carry it.
- There are extra compare points: isolation enables, retention controls, switch enables.
- Examples of what it catches:
  - P&R replaced a buffer on `sw_en` with an inverter
  - synthesis isolated a different point than the rule intended

**Typical bugs and what catches them:**

| Bug | Caught by |
|---|---|
| No isolation on a new PD_DSP output | **CLP**; PA-sim only with X checks on that port |
| Clamp 0 on an active-low reset | PA-sim (the always-on block resets on power-down); CLP clamp rules |
| `iso_en` from the switchable domain, or through normal buffers in it | **CLP** |
| PMU releases isolation before restore | **SVA** `a_release_after_rst`; PA-sim |
| Save while the clock is still running | **SVA** `a_save_safe` |
| No library cell for a level shifter | synthesis warning; **CLP** |
| A register not mapped to a retention flop | synthesis report; **CLP** retention check |
| P&R swapped the switch-enable buffer for an inverter | **LEC** (power-aware); CLP |
| An RTL net renamed, so the UPF points at nothing | tool "unresolved object" error; the script below |
| The switch chain broken in layout, so the ack never comes | PMU **timeout**; gate-level PA-sim; physical CLP |

<a id="s15-script"></a>

**A small script for the RTL ↔ UPF link** (the JD's Perl/Python part). It checks that every control net named in the UPF exists in the RTL scope:

```python
#!/usr/bin/env python3
# upf_net_check.py : does every control net named in the UPF exist in the RTL scope?
#   usage : python3 upf_net_check.py soc.upf soc_top.v
#   (the UPF is loaded at the scope of soc_top, so its nets must be declared there)
import re
import sys

UPF_OPTS = ('isolation_signal', 'save_signal', 'restore_signal', 'control_port', 'ack_port')


def upf_nets(text):
    """Return (option, net) for every control net the UPF points at."""
    text  = re.sub(r'#.*', '', text)                       # drop comments
    found = []
    for opt, val in re.findall(r'-(' + '|'.join(UPF_OPTS) + r')\s+(\{[^}]*\}|\S+)', text):
        words = val.strip('{}').split()
        if opt in ('control_port', 'ack_port'):
            found.append((opt, words[1]))                  # {port_name net_name ...}
        else:
            found.append((opt, words[0]))                  # net   or   {net sense}
    return found


def rtl_names(text):
    """Return every port / wire / reg name declared in a Verilog file."""
    text = re.sub(r'//.*', '', text)                       # drop comments
    decl = r'\b(?:input|output|inout|wire|reg)\b(?:\s+(?:wire|reg))?(?:\s*\[[^\]]*\])?\s+(\w+)'
    return set(re.findall(decl, text))


def main():
    upf_file, rtl_file = sys.argv[1], sys.argv[2]
    nets  = upf_nets(open(upf_file).read())
    names = rtl_names(open(rtl_file).read())
    bad   = 0
    print(f'{"UPF option":<18}{"net":<20}in {rtl_file.split("/")[-1]}')
    for opt, net in nets:
        ok   = net in names
        bad += not ok
        print(f'{opt:<18}{net:<20}{"OK" if ok else "MISSING"}')
    print(f'missing: {bad}')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
```

The output on this chip, then on a copy where `pmu__dsp__iso_en` was renamed in the RTL:

```text
UPF option        net                 in soc_top.v
control_port      pmu__psw__sw_en     OK
ack_port          psw__pmu__ack       OK
isolation_signal  pmu__dsp__iso_en    OK
save_signal       pmu__dsp__save      OK
restore_signal    pmu__dsp__restore   OK
missing: 0

UPF option        net                 in soc_top_renamed.v
control_port      pmu__psw__sw_en     OK
ack_port          psw__pmu__ack       OK
isolation_signal  pmu__dsp__iso_en    MISSING
save_signal       pmu__dsp__save      OK
restore_signal    pmu__dsp__restore   OK
missing: 1
```

The same idea as a Perl one-liner, listing every domain and strategy in a UPF:

```bash
perl -ne 'print "$1  $2\n" if /^\s*(create_power_domain|create_power_switch|set_isolation|set_level_shifter|set_retention)\s+(\w+)/' soc.upf
```

### 15.3 🧾 RTL: the sequence rules as assertions

```systemverilog
// pmu_sva : the power-sequence rules as assertions, bound to pmu_fsm
module pmu_sva(
  input logic clk     ,
  input logic reset_n ,
  input logic clk_en  ,
  input logic iso_en  ,
  input logic save    ,
  input logic restore ,
  input logic sw_en   ,
  input logic ack
);
  default clocking cb @(posedge clk); endclocking   // every rule is sampled at the rising edge
  // "disable iff" is written in each rule: not every tool supports "default disable iff"

  // the switches may open only while the outputs are clamped
  a_iso_before_off   : assert property (disable iff (!reset_n) $fell(sw_en) |-> iso_en);
  // save only with the clock stopped, outputs clamped, power still on
  a_save_safe        : assert property (disable iff (!reset_n) save |-> !clk_en && iso_en && sw_en);
  // restore only with the supply good and the outputs still clamped
  a_restore_safe     : assert property (disable iff (!reset_n) restore |-> ack && iso_en);
  // the clamps are released only right after a restore
  a_release_after_rst: assert property (disable iff (!reset_n) $fell(iso_en) |-> $past(restore));
  // never run the clock while the outputs are clamped
  a_no_clk_while_iso : assert property (disable iff (!reset_n) !(clk_en && iso_en));
endmodule

bind pmu_fsm pmu_sva u_sva(
  .clk     (clk                ),
  .reset_n (reset_n            ),
  .clk_en  (pmu__dsp__clk_en   ),
  .iso_en  (pmu__dsp__iso_en   ),
  .save    (pmu__dsp__save     ),
  .restore (pmu__dsp__restore  ),
  .sw_en   (pmu__psw__sw_en    ),
  .ack     (psw__pmu__ack      )
);
```

- `bind` attaches the checker to every `pmu_fsm` without touching its RTL.
- The same properties can be proven with a **formal** tool, for every input sequence, not just the tests.
- The last rule (`a_no_clk_while_iso`) is a rule of **this** design. A PMU that runs the clock before releasing isolation would drop it.
- `disable iff` is written in every rule. The standard also allows one `default disable iff` line, but Verilator 5.020 rejects it.

**Run in Verilator 5 (`--assert`), bound to `pmu_fsm`, two sleep/wake cycles per run:**

| Run | What fired |
|---|---|
| Correct PMU | nothing (0 failures) |
| Clamps never on (`iso_en` stuck at 0) | `a_save_safe` at the save pulse, `a_iso_before_off` when the switches open, `a_restore_safe` at the restore pulse |
| Clamps released one cycle early, before the restore pulse | `a_restore_safe` and `a_release_after_rst`, in the same cycle |
| Clock restarted while the outputs are still clamped | `a_no_clk_while_iso`, every cycle until the clamps go |

### 15.4 🔌 UPF and tool scripts

The UPF is the **input** of every check. `-simstate` ([§9](#s9)) tells the simulator how to corrupt.

**CLP, static check of the synthesized netlist.** Conformal in Tcl mode; options vary by version:

```tcl
read_library      -liberty lib_1v0.lib lib_0v8.lib lp_cells.lib
read_design       -verilog soc_top.vg
read_power_intent -1801 soc_impl.upf
commit_power_intent
analyze_power_domain
report_rule_check -verbose
```

**Power-aware LEC, RTL vs netlist:**

```tcl
read_design       -golden  -verilog {pmu_fsm.v icg_cell.v dsp_blk.v soc_top.v}
read_design       -revised -verilog soc_top.vg
read_power_intent -golden  -1801 soc.upf
read_power_intent -revised -1801 soc_impl.upf
commit_power_intent -golden -insert_isolation
commit_power_intent -revised
set_system_mode   lec
add_compared_points -all
compare
report_verification
```

### 15.5 ❓ Interview questions

**Q15.1 (basic) What does a power-aware simulator do that a normal simulator does not?**

<details><summary>Answer</summary>

It reads the UPF and models power. It:
- corrupts the registers and outputs of a domain to X when its supply is off
- applies the isolation clamps when the enables are active
- performs retention save and restore
- models the switches and their ack
- tracks supply states and voltages

It flags illegal power states and X reaching powered logic. A normal simulator assumes everything is always powered.

</details>

**Q15.2 (basic) What does CLP check?**

<details><summary>Answer</summary>

Statically, with no tests, it checks the design against the UPF and the libraries:
- isolation and level shifters present where needed (and not where not needed)
- correct clamp values and enable polarities
- enables driven from always-on logic
- cells on the right supplies with legal voltages
- retention cells and their controls
- switch connections
- consistency of the intent itself
- on a physical netlist, the real power-pin connections

It covers **every legal power state**.

</details>

**Q15.3 (medium) Why do you need both CLP and power-aware simulation?**

<details><summary>Answer</summary>

**CLP** is exhaustive over **structure**: every crossing, every state. But it cannot see **behaviour over time**:
- the order of the sequence
- whether software waits for the ack
- whether the right value is restored

**Power-aware simulation** checks behaviour and protocol, but only in the scenarios the tests reach.

A missing isolation on a rarely used port is CLP's job. Releasing isolation one cycle before the restore is simulation's (and SVA's) job.

</details>

**Q15.4 (medium) Why is plain LEC not enough after synthesis? What does power-aware LEC add?**

<details><summary>Answer</summary>

The netlist contains isolation, retention and switch-control logic that the RTL never wrote, so a naive comparison either fails or ignores those cells.

**Power-aware LEC:**
- reads the intent on both sides
- inserts isolation into the golden model as the rules say
- adds **compare points for the low-power controls** (isolation enables, retention controls, switch enables)

It catches implementation changes that break them, such as an inverted enable or swapped chain connections.

</details>

**Q15.5 (tricky) PA-sim, CLP and LEC are all clean, but silicon sometimes fails to wake up. Where do you look?**

<details><summary>Answer</summary>

Things none of these checks model well:
1. **Analog timing:** the ack arrives before the rail is really stable (the restore happens too early), or the settle delay is too short at some voltage or temperature.
2. **Rush current:** the power-up droops the always-on supply and upsets the PMU or other logic. Check the dynamic IR analysis of the power-up and the chain order.
3. **Asynchronous wake inputs** (interrupts, other clock domains) not synchronized into the PMU: a metastable or missed request.
4. **Scenarios never simulated:** wake during power-down, very short off times, reset during a transition.
5. **Retention at low voltage:** the balloon latch loses data at the retention voltage and temperature.
6. **Software:** the driver does not wait for the status, or reprograms the block before power-up completes.

</details>

<br>

---

<a id="s16"></a>

## 16. 🧾 Everything together: full UPF, memory sheet, rapid fire

### 16.1 🔌 The full UPF for the example chip

```tcl
# ============================================================
# soc.upf : power intent for soc_top (IEEE 1801-2013, UPF 2.1 style)
#   PD_TOP : always on, 1.0 V  (u_pmu, u_dsp_icg, result register)
#   PD_DSP : switchable, 0.8 V (u_dsp)
#   The only link to the RTL is the net names: pmu__* and psw__pmu__ack
# ============================================================
upf_version 2.1

# ---- 1. supply ports and supply nets ------------------------------
create_supply_port VDD                  ;# 1.0 V pin, always on
create_supply_port VDDL                 ;# 0.8 V pin, always on (feeds the switch and the retention latches)
create_supply_port VSS

create_supply_net  VDD
create_supply_net  VDDL
create_supply_net  VDDL_SW              ;# 0.8 V after the switch = PD_DSP's rail
create_supply_net  VSS

connect_supply_net VDD  -ports VDD
connect_supply_net VDDL -ports VDDL
connect_supply_net VSS  -ports VSS

# ---- 2. supply sets (power + ground bundled) ----------------------
create_supply_set SS_AON  -function {power VDD}     -function {ground VSS}
create_supply_set SS_LAON -function {power VDDL}    -function {ground VSS}
create_supply_set SS_DSP  -function {power VDDL_SW} -function {ground VSS}

# ---- 3. power domains ---------------------------------------------
create_power_domain PD_TOP -elements {.}     -supply {primary SS_AON}
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_DSP}

# ---- 4. power switch: VDDL -> VDDL_SW, controlled by the PMU ------
create_power_switch SW_DSP -domain PD_DSP \
    -input_supply_port  {vin   VDDL} \
    -output_supply_port {vout  VDDL_SW} \
    -control_port       {sw_en pmu__psw__sw_en} \
    -ack_port           {ack   psw__pmu__ack {sw_en}} \
    -on_state           {on_s  vin {sw_en}} \
    -off_state          {off_s {!sw_en}}

# ---- 5. isolation: PD_DSP outputs clamp to 0, cells sit in PD_TOP -
set_isolation iso_dsp_out -domain PD_DSP \
    -applies_to           outputs \
    -clamp_value          0 \
    -isolation_signal     pmu__dsp__iso_en \
    -isolation_sense      high \
    -isolation_supply_set SS_AON \
    -location             parent

# ---- 6. level shifters --------------------------------------------
set_level_shifter ls_dsp_out -domain PD_DSP -applies_to outputs -rule low_to_high -location parent
set_level_shifter ls_dsp_in  -domain PD_DSP -applies_to inputs  -rule high_to_low -location self

# ---- 7. retention: every flop of PD_DSP, latch on the 0.8 V AON rail
set_retention ret_dsp -domain PD_DSP \
    -retention_supply_set SS_LAON \
    -save_signal          {pmu__dsp__save    high} \
    -restore_signal       {pmu__dsp__restore high}

# ---- 8. power states ----------------------------------------------
add_power_state SS_AON \
    -state {ON  -supply_expr {power == `{FULL_ON, 1.0} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}
add_power_state SS_LAON \
    -state {ON  -supply_expr {power == `{FULL_ON, 0.8} && ground == `{FULL_ON, 0.0}} -simstate NORMAL}
add_power_state SS_DSP \
    -state {ON  -supply_expr {power == `{FULL_ON, 0.8} && ground == `{FULL_ON, 0.0}} -simstate NORMAL} \
    -state {OFF -supply_expr {power == `{OFF}}                                     -simstate CORRUPT}

add_power_state PD_DSP -domain \
    -state {RUN   -logic_expr {SS_DSP == ON}} \
    -state {SLEEP -logic_expr {SS_DSP == OFF}}

add_power_state PD_TOP -domain \
    -state {ALL_ON  -logic_expr {SS_AON == ON && SS_LAON == ON && PD_DSP == RUN}} \
    -state {DSP_OFF -logic_expr {SS_AON == ON && SS_LAON == ON && PD_DSP == SLEEP}}
```

**Read it as 8 questions** (this is how to rebuild it from memory in an interview):
1. What supplies come in? (ports, nets)
2. How are they bundled? (supply sets)
3. Which logic is on which supply? (domains)
4. How is the switchable supply made? (switch)
5. What protects the OFF → ON outputs? (isolation)
6. What fixes the voltage differences? (level shifters)
7. What must survive power-off? (retention)
8. Which combinations are legal? (power states)

### 16.2 🧾 Who writes what, on one screen

| Technique | RTL (you) | UPF | Tool |
|---|---|---|---|
| Power gating | PMU FSM: `sw_en` flop, wait on `ack` | `create_power_switch`, domains | P&R places the switches |
| Isolation | `iso_en` flop in the always-on PMU | `set_isolation` | synthesis inserts the cells |
| Level shifting | nothing (clean ports) | `set_level_shifter` | synthesis inserts the cells |
| Retention | `save` / `restore` pulse flops | `set_retention` | synthesis maps the flops |
| Power states | the PMU moves between them | `add_power_state` / PST | all tools read them |
| Clock gating | ICG instance + enable, or `if (en) ... else hold` | — | synthesis auto-inserts ICGs |
| Operand isolation | hold registers on unit inputs | — | — |
| Multi-Vt | give slack | — | synthesis / P&R swap Vt |
| DVFS | controller FSM (V before f up, f before V down) | voltage states, LS `-rule` | PMIC, PLL, sign-off per OPP |

**RTL rules for a low-power design:**
1. Each block that switches separately is its **own instance**.
2. The PMU, its clock gate and every control source are in the **always-on** domain.
3. Every control is a **flop output**: no decoded or glitchy enables.
4. Control net **names are stable**, with no logic between the PMU and the cells.
5. **Sequence:** clock off → isolate → save → switch off; switch on → restore → release → clock on.
6. **Wait on acks and status**, with timeouts; requests are levels or latched.
7. **Quiesce** bus traffic before isolating.
8. Non-retained flops are **reset** after power-up; the reset never hits a restored flop.
9. Use the **library ICG** (or `if (en) ... else hold`), never `clk & en`.
10. Hold the inputs of big idle units (**operand isolation**); keep memories in sleep when idle.

<a id="s16-memory"></a>

### 16.3 🧠 Memory sheet

```text
 P = αCV²f + V·I_leak         clock gating → α   DVFS → V, f   power gating / HVT → leakage
 Halving f alone: same dynamic energy per task (and more leakage energy).  Lowering V: energy × V².
 Down: CLOCK OFF → ISOLATE → SAVE → SWITCH OFF (wait ack=0)
 Up  : SWITCH ON (wait ack=1) → RESTORE → RELEASE ISO → CLOCK ON      (mirror image)
 Isolation = OFF→ON crossings · clamp = the inactive value (valid 0, reset_n 1) · supply always on
 Iso enable from the ALWAYS-ON domain · location parent = no extra routing
 Level shifter = voltage difference · LH needs both supplies · OFF + low→high → ELS · DVFS flip → -rule both
 Retention: balloon latch on the unswitched rail · save: clock stopped, power on · restore: ack=1, clock stopped
 Retain only architectural state; reset the rest after power-up
 Power states: the tool inserts ISO where SOME legal state has driver OFF and receiver ON
 ICG = latch (open while clk low) + AND · glitch-free · CG setup check is tight (ICG near the root)
 DVFS: V up then f up · f down then V down · wait on REAL status (v_high, f_high)
 UPF finds RTL by NET NAME at its scope · RTL never contains ISO / LS / retention / switch cells
 PA-sim = behaviour in the tests · CLP = structure in all states · LEC = netlist ≡ RTL with the intent
 RTL sim can hide a missing isolation: if (X) takes the else branch (X-optimism)
```

### 16.4 🎯 The job description, mapped to this guide

| JD point | Where |
|---|---|
| Verilog/SystemVerilog RTL | `pmu_fsm` ([§5](#s5)), `icg_cell` ([§10](#s10)), `mul_opiso` ([§11](#s11)), `dvfs_ctrl` and `clk_mux_gf` ([§13](#s13)), `pmu_sva` ([§15](#s15)) |
| UPF and RTL ownership | [§2](#s2) (the name link), [§3](#s3)–[§9](#s9), [§16.1](#s16) |
| Conformal Low Power | [§15](#s15) (what CLP checks, the dofile, the bug table) |
| Logic design with timing/power trade-offs | [§10](#s10) (CG setup check), [§11](#s11) (operand isolation), [§12](#s12) (multi-Vt) |
| Low-power micro-architecture: power gating, DVFS/MSV, clock gating | [§4](#s4)–[§8](#s8), [§13](#s13), [§7](#s7), [§10](#s10) |
| Physical implementation with power intent | [§14](#s14) |
| Perl/Python scripting | [§15 script](#s15-script) |
| Power architecture, RTL → physical | [§2](#s2), [§9](#s9), [§14](#s14), [§16.2](#s16) |

### 16.5 ⚡ Rapid fire (answer in one breath)

| # | Question | Answer |
|:--:|---|---|
| 1 | Which term of αCV²f does clock gating cut? | α |
| 2 | Does halving f save energy per task? | No, only power; energy per operation is αCV² |
| 3 | What removes leakage of an idle block? | Power gating |
| 4 | Header or footer: which is common? | Header (PMOS), one common ground |
| 5 | What does the ack mean? | The last switch in the chain is on (or off) |
| 6 | First step of power-down? | Stop the clock |
| 7 | Last step of power-up? | Start the clock |
| 8 | Isolation before or after the switch opens? | Before |
| 9 | Release isolation before or after restore? | After |
| 10 | Clamp value for an active-low reset? | 1 |
| 11 | Who drives the isolation enable? | An always-on flop (the PMU) |
| 12 | Isolation needed for ON → OFF signals? | No |
| 13 | Level shifter needed for same-voltage domains? | No |
| 14 | Supplies of a low-to-high shifter? | Both (input and output side) |
| 15 | Off + low → high crossing: which cell? | Enable level shifter (ELS) |
| 16 | Retention latch supply? | The always-on (unswitched) rail |
| 17 | Clock state during save/restore? | Stopped, usually low |
| 18 | `-simstate CORRUPT` means? | Registers and outputs go X |
| 19 | Why is the ICG latch open while clk is low? | So `en` is frozen during the high phase: no glitch |
| 20 | Why is the CG setup check tight? | The ICG's clock is early, the enable's launch clock is late |
| 21 | Operand isolation saved how much here? | ~74 % of the multiplier's input toggles |
| 22 | HVT vs LVT? | HVT slow and low leakage; LVT fast and leaky |
| 23 | DVFS speed-up order? | Voltage first, then frequency |
| 24 | How does UPF find an RTL net? | By name, at the UPF's scope |
| 25 | What catches a missing isolation with no test? | CLP |

<br>

---

<a id="s17"></a>

## 17. 🧰 Miscellaneous: PMU gaps, clock crossing, clock switching and dividers

> **🏠 House analogy:**
> - **The house manager's checklist, improved.** What if the owner phones "turn it back on!" while the manager is halfway through switching the guest room off? What if the fuse-box lamp never lights? §17.1 adds those answers to the checklist.
> - **Two conveyor belts.** A fast belt (200 MHz) brings boxes and a slower belt (150 MHz) takes them away. Put every second box on a side tray (demux into two lanes), carry trays across the gap (the FIFO), and unload each tray box by box (merge). The fast belt must pause now and then, or the boxes pile up. That's §17.2.
> - **Changing the metronome.** Switching the tempo mid-beat makes one half beat (a glitch). Finish the current beat, pause, then start the new tempo (§17.3).
> - **Making slower metronomes from one master** is the divider (§17.4).

> **📱 Real chip:** A phone SoC has a few PLLs and many divided clocks. A CPU cluster moves between operating points with a glitch-free mux (§17.3), its data reaches a bus that runs on another clock through FIFOs (§17.2), and its power controller must cope with an interrupt that arrives in the middle of a power-down (§17.1).

Each part has the concept, a diagram, RTL in the style of this guide, the simulation results and real waveforms. All waveforms come from Icarus Verilog runs of the code shown.

<a id="s17-1"></a>

### 17.1 🔁 The PMU FSM of §5, with its four gaps closed

`pmu_fsm` (§5.3) is right for the simple case: a sleep request, a long off time, a wake request. It has four gaps.

| Gap | What happens in `pmu_fsm` | The fix in `pmu_fsm_adv` |
|---|---|---|
| **1. Wake arrives while powering down** | `wake_req` is looked at only in `S_OFF`. A pulse is lost and the block stays off. | Before the switches move: **undo** the steps already done (cheap). After the switches start opening: **finish the switch-off**, then come straight back up, with restore. |
| **2. Sleep arrives while powering up** | `sleep_req` is looked at only in `S_ON`. The block powers up and stays on. | **Finish the switch-on** (wait ack = 1), then go straight back down. No restore and no release: the block is still isolated with its clock off. |
| **3. A request pulse arrives while the FSM is busy** | Lost (both gaps above are special cases of this). | Requests only move a **target register** `want_on` (wake → 1, sleep → 0, last one wins). The FSM compares where it is with where it should be. |
| **4. The switch ack never comes** | The FSM waits in `S_SW_ON` or `S_SW_OFF` forever. Software sees nothing. | A **timeout** counter on both ack waits → `S_ERR`: clock off, isolated, switches off, `err` = 1. Software clears it with `err_clr`. |

Two things production PMUs also need are added too:
- **Bus quiesce** (`idle_req` / `idle_ack`) before the clock stops ([Q5.6](#s5)).
- **Domain reset** for the flops that are not retained: asserted with the switch-off, released after power is good and **before** restore, so the reset never hits a restored flop.

![pmu_fsm_adv states: top row powers down, bottom row powers up, dashed arrows are the gap fixes](misc-figures/d_fsm.svg)

**The "point of no return".** The obvious abort for gap 1 is `S_SW_OFF → S_SW_ON`: close the switches again at once. I simulated that first, and it **failed**:
- the switches are a daisy chain; the ack comes from the **last** switch
- after a quick off-then-on, the ack was still 1 from **before** (a stale ack)
- so the PMU restored and released isolation while the rail was still falling: 1 cycle of "rail not good while not isolated", 1 restore without power, 3 wrong retained values

So once the switches start moving, the PMU **finishes that move** and only then reverses. That costs a few cycles, which is nothing next to a power-up.

> [!IMPORTANT]
> A direct `S_SW_OFF → S_SW_ON` abort is only safe if the ack **cannot be stale**: the switch controller must clear its "done" every time a new request arrives. That's the same rule as the DVFS controller's fresh status ([§13.2](#s13)).

#### The RTL: `pmu_fsm_adv.v`

Same style as `pmu_fsm`: the FSM picks `SET / CLR / HOLD` for each control, and every control wire is a flop output.

```verilog
// ============================================================
// pmu_fsm_adv : pmu_fsm (§5.3) with the four gaps closed
//   Gap 1 : wake arrives while powering DOWN  -> undo the cheap steps, or finish
//           the switch-off and come straight back up
//   Gap 2 : sleep arrives while powering UP   -> finish the switch-on, go straight back down
//   Gap 3 : a one-cycle request arrives while the FSM is busy
//           -> never lost: requests only move a target register (want_on)
//   Gap 4 : the switch ack never comes        -> timeout, S_ERR, stay safe
//   Also  : bus quiesce handshake before the clock stops (idle_req / idle_ack)
//           domain reset for the flops that are NOT retained
//   Style : same as pmu_fsm. The FSM picks SET / CLR / HOLD per control,
//           and every control wire is a flop output (cannot glitch).
// ============================================================
module pmu_fsm_adv #(
  parameter ACK_LIMIT = 8'd20                  // cycles to wait for the switch ack
)(
//---------------------------------------------------------------------------
//System signals (always-on clock and chip reset)
  input  wire reset_n                      ,
  input  wire clk                          ,

//---------------------------------------------------------------------------
//Requests from software: one-cycle pulses are fine now
  input  wire cpu__pmu__sleep_req          ,
  input  wire cpu__pmu__wake_req           ,
  input  wire cpu__pmu__err_clr            ,   // software clears an error

//---------------------------------------------------------------------------
//Handshakes
  input  wire dsp__pmu__idle_ack           ,   // 1 = DSP has no transaction in flight
  input  wire psw__pmu__ack                ,   // 1 = PD_DSP supply is really up

//---------------------------------------------------------------------------
//Controls to PD_DSP (UPF strategies point at these nets by name)
  output wire pmu__dsp__idle_req           ,   // 1 = please stop and drain the bus
  output wire pmu__dsp__clk_en             ,   // -> ICG
  output wire pmu__dsp__iso_en             ,   // -> set_isolation
  output wire pmu__dsp__save               ,   // -> set_retention (pulse)
  output wire pmu__dsp__restore            ,   // -> set_retention (pulse)
  output wire pmu__dsp__rst_n              ,   // -> reset of the NON-retained flops
  output wire pmu__psw__sw_en              ,   // -> create_power_switch

//---------------------------------------------------------------------------
//Status to software
  output wire pmu__cpu__on                 ,   // 1 = PD_DSP is running
  output wire pmu__cpu__err                    // 1 = switch ack timed out
);

  //_sel codes
  localparam CLR  = 2'b00;   // drive 0
  localparam SET  = 2'b01;   // drive 1
  localparam HOLD = 2'b10;   // keep

  //States (the ten of pmu_fsm + S_QUIESCE, S_RST_OFF, S_ERR)
  localparam S_ON      = 4'd0;    // running; leave when want_on = 0
  localparam S_QUIESCE = 4'd1;    // down 0: ask the DSP to drain the bus; wait idle_ack
  localparam S_CLK_OFF = 4'd2;    // down 1: stop the clock
  localparam S_ISO_ON  = 4'd3;    // down 2: clamp the outputs
  localparam S_SAVE    = 4'd4;    // down 3: save pulse
  localparam S_SW_OFF  = 4'd5;    // down 4: reset on + switches open; wait ack = 0
  localparam S_OFF     = 4'd6;    // off; leave when want_on = 1
  localparam S_SW_ON   = 4'd7;    // up 1  : switches close; wait ack = 1
  localparam S_RST_OFF = 4'd8;    // up 2  : release the domain reset
  localparam S_RESTORE = 4'd9;    // up 3  : restore pulse
  localparam S_ISO_OFF = 4'd10;   // up 4  : release the clamps
  localparam S_CLK_ON  = 4'd11;   // up 5  : restart the clock
  localparam S_ERR     = 4'd12;   // ack timed out: safe settings, wait for err_clr

  reg [3:0] current_state, next_state;

  reg [1:0] idle_req_sel, clk_en_sel, iso_en_sel, save_sel, restore_sel;
  reg [1:0] rst_n_sel, sw_en_sel, on_sel, err_sel;

  reg       want_on_R  ;          // the TARGET: 1 = software wants PD_DSP on
  reg [7:0] ack_tmr_R  ;          // cycles spent waiting for the ack
  reg       idle_req_R, clk_en_R, iso_en_R, save_R, restore_R;
  reg       rst_n_R, sw_en_R, on_R, err_R;

  wire      ack_timeout = (ack_tmr_R == ACK_LIMIT);

  // -------------------- Gap 3: requests move a target, they are never "missed" --------------------
  //Want_On_Logic : last request wins; a pulse in ANY state is remembered
  always @(posedge clk) begin
    if(!reset_n)                    want_on_R <= 1'b1;            // PD_DSP starts ON
    else begin
           if(cpu__pmu__wake_req)   want_on_R <= 1'b1;
      else if(cpu__pmu__sleep_req)  want_on_R <= 1'b0;
      else if(current_state == S_ERR)
                                    want_on_R <= 1'b0;            // after an error, software must ask again
      else                          want_on_R <= want_on_R;       // hold
    end
  end

  // -------------------- Control path ------------------------
  always @(posedge clk) begin
    if(!reset_n) current_state <= S_ON;
    else         current_state <= next_state;
  end

  always @(*) begin
    //defaults: every control holds, pulses and error are 0
    idle_req_sel = HOLD;  clk_en_sel = HOLD;  iso_en_sel = HOLD;
    save_sel     = CLR;   restore_sel = CLR;  rst_n_sel  = HOLD;
    sw_en_sel    = HOLD;  on_sel      = HOLD; err_sel    = CLR;
    next_state   = current_state;
    case (current_state)
      S_ON      : begin
                    idle_req_sel = CLR;
                    on_sel       = SET;                                  // also after an aborted quiesce
                    if (!want_on_R)            next_state = S_QUIESCE;
                  end
      S_QUIESCE : begin
                    idle_req_sel = SET;
                    on_sel       = CLR;
                         if (want_on_R)          next_state = S_ON;        // Gap 1: nothing changed yet
                    else if (dsp__pmu__idle_ack) next_state = S_CLK_OFF;
                  end
      S_CLK_OFF : begin
                    clk_en_sel   = CLR;
                    if (want_on_R)             next_state = S_CLK_ON;    // Gap 1: just restart the clock
                    else                       next_state = S_ISO_ON;
                  end
      S_ISO_ON  : begin
                    iso_en_sel   = SET;
                    if (want_on_R)             next_state = S_ISO_OFF;   // Gap 1: power never dropped
                    else                       next_state = S_SAVE;
                  end
      S_SAVE    : begin
                    save_sel     = SET;
                    if (want_on_R)             next_state = S_ISO_OFF;   // Gap 1: flops still hold their value
                    else                       next_state = S_SW_OFF;
                  end
      S_SW_OFF  : begin
                    rst_n_sel    = CLR;                                  // non-retained flops into reset
                    sw_en_sel    = CLR;
                    //Gap 1, point of no return: once the switches start opening, finish the
                    //power-down (the ack may be stale while the chain is moving). S_OFF then
                    //sees want_on = 1 and powers straight back up, with restore.
                         if (!psw__pmu__ack)   next_state = S_OFF;
                    else if (ack_timeout)      next_state = S_ERR;       // Gap 4
                  end
      S_OFF     : begin
                    if (want_on_R)             next_state = S_SW_ON;
                  end
      S_SW_ON   : begin
                    sw_en_sel    = SET;
                    //Gap 2, point of no return: finish the power-up first (ack = 1), then
                    //go straight back down. No restore, no release: still isolated, clock off,
                    //and the retention latches still hold the saved state.
                         if (psw__pmu__ack && want_on_R)  next_state = S_RST_OFF;
                    else if (psw__pmu__ack)               next_state = S_SW_OFF;
                    else if (ack_timeout)                 next_state = S_ERR;   // Gap 4
                  end
      S_RST_OFF : begin
                    rst_n_sel    = SET;
                    next_state   = S_RESTORE;
                  end
      S_RESTORE : begin
                    restore_sel  = SET;
                    next_state   = S_ISO_OFF;
                  end
      S_ISO_OFF : begin
                    iso_en_sel   = CLR;
                    next_state   = S_CLK_ON;
                  end
      S_CLK_ON  : begin
                    clk_en_sel   = SET;
                    idle_req_sel = CLR;
                    on_sel       = SET;
                    next_state   = S_ON;       // if want_on fell meanwhile, S_ON starts the next power-down
                  end
      S_ERR     : begin                       // Gap 4: safe and visible
                    clk_en_sel   = CLR;
                    iso_en_sel   = SET;
                    rst_n_sel    = CLR;
                    sw_en_sel    = CLR;
                    on_sel       = CLR;
                    err_sel      = SET;
                    if (cpu__pmu__err_clr)     next_state = S_OFF;
                  end
      default   : begin                       // illegal state: safe settings, then the error path
                    clk_en_sel   = CLR;
                    iso_en_sel   = SET;
                    next_state   = S_ERR;
                  end
    endcase
  end

  // -------------------- Datapath --------------------
  //Ack_Timer_Logic : counts only while waiting for the ack, restarts on every state change
  always @(posedge clk) begin
    if(!reset_n)                              ack_tmr_R <= 8'd0;
    else if(next_state != current_state)      ack_tmr_R <= 8'd0;
    else if(((current_state == S_SW_OFF) || (current_state == S_SW_ON)) && !ack_timeout)
                                              ack_tmr_R <= ack_tmr_R + 8'd1;
    else                                      ack_tmr_R <= ack_tmr_R;
  end

  //One register per control wire: SET / CLR / HOLD
  always @(posedge clk) begin
    if(!reset_n) begin
      idle_req_R <= 1'b0;  clk_en_R <= 1'b1;  iso_en_R <= 1'b0;
      save_R     <= 1'b0;  restore_R <= 1'b0; rst_n_R  <= 1'b1;
      sw_en_R    <= 1'b1;  on_R      <= 1'b1; err_R    <= 1'b0;
    end else begin
      idle_req_R <= (idle_req_sel == SET) ? 1'b1 : (idle_req_sel == CLR) ? 1'b0 : idle_req_R;
      clk_en_R   <= (clk_en_sel   == SET) ? 1'b1 : (clk_en_sel   == CLR) ? 1'b0 : clk_en_R;
      iso_en_R   <= (iso_en_sel   == SET) ? 1'b1 : (iso_en_sel   == CLR) ? 1'b0 : iso_en_R;
      save_R     <= (save_sel     == SET) ? 1'b1 : (save_sel     == CLR) ? 1'b0 : save_R;
      restore_R  <= (restore_sel  == SET) ? 1'b1 : (restore_sel  == CLR) ? 1'b0 : restore_R;
      rst_n_R    <= (rst_n_sel    == SET) ? 1'b1 : (rst_n_sel    == CLR) ? 1'b0 : rst_n_R;
      sw_en_R    <= (sw_en_sel    == SET) ? 1'b1 : (sw_en_sel    == CLR) ? 1'b0 : sw_en_R;
      on_R       <= (on_sel       == SET) ? 1'b1 : (on_sel       == CLR) ? 1'b0 : on_R;
      err_R      <= (err_sel      == SET) ? 1'b1 : (err_sel      == CLR) ? 1'b0 : err_R;
    end
  end

  assign pmu__dsp__idle_req = idle_req_R;
  assign pmu__dsp__clk_en   = clk_en_R;
  assign pmu__dsp__iso_en   = iso_en_R;
  assign pmu__dsp__save     = save_R;
  assign pmu__dsp__restore  = restore_R;
  assign pmu__dsp__rst_n    = rst_n_R;
  assign pmu__psw__sw_en    = sw_en_R;
  assign pmu__cpu__on       = on_R;
  assign pmu__cpu__err      = err_R;

endmodule
```

#### What it does, cycle by cycle

**Normal sleep and wake.** Compared with §5.4 there are two new steps: `QUIESCE` (wait for the DSP to drain the bus) and the domain reset (`dom rst_n` goes low with the switch-off, and high again before restore).

![Waveform: normal sleep and wake with quiesce and domain reset](misc-figures/pmu_a.svg)

**Gap 1, late: wake while the switches are opening.** The wake pulse arrives in `SW_OFF`. `want_on` goes to 1 and stays there. The PMU waits for ack = 0 (point of no return), spends one cycle in `OFF`, then powers straight back up and restores the saved 96.

![Waveform: gap 1, wake during switch-off](misc-figures/pmu_b.svg)

**Gap 1, early: wake before anything moved.** The wake arrives during `QUIESCE`. Nothing has changed yet, so the PMU simply drops `idle_req` and returns to `ON`. The clock never stopped, isolation never came on.

![Waveform: gap 1, wake during quiesce](misc-figures/pmu_c.svg)

**Gap 2: sleep while the switches are closing.** The sleep pulse arrives in `SW_ON`. The PMU waits for ack = 1, then goes straight to `SW_OFF`. No restore pulse, and `iso_en` never drops.

![Waveform: gap 2, sleep during switch-on](misc-figures/pmu_d.svg)

**Gap 3: a pulse while the FSM is busy.** The sleep pulse arrives during `RESTORE`. `pmu_fsm` would drop it. Here `want_on` remembers it: the PMU finishes the power-up (the block is never left half done), reaches `ON`, and starts the next power-down at once.

![Waveform: gap 3, a sleep pulse during restore](misc-figures/pmu_e.svg)

**Gap 4: the ack never comes.** The switch is broken (ack stuck at 0). After 20 cycles the timer expires: `ERR`, switches off, still isolated, `err` = 1. `want_on` is cleared, so software must clear the error and ask again.

![Waveform: gap 4, ack timeout](misc-figures/pmu_f.svg)

#### The test: the same six scenarios on both FSMs

The testbench plays the DSP domain: X on its flops while the rail is not good, a retained counter, a non-retained register, a 4-cycle switch chain and a bus that drains in 3 cycles. Every scenario starts from a known state.

```text
scenario                                   pmu_fsm (§5.3)        pmu_fsm_adv
A normal sleep then wake                   ON   ok               ON   ok
B gap 1: wake during switch-off            OFF  FAIL (lost)      ON   ok
C gap 1: wake before the switches move     OFF  FAIL (lost)      ON   ok
D gap 2: sleep during switch-on            ON   FAIL (lost)      OFF  ok
E gap 3: sleep pulse while restoring       ON   FAIL (lost)      OFF  ok
F gap 4: broken switch, after 60 cycles    stuck in S_SW_ON,     S_ERR, isolated,
                                           no error              err = 1

checks over the whole run                  pmu_fsm               pmu_fsm_adv
rail not good while not isolated              0                     0
top sees X                                  334 (*)                 0
clock on while isolated                       0                     0
save / restore at a wrong moment              0                     0
wrong or X retained value at release          0                     0
non-retained flop X at release                5 (*)                 0
final state matches last request           2 of 6                6 of 6
```

(*) `pmu_fsm` has no domain reset, so the non-retained register comes back as X and leaks out when isolation is released. That's why the reset was added.

<a id="s17-2"></a>

### 17.2 🔀 Moving data from 200 MHz to 150 MHz: demux, cross, merge

**The problem.** A block produces one word per cycle at 200 MHz. The block that uses it runs at 150 MHz. The data must cross between two clock domains and must slow down.

**First, the rate rule.** Words in must be ≤ words out, on average.
- 200 MHz × 1 word = 200 M words/s in, 150 MHz × 1 word = 150 M words/s out.
- So the source can only send **75 %** of its cycles (it must be idle ≥ 25 % of the time), **or** the receiver must be wider (2 words per 150 MHz cycle = 300 M words/s).
- A FIFO absorbs **bursts**; it can't fix a rate that is too high on average. **Back-pressure** (`ready`) stops the source when the FIFO is full.

**The structure** (the one from your video):

1. **Demux (200 MHz side).** A select bit toggles on every word: even words go to `lane0`, odd words to `lane1`. Every second word, the **pair** is pushed. One push per two source cycles = a **100 MHz** rate. Each lane holds its word for 10 ns, longer than one 150 MHz period (6.67 ns).
2. **Cross.** An **async FIFO** of pairs: the write pointer and read pointer are passed across in **gray code** through **2-flop synchronizers**. Only one bit of a gray pointer changes per step, so a synchronizer can never see a wrong, half-changed value.
3. **Merge (150 MHz side).** A 2:1 mux: pop a pair, send `word0` in one cycle and `word1` in the next. With data waiting, one word per 150 MHz cycle comes out.

![The 200 MHz to 150 MHz path: demux into two lanes, async FIFO of pairs, merge mux](misc-figures/d_rate.svg)

**Same PLL or two PLLs?**

| | Same PLL (600 MHz ÷3 = 200, ÷4 = 150, ÷6 = 100) | Two PLLs (A = 200, B = 150) |
|---|---|---|
| Phase relation | **fixed**: the edges line up every 20 ns | **none**: the phase drifts all the time |
| What the tools see | related clocks (`create_generated_clock` from the PLL); paths between them are timed | asynchronous clocks; paths between them are **false paths**, so you need a synchronizer |
| Crossing | the async FIFO works. A known-ratio crossing without a FIFO is also possible: because each lane is stable for 10 ns and the pattern repeats every 20 ns, the 150 MHz side can sample a lane at a known safe edge (timed by STA) | **must** use synchronizers: the async FIFO, or a handshake |
| Usual choice | FIFO (simple, robust), or the known-ratio crossing if latency matters | async FIFO |

#### The RTL

The dividers that make the clocks are in §17.4. `rate_conv.v` holds all three parts:

```verilog
// ============================================================
// rate_conv : move a word stream from a 200 MHz domain to a 150 MHz domain
//   1. demux  (200 MHz side) : alternate words into lane0 / lane1;
//                              every 2nd word, push the PAIR -> one push
//                              per 2 source cycles = a 100 MHz rate
//   2. cross                 : async FIFO of pairs, gray-code pointers,
//                              2-flop synchronizers (safe for any clock relation)
//   3. merge  (150 MHz side) : pop a pair, send word0 then word1
//   Rate rule: in <= out on average. 200 MHz x 1 word > 150 MHz x 1 word,
//   so the source must be idle >= 25 % of its cycles; src_ready (FIFO
//   not full) pushes back when it is not.
// ============================================================
module rate_conv #(
  parameter W = 8,                              // word width
  parameter A = 3                               // FIFO depth = 2**A pairs
)(
//---------------------------------------------------------------------------
//200 MHz side
  input  wire          rst_n                    ,
  input  wire          clk_src                  ,
  input  wire          src__rc__valid           ,
  input  wire [W-1:0]  src__rc__data            ,
  output wire          rc__src__ready           ,
//---------------------------------------------------------------------------
//150 MHz side
  input  wire          clk_dst                  ,
  output wire          rc__dst__valid           ,
  output wire [W-1:0]  rc__dst__data
);
  // -------------------- 1. demux (clk_src) --------------------
  reg  [W-1:0] lane0_R;                          // even words
  reg  [W-1:0] lane1_R;                          // odd words
  reg          sel_R;                            // 0: next word -> lane0, 1: -> lane1
  reg          push_R;                           // one pulse per complete pair
  wire         full;
  wire         take = src__rc__valid & rc__src__ready;
  assign rc__src__ready = ~full;

  //Demux_Logic
  always @(posedge clk_src or negedge rst_n) begin
    if(!rst_n) begin
      sel_R <= 1'b0; push_R <= 1'b0; lane0_R <= {W{1'b0}}; lane1_R <= {W{1'b0}};
    end else begin
      push_R <= take & sel_R;                    // the 2nd word completes the pair
      if(take) begin
        if(!sel_R) lane0_R <= src__rc__data;
        else       lane1_R <= src__rc__data;
        sel_R <= ~sel_R;
      end
    end
  end

  // -------------------- 2. async FIFO of pairs --------------------
  reg  [2*W-1:0] mem [0:(1<<A)-1];
  reg  [A:0]     wbin_R, wgray_R, rbin_R, rgray_R;
  reg  [A:0]     rgray_s1_R, rgray_s2_R;         // read pointer, synchronized into clk_src
  reg  [A:0]     wgray_s1_R, wgray_s2_R;         // write pointer, synchronized into clk_dst
  wire [A:0]     wbin_n  = wbin_R + 1'b1;
  wire [A:0]     rbin_n;
  wire           pop;
  wire           empty   = (rgray_R == wgray_s2_R);
  //full: the gray pointers differ only in the top two bits
  assign full = (wgray_R == {~rgray_s2_R[A:A-1], rgray_s2_R[A-2:0]});

  //Write_Pointer_Logic (clk_src)
  always @(posedge clk_src or negedge rst_n) begin
    if(!rst_n) begin
      wbin_R <= 0; wgray_R <= 0; rgray_s1_R <= 0; rgray_s2_R <= 0;
    end else begin
      rgray_s1_R <= rgray_R;  rgray_s2_R <= rgray_s1_R;          // 2-flop synchronizer
      if(push_R) begin
        mem[wbin_R[A-1:0]] <= {lane1_R, lane0_R};
        wbin_R  <= wbin_n;
        wgray_R <= wbin_n ^ (wbin_n >> 1);                        // binary -> gray
      end
    end
  end
  // push_R comes one cycle after the 2nd word is taken. "full" was 0 when it was
  // taken, and only a push can fill the FIFO, so this push always has room.

  // -------------------- 3. merge (clk_dst) --------------------
  reg  [2*W-1:0] pair_R;
  reg            have_R;                         // a pair is loaded
  reg            half_R;                         // 0: send word0, 1: send word1
  reg            vld_R;
  reg  [W-1:0]   out_R;
  wire           need = ~have_R | half_R;        // nothing loaded, or word1 is going out now
  assign pop    = need & ~empty;
  assign rbin_n = rbin_R + 1'b1;

  //Read_Pointer_Logic (clk_dst)
  always @(posedge clk_dst or negedge rst_n) begin
    if(!rst_n) begin
      rbin_R <= 0; rgray_R <= 0; wgray_s1_R <= 0; wgray_s2_R <= 0;
    end else begin
      wgray_s1_R <= wgray_R;  wgray_s2_R <= wgray_s1_R;          // 2-flop synchronizer
      if(pop) begin
        rbin_R  <= rbin_n;
        rgray_R <= rbin_n ^ (rbin_n >> 1);
      end
    end
  end

  //Merge_Logic : the mux, word0 then word1
  always @(posedge clk_dst or negedge rst_n) begin
    if(!rst_n) begin
      pair_R <= 0; have_R <= 1'b0; half_R <= 1'b0; vld_R <= 1'b0; out_R <= 0;
    end else begin
      if(pop) begin                              // new pair: send its word0 now
        pair_R <= mem[rbin_R[A-1:0]];
        out_R  <= mem[rbin_R[A-1:0]][W-1:0];
        have_R <= 1'b1;  half_R <= 1'b0;  vld_R <= 1'b1;
      end else if(have_R && !half_R) begin       // same pair: send word1
        out_R  <= pair_R[2*W-1:W];
        half_R <= 1'b1;  vld_R <= 1'b1;
      end else begin                             // nothing to send
        have_R <= 1'b0;  half_R <= 1'b0;  vld_R <= 1'b0;
      end
    end
  end
  assign rc__dst__valid = vld_R;
  assign rc__dst__data  = out_R;
endmodule
```

#### The waveforms

**Same PLL, source at 75 % (3 words in every 4 cycles).** The 600, 200, 100 and 150 MHz rising edges all line up every 20 ns (the dashed lines at 140.8 ns and 160.8 ns). `push pair` fires every second word, `pop pair` and `merge sel` alternate on the 150 MHz side, and `out data` counts up with no gaps: 150 M words/s, exactly matching the input.

![Waveform: same PLL, 200 to 150 MHz](misc-figures/rate_same.svg)

**Two PLLs, source at 100 % (every cycle).** Now the input is too fast. The FIFO fills up and `src ready` drops about one cycle in four: the source is held back to the rate the output can take.

![Waveform: two PLLs, back-pressure](misc-figures/rate_diff.svg)

```text
                         phase 1: 3 of 4 cycles     phase 2: every cycle
                         words in / out (4 us)      ready low    rate in / out (M words/s)
same PLL (600 /3 /4)         600 / 595 (*)            23 %          152 / 150
two PLLs (200, 149.3)        599 / 591 (*)            24 %          151 / 149
output out of order          0 in both
```

(*) The few missing words are still inside the FIFO and the merge register at the moment of the count.

The 24 % "ready low" matches the rate rule: 1 − 150/200 = 25 %.

<a id="s17-3"></a>

### 17.3 🔁 Switching a clock between fast and slow (mux, both directions)

**The goal.** A 2:1 clock mux with a fast clock on one input and a slow clock on the other. The output moves from slow to fast and from fast to slow, **without a short pulse** (a runt) and without two clocks ever mixing.

**The rule** (full explanation and the two RTL modules: [§13.3.1](#s13)):
1. Each clock has its own **gate** whose enable changes only **while its own clock is low** (a falling-edge flop, the same idea as the ICG latch of §10).
2. A gate may turn **on** only if it is selected **and the other gate is already off**.
3. The gated clocks are ORed.

So every switch goes: finish the current pulse of the old clock → old gate off → output stays low for a moment → new gate on → first full pulse of the new clock.

![Structure of the glitch-free mux: interlocked gates, synchronizers only for two PLLs](misc-figures/d_mux.svg)

**Same PLL (`clk_mux_gf`): slow to fast.** `fsel` rises at 48.5 ns, in a **low** phase of the slow clock and a **high** phase of the fast clock. The plain mux jumps to the fast clock in the middle of its high phase: a 1.5 ns runt. The glitch-free mux lets the slow pulse that starts at 52.5 ns finish whole, turns `en_slow` off at its falling edge (57.5 ns), turns `en_fast` on at the next falling edge of the fast clock (60 ns), and the first fast pulse starts at 62.5 ns.

![Waveform: same PLL, slow to fast](misc-figures/mux_up.svg)

**Same PLL: fast to slow.** `fsel` falls at 106.5 ns. The plain mux jumps from the fast clock's low phase into the slow clock's high phase: a 1 ns runt. The glitch-free mux turns `en_fast` off at the next fast falling edge (110 ns), then `en_slow` on at the slow clock's falling edge (117.5 ns).

![Waveform: same PLL, fast to slow](misc-figures/mux_down.svg)

**Two PLLs (`clk_mux_gf_async`).** Same idea, but each side first passes the request through two flops on its **own** clock (`sync out`), because the other side's enable is asynchronous to it. The switch takes about three cycles of each clock, during which the output is low.

![Waveform: two PLLs, slow to fast](misc-figures/mux_async_up.svg)

![Waveform: two PLLs, fast to slow](misc-figures/mux_async_down.svg)

```text
200 random switches, shortest high or low pulse on the output (fast half period = 2.50 ns)
  plain mux          :  0.00 ns   (zero-width glitches and runts)
  clk_mux_gf (same)  :  2.50 ns
  clk_mux_gf_async   :  2.50 ns
```

**Which direction needs what, with DVFS** ([§13](#s13)):

| Move | Voltage | Clock mux |
|---|---|---|
| **Slow → fast** | raise V **first**, wait for power-good | then switch `fsel` to fast, wait for `f_high` = 1 |
| **Fast → slow** | lower V **after** | switch `fsel` to slow **first**, wait for `f_high` = 0 |
| Either | – | never change `fsel` again before the switch has finished (two-PLL mux: both gates could turn on) |

<a id="s17-4"></a>

### 17.4 ➗ Clock dividers: even and odd, from one PLL or from two

**Even N (÷2, ÷4, ÷6).** A counter 0 … N-1 and a toggle flop that flips at 0 and at N/2. The output is high N/2 cycles and low N/2 cycles: **50 % duty for free**.

**Odd N (÷3, ÷5).** N/2 is not a whole number of cycles, so one edge type is not enough:
1. A **posedge** flop is high for (N-1)/2 cycles.
2. A **negedge** flop copies it, half a cycle later.
3. **OR** them: high for (N-1)/2 + ½ = N/2 cycles. **50 % duty.**

The two flop outputs overlap (the negedge copy rises before the posedge flop falls), so the OR can't glitch. The duty cycle now also depends on the **input clock's duty cycle**, because the falling edge is used.

![Even and odd divider structures](misc-figures/d_div.svg)

> [!CAUTION]
> ❌ **Never take a clock from a decode of counter bits** (`assign clk_out = (cnt == 0);`). When several counter bits change together, the decode can glitch, and a glitch on a clock is a false edge. A divided clock must come **straight from a flop** (or from an OR of two flops that overlap, as above).

```verilog
// ============================================================
// clk_div : divide a clock by N with a 50 % duty cycle
//   even N : one counter, toggle the output every N/2 input cycles
//   odd  N : a posedge flop is high (N-1)/2 cycles; a negedge copy
//            of it is the same pulse half a cycle later; OR them
//            -> high for N/2 cycles exactly. Both are flop outputs
//            and they overlap, so the OR cannot glitch.
//   The output is always a flop (or an OR of two flops), never logic
//   on the counter: decoded counter bits glitch.
// ============================================================
module clk_div #(
  parameter N = 4                              // 2, 3, 4, 5, 6 ...
)(
  input  wire reset_n                      ,
  input  wire clk_in                       ,
  output wire clk_out
);
  reg [7:0] cnt_R;
  reg       pos_R;
  reg       neg_R;

  //Counter_Logic : 0 .. N-1
  always @(posedge clk_in or negedge reset_n) begin
    if(!reset_n)              cnt_R <= 8'd0;
    else if(cnt_R == N-1)     cnt_R <= 8'd0;
    else                      cnt_R <= cnt_R + 8'd1;
  end

  generate
    if (N % 2 == 0) begin : g_even
      //Toggle_Logic : flip at 0 and at N/2
      always @(posedge clk_in or negedge reset_n) begin
        if(!reset_n)                                pos_R <= 1'b0;
        else if((cnt_R == 0) || (cnt_R == N/2))     pos_R <= ~pos_R;
        else                                        pos_R <= pos_R;
      end
      assign clk_out = pos_R;
    end else begin : g_odd
      //Posedge_Pulse_Logic : high for (N-1)/2 cycles
      always @(posedge clk_in or negedge reset_n) begin
        if(!reset_n)  pos_R <= 1'b0;
        else          pos_R <= (cnt_R < (N-1)/2);
      end
      //Negedge_Copy_Logic : the same pulse, half a cycle later
      always @(negedge clk_in or negedge reset_n) begin
        if(!reset_n)  neg_R <= 1'b0;
        else          neg_R <= pos_R;
      end
      assign clk_out = pos_R | neg_R;
    end
  endgenerate
endmodule
```

**Measured in simulation** (600 MHz input):

```text
divider     period     high      duty
600 / 2     3.33 ns    1.67 ns   50 %
600 / 3     5.00 ns    2.50 ns   50 %    <- odd: posedge + negedge + OR
600 / 4     6.66 ns    3.33 ns   50 %
600 / 5     8.33 ns    4.17 ns   50 %    <- odd
600 / 6    10.00 ns    5.00 ns   50 %
PLL B / 3   6.02 ns    3.01 ns   50 %
```

**Same PLL.** Every divided clock is a fixed fraction of the same 600 MHz clock, so all the edges line up every 20 ns (the dashed lines). The ÷3 detail shows the posedge flop, its negedge copy and the OR.

![Waveform: dividers from one 600 MHz PLL](misc-figures/div_same.svg)

**Two PLLs.** A/3 and A/4 keep their phase relation forever. B/3 comes from another PLL, so its edges slide against both of them: any signal between B/3 and an A clock is a clock-domain crossing.

![Waveform: dividers from two PLLs](misc-figures/div_diff.svg)

| | Same PLL | Two PLLs |
|---|---|---|
| SDC | `create_generated_clock -divide_by N -source <PLL output>`: the tools know the phase | two `create_clock`s, and `set_clock_groups -asynchronous` between them |
| Data between them | timed by STA (watch the closest edge pair: here 1.67 ns, one 600 MHz period) | synchronizers or an async FIFO (§17.2) |
| Switching between them | `clk_mux_gf` (§13.3.1, case 1) | `clk_mux_gf_async` (case 2) |
| Skew | the divider flop adds delay: the divided clock is **late** compared with the PLL clock; CTS balances it | no phase to balance |

<a id="s17-5"></a>

### 17.5 ⏸️ How all of this connects to clock gating (§10)

| Here | The clock-gating idea behind it |
|---|---|
| PMU `clk_en` (§17.1) | drives the **ICG** of the domain. The clock is stopped before isolate and save, and started last |
| Glitch-free mux (§17.3) | **two ICGs whose enables are interlocked**, then an OR. The gate flop on the falling edge plays the ICG latch's role: its enable only changes while its clock is low |
| "Stop, switch, restart" (§13.2) | ICG off → change the PLL or the divider → ICG on. Simpler than a glitch-free mux, but the block stalls |
| Divider vs enable (§17.4) | a ÷2 clock makes a **new** clock (a new generated clock, new skew). Often better: keep the 200 MHz clock and use an **ICG enabled every other cycle**. The flops behind it see one edge per 10 ns (100 MHz), but it's the same clock tree, timed as one domain. The demux lanes of §17.2 could be built this way |
| Power | a gated or divided clock saves **dynamic** power (fewer clock edges). It saves no leakage |

<a id="s17-6"></a>

### 17.6 ❓ Interview questions

**Q17.1 (basic) A wake request arrives while the PMU is powering down. What should it do?**

<details><summary>Answer</summary>

It depends on how far the power-down has gone.
- **Before the switches move** (quiesce, clock off, isolate, save): nothing is lost. **Undo** the steps: release isolation, restart the clock. No restore is needed: the flops kept their values.
- **After the switches start opening:** the rail may be partly down, so the state may be corrupt. **Finish the switch-off** (wait ack = 0), then power straight back up **with restore**.

And the request must never be lost: it sets a target (`want_on`), so it's remembered even if the FSM is busy.

</details>

**Q17.2 (medium) Why not abort straight from `S_SW_OFF` to `S_SW_ON`?**

<details><summary>Answer</summary>

Because the ack can be **stale**. The ack comes from the last switch of a daisy chain. If the PMU closes the switches again quickly, the "off" change may not have reached the end of the chain yet, so the ack still shows 1 from before. The PMU then thinks the rail is good, restores and releases isolation while the rail is actually still falling.

In my simulation of exactly that: 1 cycle of rail-not-good while not isolated, 1 restore without power, 3 wrong retained values.

Fix: finish the move first (wait for the ack to reach the new value), or make the switch controller clear its ack on every new request.

</details>

**Q17.3 (medium) What does a PMU do if the switch ack never arrives?**

<details><summary>Answer</summary>

Without a timeout it waits forever and nobody knows: the system hangs silently.

With a timeout: count cycles in the ack-wait states; at the limit go to an **error state** that is **safe**:
- clock off
- isolation on
- switches off
- error flag or interrupt to software

Stay there until software clears the error. The limit comes from the switch datasheet (worst-case ramp) plus margin.

</details>

**Q17.4 (medium) Data is produced at 200 MHz, one word per cycle, and consumed at 150 MHz, one word per cycle. Can a FIFO solve it?**

<details><summary>Answer</summary>

Only if the **average** input rate is ≤ 150 M words/s.
- A FIFO absorbs **bursts**; it can't fix an average rate that is too high.
- At a full 200 M words/s, any finite FIFO overflows.

So:
- the source must be idle ≥ 25 % of its cycles, with **back-pressure** (`ready`) when the FIFO is full; or
- make the receiving side wider (2 words per 150 MHz cycle).

The FIFO depth then follows from the **longest burst**: depth ≥ burst × (1 − 150/200), plus the synchronizer latency.

</details>

**Q17.5 (tricky) Why does the async FIFO pass gray-coded pointers through the synchronizers, and not binary?**

<details><summary>Answer</summary>

A synchronizer flop may sample a bus in the middle of a change. With binary, a step like 0111 → 1000 changes **4 bits**: the sampled value can be any mix (for example 1111), which is a completely wrong pointer, so the FIFO can report "not empty" when it is empty, and read garbage.

Gray code changes **1 bit** per step. A sample in the middle of a change gives either the old value or the new one, both legal. At worst the other side sees the pointer one step late, which only makes "full" or "empty" a little pessimistic: safe.

</details>

**Q17.6 (tricky) The two clocks come from the same PLL (200 MHz and 150 MHz from 600 MHz). Do you still need synchronizers?**

<details><summary>Answer</summary>

Not necessarily. The clocks are **related**: their edges have a fixed relation (they line up every 20 ns). Define them with `create_generated_clock` from the PLL, and STA times every path between them, so there's no metastability to fear, as long as timing is met.

But STA must meet the **closest** edge pair: a 200 MHz edge followed 1.67 ns later by a 150 MHz edge (one 600 MHz period). That's a very tight path. Either:
- design a known-ratio crossing that only samples at safe edges (the demux helps: each lane is stable for 10 ns), or
- use an async FIFO anyway, which needs no timing between the clocks at all.

</details>

**Q17.7 (basic) How do you make a 50 % duty ÷3 clock?**

<details><summary>Answer</summary>

A counter 0, 1, 2 on the rising edge. A posedge flop that is high for one cycle (count = 0). A negedge flop that copies it half a cycle later. OR the two: high for 1.5 cycles, low for 1.5 cycles.

Two cautions:
- the duty cycle now depends on the input clock's duty cycle (the falling edge is used)
- the output must come from flops (and the OR of two overlapping flop outputs), never from a decode of the counter

</details>

**Q17.8 (tricky) You switch a clock mux from fast to slow. What exactly must happen, and what is different with two PLLs?**

<details><summary>Answer</summary>

1. The fast gate turns off at a **falling** edge of the fast clock, so its last high pulse finishes whole.
2. The output stays low.
3. The slow gate turns on at a falling edge of the slow clock, only once the fast gate is off, so the first slow pulse is whole.

With **two PLLs**, each gate's "the other one is off" input is asynchronous to it, so it first goes through a **2-flop synchronizer** on the gate's own clock. The switch takes a few cycles longer, and `fsel` must not change again until it has finished, or both gates can be on together.

In DVFS, fast → slow is the **first** step (frequency down, then voltage down); slow → fast is the **last** step (voltage up first).

</details>

<br>

---

*All RTL in this guide was written for it and simulated (Icarus Verilog; Verilator for the SVA checker), the Python script was run on the example files, and the UPF option names were checked with a Tcl script. Cell names such as `HDR_SW_X4`, `RDFF_X1` and `ELS_LH_AND_X1` are examples: use the names from your library.*
