# 🔌 UPF (Unified Power Format): from basics to advanced

> **What this guide is:** how you *describe* a low-power design to the tools: power domains, supplies, power switches, isolation, retention, level shifters and power states.
> **Prerequisite:** the ideas in [Low-power §9](low-power.md#9--clock-gating-power-gating-sleep-transistors-idle-states) (power gating, isolation, retention, sequence). The RTL models of those cells are in [Low-power §13 Part B](low-power.md#part-b--power-gating).
> **How to use:** every section has the same 4 parts:
>
> | Part | What you get |
> |---|---|
> | 🧠 **Idea** | A picture of what the section is about |
> | 🛠️ **Basic code** | The UPF lines, each one explained: *what it says* and *why it's needed* |
> | ❓ **Questions** | Interview questions with folded answers |
> | 🏋️ **Optional advanced coding question** | Skip it and you lose nothing essential. Do it and that section's concept really sticks. |
>
> **Syntax:** IEEE 1801-2013 (UPF 2.1), which all major tools accept. Where the older UPF 1.0 form is still common in interviews, both are shown. Every UPF snippet was checked for well-formed Tcl and valid option names. UPF can't be simulated with free tools, so the power-aware behaviour is shown with the RTL models from the low-power guide (simulated in Icarus Verilog).

[⬅ Study index](README.md) · [⬅ Low-power guide](low-power.md) · [Timing guide ➡](timing.md)

---

## 📑 Contents

1. [What UPF is and why it exists](#1--what-upf-is-and-why-it-exists)
2. [The running example, and how to read UPF](#2--the-running-example-and-how-to-read-upf)
3. [Power domains](#3--power-domains)
4. [Supplies: ports, nets and supply sets](#4--supplies-ports-nets-and-supply-sets)
5. [Power switches](#5--power-switches)
6. [Isolation](#6--isolation)
7. [Retention](#7--retention)
8. [Level shifters](#8--level-shifters)
9. [Power states](#9--power-states)
10. [The complete UPF file](#10--the-complete-upf-file)
11. [Power-aware simulation: what happens to your RTL](#11--power-aware-simulation-what-happens-to-your-rtl)
12. [Static low-power checks (CLP)](#12--static-low-power-checks-clp)
13. [Implementation: synthesis, place-and-route, UPF'](#13--implementation-synthesis-place-and-route-upf)
14. [Interview question bank](#14--interview-question-bank)

---

## 1. 🤔 What UPF is and why it exists

### 🧠 Idea

Your RTL describes **logic**: flops, gates, FSMs. It says **nothing** about power:

```text
   What the RTL knows                       What the RTL does NOT know
   ──────────────────                       ───────────────────────────────────────────────
   u_cpu computes things                    u_cpu can be switched OFF
   u_pmu drives a signal called iso_en      iso_en must control isolation cells on u_cpu's outputs
   u_csr holds config bits                  u_csr must keep its value while u_cpu is off
   u_dsp talks to the bus                   u_dsp runs at 0.7 V, the bus at 0.9 V
```

Every tool in the flow needs that missing information, and they must all agree on it. So it lives in **one separate file**, the **UPF** file (IEEE 1801), written in Tcl syntax and read by every tool:

```text
                        ┌──────────────────────────────┐
     RTL (.sv)  ───────►│                              │
                        │  power-aware SIMULATION      │  → X when a domain is off, clamps, retention
     UPF (.upf) ───────►│  SYNTHESIS                   │  → inserts isolation, level shifters, retention flops
          │             │  PLACE & ROUTE               │  → places switches, routes always-on supplies
          │             │  STATIC CHECKS (CLP)         │  → "is every crossing protected?"
          │             │  EQUIVALENCE (LEC)           │  → "does the netlist + UPF' match RTL + UPF?"
          │             └──────────────────────────────┘
          └── the same intent, read by every tool
```

**Why not put power cells in the RTL?**

| Reason | Explanation |
|---|---|
| **Separation** | The same RTL block can be reused in a chip where it is always on, or switchable, just by changing the UPF. |
| **Simulation** | A normal RTL simulator has no idea what "power off" means. With UPF, the simulator corrupts the domain to X when it is off. |
| **Implementation** | Isolation cells, retention flops and switches are special library cells with **extra supply pins**. The tools must know which supply each pin connects to. |
| **Checking** | Static tools can check every domain crossing in every power state, which nobody can do by hand. |

**What UPF does *not* describe:** clock gating (that is RTL enables + synthesis, [low-power §9.2](low-power.md#92-clock-gating-the-complete-picture)), clock frequencies (SDC), or the PMU sequence itself (that is your RTL FSM, [PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-)).

**Versions you might hear about:** UPF 1.0 (Accellera, 2007) → IEEE 1801-2009 (UPF 2.0, added supply sets) → 1801-2013 (2.1) → 1801-2015 (3.0) → 1801-2018 (3.1). Cadence's older alternative is **CPF**.

### ❓ Questions

<details>
<summary><b>Q1.</b> In one sentence, what is UPF?</summary>

A Tcl-based file (IEEE 1801) that describes a design's **power intent** (power domains, supplies, switches, isolation, retention, level shifting and legal power states) separately from the RTL, so that simulation, synthesis, P&R and checkers all use the same intent.

</details>

<details>
<summary><b>Q2.</b> You simulate your RTL without UPF. A domain that should be off keeps working normally. Why is that dangerous?</summary>

Bugs in the power **sequence** stay hidden: missing isolation, X coming out of a domain on wake-up, a missing reset after power-up, `save` while the clock is running. In silicon the domain really loses power. Only **power-aware simulation** (RTL + UPF) or a checker shows those bugs ([§11](#11--power-aware-simulation-what-happens-to-your-rtl)).

</details>

---

## 2. 🧭 The running example, and how to read UPF

### 🧠 Idea

Every section builds a piece of the UPF for this small SoC:

```text
  soc_top ─────────────────────────────────────────────────────────────────────────────
  │  PD_TOP: always on, VDD = 0.9 V                                                    │
  │                                                                                    │
  │   u_pmu  (power controller: pwr_en, pwr_ack, iso_en, save, restore, clk_en)        │
  │   u_bus  (interconnect)                                                            │
  │                                                                                    │
  │   ┌──────────────── PD_CPU: switchable ─────────────┐   ┌──── PD_DSP ───────────┐  │
  │   │ u_cpu        VDD ──►[SW_CPU]──► VDD_CPU         │   │ u_dsp                 │  │
  │   │   └ u_csr   (config registers: RETAINED)        │   │ own rail VDD_LOW      │  │
  │   │ outputs: req, stall_n, wdata[31:0] ──► [ISO] ───┼──►│ = 0.7 V  (from §8 on) │  │
  │   └─────────────────────────────────────────────────┘   └───────────────────────┘  │
  ──────────────────────────────────────────────────────────────────────────────────────
```

### 🛠️ How to read UPF (just enough Tcl)

```tcl
# a comment on its own line
create_power_domain PD_CPU -elements {u_cpu}      ;# command, name, then -options  (;# = comment)

# a long command split over lines: "\" must be the LAST character on the line
set_isolation ISO_CPU \
   -domain      PD_CPU \
   -clamp_value 0
```

| Rule | Meaning |
|---|---|
| `command name -option value` | Every UPF line is a command, usually followed by the name of the object it creates. |
| `{a b c}` | A list. `{u_cpu/u_csr}` is a list with one element. |
| `\` at the end of a line | The command continues on the next line. Nothing (not even a space or comment) may follow it. |
| `;#` | A comment after a command on the same line. |
| Names with `/` | A path in the design hierarchy, **relative to the current scope**: `u_pmu/iso_en` is the signal `iso_en` inside `u_pmu`. |
| `set_scope u_cpu` | Like `cd` for the design hierarchy. Later names are relative to `u_cpu`. `set_scope ..` goes back up. |
| `upf_version 2.1` | First line of the file. Tells the tool which UPF rules to use. |

---

## 3. 🏠 Power domains

### 🧠 Idea

A **power domain** is a group of design instances that **always share the same primary power supply**: they are on or off together, and at the same voltage.

```text
   soc_top
   ├── u_pmu ─┐
   ├── u_bus ─┴──► PD_TOP  (everything not assigned elsewhere)
   ├── u_cpu ────► PD_CPU  (and everything inside u_cpu, including u_csr)
   └── u_dsp ────► PD_DSP  (added in §8)

   Rule 1: every instance belongs to exactly ONE domain.
   Rule 2: you assign whole instances (hierarchy), not individual signals.
   Rule 3: the domain BOUNDARY = the ports of those instances. That is where isolation and level shifters go.
```

### 🛠️ Basic code

```tcl
upf_version 2.1
set_scope /                                     ;# start at the design top (soc_top)

create_power_domain PD_TOP -include_scope       ;# the top level and everything not put elsewhere
create_power_domain PD_CPU -elements {u_cpu}    ;# u_cpu and all its children
```

| Line | What it says | Why it's needed |
|---|---|---|
| `upf_version 2.1` | Use IEEE 1801-2013 rules | Different versions accept different options and defaults. |
| `set_scope /` | Names below are relative to the top | So `u_cpu` means `soc_top/u_cpu`. |
| `-include_scope` | "This domain owns the current scope itself" | Gives every instance a home: anything not listed in another domain falls into PD_TOP. |
| `-elements {u_cpu}` | The instances in this domain | Hierarchical: children of `u_cpu` come along automatically. |

### ❓ Questions

<details>
<summary><b>Q1.</b> Why are domains defined by instances and not by signals?</summary>

Because a domain is a **physical region** that shares one supply rail. The tools need to know which cells sit on which rail, and cells belong to instances. A signal only matters where it **crosses** from one domain to another, and that is exactly the domain boundary (the instance's ports).

</details>

<details>
<summary><b>Q2.</b> Two blocks, A and B, are always switched on and off together and run at the same voltage. One domain or two?</summary>

**One** is enough: same primary supply, same on/off behaviour. Splitting them would create a boundary that needs no protection: more UPF, more checks and nothing gained. Use separate domains only when the blocks can differ in **on/off state** or **voltage**.

</details>

<details>
<summary><b>Q3.</b> Inside <code>u_cpu</code>, the debug block <code>u_cpu/u_dbg</code> must stay on when the CPU is off. Can a domain contain a block from a different domain?</summary>

Yes. Domains can be **nested** by hierarchy: put `u_cpu/u_dbg` in its own domain (e.g. always-on `PD_DBG`) and it is removed from PD_CPU. Physically, that means an always-on island inside the switched region. It needs always-on supply routing into the island, plus isolation on the CPU → debug signals.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> write the domains for a dual-core cluster: <code>u_core0</code> and <code>u_core1</code> switch independently, <code>u_l2</code> is shared and switches only when both cores are off, and <code>u_core1/u_trace</code> must always stay on.</summary>

```tcl
upf_version 2.1
set_scope /

create_power_domain PD_TOP    -include_scope                 ;# PMU, bus, etc.: always on
create_power_domain PD_CORE0  -elements {u_core0}
create_power_domain PD_CORE1  -elements {u_core1}
create_power_domain PD_L2     -elements {u_l2}
create_power_domain PD_TRACE  -elements {u_core1/u_trace}    ;# nested: taken OUT of PD_CORE1
```

**Why this split:**
- Each core has its **own** on/off schedule, so each needs its own domain (and its own switch).
- L2 has a **different** schedule ("off only when both cores are off"), so it is a third switchable domain. That rule is not written in the domain commands. It goes in the **power states** ([§9](#9--power-states)), which tell the tools that "L2 off while a core is on" never happens.
- The trace block is nested in `u_core1` but listed in its own domain. In the supplies ([§4](#4--supplies-ports-nets-and-supply-sets)) it gets the always-on supply.

</details>

---

## 4. 🔋 Supplies: ports, nets and supply sets

### 🧠 Idea

UPF describes the power wiring the same way RTL describes signals: **ports** (pins where power enters), **nets** (the wires) and **connections**. Then each domain is told which net is its **primary power** and **primary ground**.

```text
   chip pins            supply nets                         who uses them
   ─────────            ───────────                         ─────────────
   VDD (0.9 V) ──port──► VDD ─────────────────────────────► PD_TOP primary power
                           └──►[SW_CPU switch]──► VDD_CPU ─► PD_CPU primary power   (§5 builds the switch)
   VSS (0 V)   ──port──► VSS ─────────────────────────────► ground for both domains
```

### 🛠️ Basic code: the classic (UPF 1.0) style

You'll see this style in most older scripts and many interview questions:

```tcl
create_supply_port VDD                      ;# power pin of the chip (direction "in" is the default)
create_supply_port VSS
create_supply_net  VDD                      ;# the always-on 0.9 V net
create_supply_net  VSS
create_supply_net  VDD_CPU                  ;# switched net: driven by SW_CPU (§5)

connect_supply_net VDD -ports {VDD}         ;# wire the pin to the net
connect_supply_net VSS -ports {VSS}

set_domain_supply_net PD_TOP -primary_power_net VDD     -primary_ground_net VSS
set_domain_supply_net PD_CPU -primary_power_net VDD_CPU -primary_ground_net VSS
```

| Line | What it says | Why it's needed |
|---|---|---|
| `create_supply_port VDD` | A supply enters at this level | Power has to come from somewhere: a chip pin or a parent block. |
| `create_supply_net VDD` | A supply wire called VDD | Ports and cells connect to nets, just like signals. |
| `create_supply_net VDD_CPU` | A second wire, for the switched supply | PD_CPU must run on a supply that can be turned off. |
| `connect_supply_net VDD -ports {VDD}` | Port → net | Without it the net has no source. |
| `set_domain_supply_net ...` | Each domain's primary power and ground | Every normal cell in the domain gets these on its VDD/VSS pins. |

### 🛠️ The same thing with supply sets (UPF 2.x style)

A **supply set** bundles the nets a cell needs (power + ground, sometimes more) under one name. Commands later in the file then refer to one handle instead of two nets.

```tcl
create_supply_set SS_AON -function {power VDD}     -function {ground VSS}   ;# always-on pair
create_supply_set SS_CPU -function {power VDD_CPU} -function {ground VSS}   ;# switched pair

create_power_domain PD_TOP -include_scope   -supply {primary SS_AON}
create_power_domain PD_CPU -elements {u_cpu} -supply {primary SS_CPU}
```

| Line | What it says | Why |
|---|---|---|
| `-function {power VDD}` | In this set, the "power" role is played by net VDD | A set = named roles (power, ground, and optionally nwell/pwell for body bias). |
| `-supply {primary SS_CPU}` | The domain's main supply is SS_CPU | Replaces `set_domain_supply_net`. |

Each domain also has **supply-set handles** you can refer to later: `PD_CPU.primary`, `PD_CPU.default_isolation`, `PD_CPU.default_retention`.

> 💡 **Which style to use?** Both mean the same thing. Supply sets are the modern style and make the isolation/retention commands shorter. In an interview, knowing `set_domain_supply_net` **and** supply sets covers everything you'll be shown.

### ❓ Questions

<details>
<summary><b>Q1.</b> What is the difference between a supply port and a supply net?</summary>

Same as for signals: a **port** is where a supply enters or leaves a level of hierarchy (a chip pin, or a block's power pin). A **net** is the wire inside that level that connects ports, switch outputs and cell supply pins. `connect_supply_net` joins them.

</details>

<details>
<summary><b>Q2.</b> An isolation cell sits at PD_CPU's outputs. Which supply must power it, and why?</summary>

An **always-on** supply (VDD / SS_AON). The isolation cell's whole job is to output a clamp value **while PD_CPU is off**. If it were powered by VDD_CPU it would turn off together with the domain and output garbage. That's why isolation cells have their own supply in UPF (`-isolation_supply_set`, [§6](#6--isolation)).

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> add the supplies for the nested always-on <code>PD_TRACE</code> from the §3 exercise. Use supply sets.</summary>

```tcl
create_supply_net VDD_CORE1                                      ;# switched by core1's switch
create_supply_set SS_CORE1 -function {power VDD_CORE1} -function {ground VSS}

create_power_domain PD_CORE1 -elements {u_core1}         -supply {primary SS_CORE1}
create_power_domain PD_TRACE -elements {u_core1/u_trace} -supply {primary SS_AON}
```

**Why:** PD_TRACE simply uses the **always-on** set SS_AON as its primary supply. Physically, the P&R tool must then bring the always-on rail **into** the switched core1 region to reach the trace cells (an "always-on island"). This is real cost: extra routing, and the reason designers try to avoid nested always-on logic.

</details>

---

## 5. 🔌 Power switches

### 🧠 Idea

The **power switch** (header) connects the always-on supply to the switched supply when its control input is on. UPF describes it like a small component: input supply, output supply, control pin, acknowledge pin, and the conditions for ON and OFF.

```text
                       ┌──────────── SW_CPU ─────────────┐
     VDD ──────────────► vin                       vout  ├──────► VDD_CPU (PD_CPU's supply)
                       │                                 │
     u_pmu/pwr_en ─────► en   (ON when en = 1)           │
                       │                           ack   ├──────► u_pmu/pwr_ack
                       └─────────────────────────────────┘
     In silicon: hundreds of header cells in a daisy chain. ack = the end of the chain (low-power PG4).
```

### 🛠️ Basic code

```tcl
create_power_switch SW_CPU \
  -domain             PD_CPU                \
  -input_supply_port  {vin  VDD}            \
  -output_supply_port {vout VDD_CPU}        \
  -control_port       {en   u_pmu/pwr_en}   \
  -ack_port           {ack  u_pmu/pwr_ack}  \
  -on_state           {ON   vin {en}}       \
  -off_state          {OFF  {!en}}
```

| Option | What it says | Why it's needed |
|---|---|---|
| `-domain PD_CPU` | The switch belongs to PD_CPU | Tells P&R where to place the switch cells: spread over PD_CPU's area. |
| `-input_supply_port {vin VDD}` | Switch input pin `vin`, connected to net VDD | The always-on source. |
| `-output_supply_port {vout VDD_CPU}` | Output pin `vout` drives net VDD_CPU | This is what makes VDD_CPU a **switched** net. |
| `-control_port {en u_pmu/pwr_en}` | Control pin `en`, driven by the PMU's `pwr_en` | Links the RTL control signal to the switch. |
| `-ack_port {ack u_pmu/pwr_ack}` | The switch's acknowledge drives `pwr_ack` | The PMU waits for it before restoring state ([PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-)). |
| `-on_state {ON vin {en}}` | When `en` is true, `vout` follows `vin` | Defines ON. |
| `-off_state {OFF {!en}}` | When `en` is false, `vout` is off | Defines OFF. |

> ⚠️ **RTL gotcha:** in your RTL, `pwr_ack` is an input of `u_pmu` with **no driver**: the switch that drives it only exists in UPF. Plain RTL simulation sees `z` on it. The power-aware simulator models the switch (with an ack delay), and the netlist has real switch cells.

### ❓ Questions

<details>
<summary><b>Q1.</b> Who must drive the switch's control signal, and why?</summary>

Logic in an **always-on** domain (the PMU). If the control came from inside PD_CPU, then once PD_CPU is off the control would be X, and the switch could never be turned back on. A static checker flags this ([§12](#12--static-low-power-checks-clp)).

</details>

<details>
<summary><b>Q2.</b> Why do power switches have an acknowledge output at all?</summary>

Because power-up is **not instant**: the switch chain is turned on gradually to limit rush current (low-power [§9.3](low-power.md#93-power-gating-the-complete-picture)). The ack comes from the end of the chain and means "VDD_CPU is fully up". Restoring state or releasing isolation before that would use a half-powered domain.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> real switches often turn on in two steps: a few weak "trickle" switches first, then the strong ones. Describe a switch with two control pins, a partial-on state, and an ack delay for simulation.</summary>

```tcl
create_power_switch SW_CPU \
  -domain             PD_CPU                          \
  -input_supply_port  {vin    VDD}                    \
  -output_supply_port {vout   VDD_CPU}                \
  -control_port       {en_weak   u_pmu/pwr_en_weak}   \
  -control_port       {en_strong u_pmu/pwr_en_strong} \
  -ack_port           {ack    u_pmu/pwr_ack}          \
  -ack_delay          {ack    50ns}                   \
  -on_partial_state   {TRICKLE vin {en_weak && !en_strong}} \
  -on_state           {ON      vin {en_strong}}       \
  -off_state          {OFF     {!en_weak && !en_strong}}
```

**Why each new piece:**
- **Two control ports:** the PMU now has a 2-step sequence: `pwr_en_weak` first, wait, then `pwr_en_strong`. Charging slowly through weak switches keeps the rush current small.
- **`-on_partial_state`:** "on, but weak". The output is powered but can't supply full current. Simulation treats the domain as not fully usable yet.
- **`-ack_delay`:** for simulation only, so the ack arrives some time after the last control change, like the real chain.
- The PMU from [PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-) would get an extra state, `SWITCH_ON_WEAK`, between OFF and SWITCH_ON.

</details>

---

## 6. 🧱 Isolation

### 🧠 Idea

When PD_CPU is off, its outputs float. **Isolation cells** at the boundary force each output to a safe value while `iso_en` is active. (The cell itself, and how to pick the clamp value, is in [PG1](low-power.md#-pg1--isolation-cells-and-the-clamp-value-).) In UPF you describe:

```text
   WHICH signals      → every output of PD_CPU            (-domain, -applies_to, -elements)
   CLAMP to what      → 0, except stall_n → 1             (-clamp_value)
   CONTROLLED by      → u_pmu/iso_en, active high          (-isolation_signal, -isolation_sense)
   POWERED by         → the always-on supply              (-isolation_supply_set)
   PLACED where       → just outside u_cpu, in PD_TOP     (-location parent)
```

### 🛠️ Basic code

```tcl
# 1) default rule: every output of PD_CPU clamps to 0
set_isolation ISO_CPU_OUT \
  -domain               PD_CPU        \
  -applies_to           outputs       \
  -clamp_value          0             \
  -isolation_supply_set SS_AON        \
  -isolation_signal     u_pmu/iso_en  \
  -isolation_sense      high          \
  -location             parent

# 2) exception: the active-low stall_n must clamp to 1
set_isolation ISO_CPU_STALL \
  -domain               PD_CPU            \
  -elements             {u_cpu/stall_n}   \
  -clamp_value          1                 \
  -isolation_supply_set SS_AON            \
  -isolation_signal     u_pmu/iso_en      \
  -isolation_sense      high              \
  -location             parent
```

| Option | Why |
|---|---|
| `-applies_to outputs` | Only signals **leaving** the domain need isolation. The domain's own inputs are dead anyway when it's off. |
| `-clamp_value 0` | "No activity" for active-high signals (`req = 0`). |
| `-elements {u_cpu/stall_n}` | A more specific rule **wins** over the domain-wide rule. That's how one port gets a different clamp. |
| `-isolation_supply_set SS_AON` | The cell must stay powered while PD_CPU is off ([§4 Q2](#4--supplies-ports-nets-and-supply-sets)). |
| `-isolation_signal u_pmu/iso_en` + `-isolation_sense high` | Isolation is active when `iso_en = 1`. The signal comes from the always-on PMU. |
| `-location parent` | Put the cells **outside** `u_cpu`, in PD_TOP, where the always-on supply already is. The default, `self`, would put them **inside** the switched region, so always-on power would have to be routed in. |

**Older style (UPF 1.0)** you'll also see: the supply is given as nets, and the control is in a separate command:

```tcl
set_isolation ISO_CPU_OUT -domain PD_CPU -applies_to outputs -clamp_value 0 \
  -isolation_power_net VDD -isolation_ground_net VSS
set_isolation_control ISO_CPU_OUT -domain PD_CPU \
  -isolation_signal u_pmu/iso_en -isolation_sense high -location parent
```

### ❓ Questions

<details>
<summary><b>Q1.</b> PD_CPU's output goes to PD_GPU, another switchable domain. Both are always off together. Is isolation needed?</summary>

No. Isolation is needed only when the **source can be off while the sink is on**. If they are always off together, the clamp would never be used. The tools learn this from the **power states** ([§9](#9--power-states)) and may flag the cell as **redundant**. You can say so explicitly with `set_isolation ... -no_isolation`, or limit a strategy with `-source` / `-sink` filters.

</details>

<details>
<summary><b>Q2.</b> What is wrong with <code>-isolation_signal u_cpu/iso_en</code>?</summary>

The isolation enable comes from **inside PD_CPU**. When PD_CPU is off, `iso_en` itself is X, so the isolation cells are not reliably enabled at the exact moment they are needed. The control must come from an **always-on** domain (the PMU).

</details>

<details>
<summary><b>Q3.</b> <code>-location self</code> vs <code>-location parent</code>: what physically changes?</summary>

`self`: cells inside the switched domain, at its boundary. They need an always-on supply inside the switched region (extra routing, and secondary-supply cells). `parent`: cells in the domain above (here PD_TOP), which is always on, so the cells just use the normal always-on rail. `parent` is usually simpler. `self` is used when a block is delivered as a hard macro with its isolation already inside. (UPF 2.1 also has `fanout`: one cell at each receiver.)

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> the CPU's <code>irq_ack</code> output must hold its <b>last value</b> while off (not 0 or 1), and <code>dbg_out[7:0]</code> goes only to PD_TRACE, which is always on but doesn't care. Write the strategies.</summary>

```tcl
# hold the last value: latch-type isolation
set_isolation ISO_CPU_IRQ \
  -domain               PD_CPU            \
  -elements             {u_cpu/irq_ack}   \
  -clamp_value          latch             \
  -isolation_supply_set SS_AON            \
  -isolation_signal     u_pmu/iso_en      \
  -isolation_sense      high              \
  -location             parent

# no isolation on purpose for the debug bus (documented, so the checker doesn't complain)
set_isolation ISO_CPU_DBG \
  -domain       PD_CPU               \
  -elements     {u_cpu/dbg_out}      \
  -no_isolation
```

**Why:**
- **`-clamp_value latch`** inserts a latch-type cell that captures the value when `iso_en` rises and holds it. Use it when the receiver must keep seeing the last valid value (here a handshake). It costs a latch per bit, so use it only where needed.
- **`-no_isolation`** is an *explicit* "I know, it's fine" (e.g. the receiver ignores the value while the CPU is off). Without it, the static checker reports a missing isolation, and reviewers can't tell an intentional choice from a mistake.

</details>

---

## 7. 💾 Retention

### 🧠 Idea

Selected flops in PD_CPU are built as **retention flops**: a normal flop on VDD_CPU plus a small **shadow latch on the always-on supply** ([PG2](low-power.md#-pg2--retention-flop-)). In UPF you say:

```text
   WHICH flops      → everything in u_cpu/u_csr              (-elements)
   SHADOW powered by → the always-on supply                  (-retention_supply_set)
   SAVE when        → u_pmu/save is high                     (-save_signal)
   RESTORE when     → u_pmu/restore is high                  (-restore_signal)
   All other flops in PD_CPU are normal: lost when off, must be reset on power-up.
```

### 🛠️ Basic code

```tcl
set_retention RET_CPU_CSR \
  -domain               PD_CPU                  \
  -elements             {u_cpu/u_csr}           \
  -retention_supply_set SS_AON                  \
  -save_signal          {u_pmu/save    high}    \
  -restore_signal       {u_pmu/restore high}
```

| Option | Why |
|---|---|
| `-elements {u_cpu/u_csr}` | Retain **only** the config registers. Every retention flop is bigger and leaks, so be selective. Leave it out and **every** flop in the domain is retained. |
| `-retention_supply_set SS_AON` | The shadow latch must stay powered while VDD_CPU is off. |
| `-save_signal {u_pmu/save high}` | Save while `save = 1`. Comes from the always-on PMU. |
| `-restore_signal {u_pmu/restore high}` | Restore while `restore = 1`, after `pwr_ack` says power is back. |

**Older style:** `set_retention ... -retention_power_net VDD -retention_ground_net VSS` plus a separate `set_retention_control RET_CPU_CSR -domain PD_CPU -save_signal {...} -restore_signal {...}`.

> 💡 **What UPF does *not* do for you:** it doesn't produce the `save`/`restore` pulses at the right time. That is **your PMU RTL** ([PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-)), and power-aware simulation is how you check that the timing is right.

### ❓ Questions

<details>
<summary><b>Q1.</b> Why retain only some flops? Why not the whole CPU?</summary>

Each retention flop is ~20–30 % larger, its shadow latch **leaks all the time** (it's always on), and `save`/`restore` plus the always-on supply must be routed to every one of them. Retain what's expensive or impossible to rebuild (config, mode bits, sometimes the architectural state for a fast wake). Reset the rest, or let software restore it from memory.

</details>

<details>
<summary><b>Q2.</b> After wake-up, a retained register is X in power-aware simulation. Name two likely causes.</summary>

1. **`restore` came before power was good**: the flop wasn't powered yet when the value was copied back. Check that the PMU waits for `pwr_ack`.
2. **`save` happened with the clock still running**, or never happened: the shadow captured a changing or stale value. Also possible: the register isn't in the `-elements` list, so it's not a retention flop at all.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> the library's retention flops have a <b>single</b> control pin <code>NRET</code> (low = retain: save on the falling edge, restore on the rising edge). Change the PMU outputs and the UPF to match.</summary>

**RTL side:** one signal replaces `save` and `restore`. In the PG3 FSM, drive it low from SAVE until RESTORE:

```systemverilog
assign nret = !((st == SAVE) || (st == SWITCH_OFF) || (st == OFF) || (st == SWITCH_ON));
//  1 in RUN … ISOLATE  →  falls entering SAVE (save)  →  rises entering RESTORE (restore)
```

**UPF side:** describe both actions with the same signal and opposite edges:

```tcl
set_retention RET_CPU_CSR \
  -domain               PD_CPU                     \
  -elements             {u_cpu/u_csr}              \
  -retention_supply_set SS_AON                     \
  -save_signal          {u_pmu/nret negedge}       \
  -restore_signal       {u_pmu/nret posedge}
```

**Why:** single-pin ("balloon-free" / live-slave) retention flops are common because they save one always-on control wire per flop. The **behaviour** is the same (save, hold, restore). Only the protocol on the wire changes, and UPF's `-save_signal`/`-restore_signal` can describe edges as well as levels.

</details>

---

## 8. 🪜 Level shifters

### 🧠 Idea

Now add `u_dsp` on its own rail, **VDD_LOW = 0.7 V**, while the rest of the chip runs at 0.9 V. A signal crossing between them needs a **level shifter**:

```text
     0.7 V domain (PD_DSP)                      0.9 V domain (PD_TOP)
     "1" = 0.7 V  ────►[LS low→high]────► "1" = 0.9 V      ← NEEDED: 0.7 V can't fully turn off the
                                                              0.9 V gate's PMOS → slow + leaky (crowbar)
     "1" = 0.7 V  ◄────[LS high→low]◄──── "1" = 0.9 V      ← often a simple buffer, but the tools
                                                              still want a cell from the right family
```

### 🛠️ Basic code

```tcl
create_supply_port VDD_LOW
create_supply_net  VDD_LOW
connect_supply_net VDD_LOW -ports {VDD_LOW}
create_supply_set  SS_LOW -function {power VDD_LOW} -function {ground VSS}
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_LOW}

# signals leaving the 0.7 V domain: shift up
set_level_shifter LS_DSP_OUT \
  -domain     PD_DSP       \
  -applies_to outputs      \
  -rule       low_to_high  \
  -location   parent

# signals entering the 0.7 V domain: shift down
set_level_shifter LS_DSP_IN \
  -domain     PD_DSP       \
  -applies_to inputs       \
  -rule       high_to_low  \
  -location   self
```

| Option | Why |
|---|---|
| `-applies_to outputs` + `-rule low_to_high` | DSP outputs go from 0.7 V up to 0.9 V receivers. |
| `-applies_to inputs` + `-rule high_to_low` | Inputs come down from 0.9 V. |
| `-location parent` (up-shifter) | A low→high shifter's output side runs on the **high** supply, so it sits naturally in the 0.9 V parent. |
| `-location self` (down-shifter) | A down-shifter's output runs on the **low** supply, so it sits inside PD_DSP. |

> 💡 **Isolation + level shift at once:** if PD_DSP could also be switched off, its outputs would need both. Libraries have combined **enable level shifters** (ELS) that do both in one cell. In UPF you still write both strategies, and the tool maps them to one cell.

### ❓ Questions

<details>
<summary><b>Q1.</b> Why is low→high dangerous without a shifter, but high→low often harmless?</summary>

Low→high: a 0.7 V "1" on a gate powered at 0.9 V leaves the PMOS's |V<sub>GS</sub>| = 0.2 V. That can be near or above |V<sub>t</sub>|, so the PMOS is **partly on** while the NMOS is on, giving static crowbar current, a slow transition and a weak noise margin. High→low: a 0.9 V input on a 0.7 V gate turns the NMOS fully on and the PMOS fully off. Logically fine, though oxide reliability and timing characterization still matter, which is why flows still require a proper cell.

</details>

<details>
<summary><b>Q2.</b> PD_DSP uses DVFS: it can run at 0.7 V <b>or</b> 0.9 V. How does that change things?</summary>

Shifters are needed if the voltages differ in **any** legal state. With DVFS, the DSP is sometimes lower and sometimes equal (or higher), so use `-rule both` (or shifters that work in both directions) on every crossing. The tools find these states from the **power states** ([§9](#9--power-states)).

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> PD_DSP is now also switchable (VDD_LOW → switch → VDD_DSP) and runs at 0.7 or 0.9 V. Write the complete set of boundary strategies for its outputs into PD_TOP.</summary>

```tcl
create_supply_net VDD_DSP
create_supply_set SS_DSP -function {power VDD_DSP} -function {ground VSS}
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_DSP}

create_power_switch SW_DSP \
  -domain             PD_DSP                    \
  -input_supply_port  {vin  VDD_LOW}            \
  -output_supply_port {vout VDD_DSP}            \
  -control_port       {en   u_pmu/dsp_pwr_en}   \
  -ack_port           {ack  u_pmu/dsp_pwr_ack}  \
  -on_state           {ON   vin {en}}           \
  -off_state          {OFF  {!en}}

# 1) isolation: DSP can be OFF while TOP is ON
set_isolation ISO_DSP_OUT \
  -domain               PD_DSP             \
  -applies_to           outputs            \
  -clamp_value          0                  \
  -isolation_supply_set SS_AON             \
  -isolation_signal     u_pmu/dsp_iso_en   \
  -isolation_sense      high               \
  -location             parent

# 2) level shifting: the DSP voltage can be lower OR equal
set_level_shifter LS_DSP_OUT \
  -domain     PD_DSP    \
  -applies_to outputs   \
  -rule       both      \
  -location   parent
```

**Why:**
- The domain is now both **switchable** (needs isolation) and **multi-voltage** (needs level shifting). The tools will usually map the pair onto one **enable level shifter** cell at each output.
- `-rule both` because the DSP voltage can be lower or equal to TOP's, depending on the DVFS point.
- The isolation is powered by **SS_AON** and controlled by the always-on PMU, exactly as in §6.

</details>

---

## 9. 📋 Power states

### 🧠 Idea

So far we've said *what can* turn off. The tools also need to know **which combinations actually happen**. That decides where isolation and level shifters are **needed**, and where they would be useless:

```text
   Legal states of the chip           VDD (TOP)   VDD_CPU      VDD_LOW (DSP)
   ─────────────────────────          ─────────   ──────────   ─────────────
   RUN                                0.9 V       0.9 V (on)   0.7 V
   CPU_OFF                            0.9 V       OFF          0.7 V
   (never: TOP off while CPU on — not listed, so the tools know it can't happen)
```

From that table the tools work out every crossing:

| Crossing | In RUN | In CPU_OFF | So the tools need |
|---|---|---|---|
| PD_CPU → PD_TOP | 0.9 → 0.9 | **OFF → on** | **Isolation** (source can be off while sink is on) |
| PD_TOP → PD_CPU | 0.9 → 0.9 | on → OFF | Nothing (a dead receiver doesn't care) |
| PD_DSP → PD_TOP | **0.7 → 0.9** | 0.7 → 0.9 | **Level shifter, low → high** |
| PD_TOP → PD_DSP | **0.9 → 0.7** | 0.9 → 0.7 | **Level shifter, high → low** |
| PD_CPU → PD_DSP | 0.9 → 0.7 | **OFF → on** | **Isolation + level shifter** |

### 🛠️ Basic code: the power state table (PST)

The classic form. It's still very common, and interviewers like it because it **is** the table above:

```tcl
# 1) the possible states (voltages) of each supply
add_port_state VDD         -state {HV 0.9}
add_port_state VDD_LOW     -state {LV 0.7}
add_port_state SW_CPU/vout -state {CPU_ON 0.9} -state {CPU_OFF off}

# 2) the table: one column per supply, one row per legal chip state
create_pst SOC_PST     -supplies          {VDD  VDD_CPU  VDD_LOW}
add_pst_state RUN      -pst SOC_PST -state {HV   CPU_ON   LV}
add_pst_state CPU_OFF  -pst SOC_PST -state {HV   CPU_OFF  LV}
```

| Line | What it says | Why |
|---|---|---|
| `add_port_state VDD -state {HV 0.9}` | VDD has one state, called HV, at 0.9 V | Names the voltage so the table can refer to it. |
| `add_port_state SW_CPU/vout ...` | The switch output is either 0.9 V or `off` | The switched supply gets its states from the switch's output port. |
| `create_pst ... -supplies {...}` | The table's columns | Order matters: each row lists states in this order. |
| `add_pst_state RUN ...` | One legal row | **Anything not listed is illegal**, so the tools don't protect against it. |

### 🛠️ The same thing with `add_power_state` (UPF 2.1+)

Newer UPF attaches states to **supply sets** and **domains**:

```tcl
add_power_state PD_CPU.primary -supply \
  -state {ON  -supply_expr {power == `{FULL_ON, 0.9} && ground == `{FULL_ON, 0.0}} -simstate NORMAL} \
  -state {OFF -supply_expr {power == `{OFF}} -simstate CORRUPT}

add_power_state PD_CPU -domain \
  -state {RUN   -logic_expr {PD_CPU.primary == ON}} \
  -state {SLEEP -logic_expr {PD_CPU.primary == OFF}}
```

| Piece | Meaning |
|---|---|
| `PD_CPU.primary` | The domain's primary supply set (a handle, [§4](#4--supplies-ports-nets-and-supply-sets)) |
| ``-supply_expr {power == `{FULL_ON, 0.9}}`` | "This state = the power net is fully on at 0.9 V" |
| `-simstate NORMAL / CORRUPT` | What simulation does in that state: logic works, or everything goes X ([§11](#11--power-aware-simulation-what-happens-to-your-rtl)) |
| `-logic_expr {PD_CPU.primary == ON}` | Domain states built from supply-set states (or from control signals) |

> 💡 The PST and `add_power_state` describe the same thing. Learn the PST first: it's a table, and you can explain every isolation and level-shifter decision from it.

### ❓ Questions

<details>
<summary><b>Q1.</b> You forget to list the state "CPU_OFF" in the PST. What happens?</summary>

The tools think PD_CPU is **never** off while PD_TOP is on, so **no isolation is needed**. Synthesis inserts none, and static checks may even flag your `set_isolation` as **redundant**. In silicon, when software turns the CPU off, its X outputs flow into the always-on logic. **The PST must list every state the PMU and software can create.**

</details>

<details>
<summary><b>Q2.</b> Why is "TOP off while CPU on" usually illegal?</summary>

The PMU, the switch control and the isolation control all live in TOP. If TOP were off, nothing could control the CPU domain's power. Also, the switch takes its input from TOP's always-on supply. Leaving it out of the table tells the tools they don't need isolation on TOP → CPU signals.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> write the PST for the dual-core cluster from §3 (core0, core1, L2; L2 may turn off only when both cores are off). Then list which crossings need isolation.</summary>

```tcl
add_port_state VDD          -state {ON 0.9}
add_port_state SW_C0/vout   -state {C0_ON 0.9} -state {C0_OFF off}
add_port_state SW_C1/vout   -state {C1_ON 0.9} -state {C1_OFF off}
add_port_state SW_L2/vout   -state {L2_ON 0.9} -state {L2_OFF off}

create_pst CLUSTER_PST           -supplies {VDD  VDD_C0  VDD_C1  VDD_L2}
add_pst_state ALL_ON      -pst CLUSTER_PST -state {ON   C0_ON   C1_ON   L2_ON}
add_pst_state C1_OFF      -pst CLUSTER_PST -state {ON   C0_ON   C1_OFF  L2_ON}
add_pst_state C0_OFF      -pst CLUSTER_PST -state {ON   C0_OFF  C1_ON   L2_ON}
add_pst_state CORES_OFF   -pst CLUSTER_PST -state {ON   C0_OFF  C1_OFF  L2_ON}
add_pst_state CLUSTER_OFF -pst CLUSTER_PST -state {ON   C0_OFF  C1_OFF  L2_OFF}
```

Reading the table, crossing by crossing:

| Crossing | Is there a state with source OFF and sink ON? | Isolation? |
|---|---|:-:|
| core0 → L2 | Yes: C0_OFF, CORES_OFF | ✅ |
| core1 → L2 | Yes: C1_OFF, CORES_OFF | ✅ |
| L2 → core0 / core1 | No: L2 is off only when both cores are off | ❌ (would be redundant) |
| core0 ↔ core1 | Yes: C0_OFF or C1_OFF | ✅ both directions |
| any cluster domain → TOP | Yes | ✅ |

**Why this matters:** the rule "L2 off only when cores are off" exists **only** in the PST. It saves isolation cells on every L2 → core signal (often hundreds of bits), and it is a promise your PMU and software must keep.

</details>

---

## 10. 📄 The complete UPF file

Everything from §3–§9 for the running example, in one file (supply-set style):

```tcl
#==============================================================================
# soc_top.upf : power intent for soc_top
#   PD_TOP : always on, VDD = 0.9 V        (u_pmu, u_bus, ...)
#   PD_CPU : switchable, VDD_CPU via SW_CPU (u_cpu, u_csr retained)
#   PD_DSP : always on, own rail VDD_LOW = 0.7 V (u_dsp)
#==============================================================================
upf_version 2.1
set_scope /

#---------------------------------------------------------- supplies (§4)
create_supply_port VDD
create_supply_port VDD_LOW
create_supply_port VSS
create_supply_net  VDD
create_supply_net  VDD_LOW
create_supply_net  VSS
create_supply_net  VDD_CPU                       ;# driven by SW_CPU
connect_supply_net VDD     -ports {VDD}
connect_supply_net VDD_LOW -ports {VDD_LOW}
connect_supply_net VSS     -ports {VSS}

create_supply_set SS_AON -function {power VDD}     -function {ground VSS}
create_supply_set SS_CPU -function {power VDD_CPU} -function {ground VSS}
create_supply_set SS_LOW -function {power VDD_LOW} -function {ground VSS}

#---------------------------------------------------------- domains (§3)
create_power_domain PD_TOP -include_scope    -supply {primary SS_AON}
create_power_domain PD_CPU -elements {u_cpu} -supply {primary SS_CPU}
create_power_domain PD_DSP -elements {u_dsp} -supply {primary SS_LOW}

#---------------------------------------------------------- power switch (§5)
create_power_switch SW_CPU \
  -domain             PD_CPU                \
  -input_supply_port  {vin  VDD}            \
  -output_supply_port {vout VDD_CPU}        \
  -control_port       {en   u_pmu/pwr_en}   \
  -ack_port           {ack  u_pmu/pwr_ack}  \
  -on_state           {ON   vin {en}}       \
  -off_state          {OFF  {!en}}

#---------------------------------------------------------- isolation (§6)
set_isolation ISO_CPU_OUT \
  -domain               PD_CPU            \
  -applies_to           outputs           \
  -clamp_value          0                 \
  -isolation_supply_set SS_AON            \
  -isolation_signal     u_pmu/iso_en      \
  -isolation_sense      high              \
  -location             parent

set_isolation ISO_CPU_STALL \
  -domain               PD_CPU            \
  -elements             {u_cpu/stall_n}   \
  -clamp_value          1                 \
  -isolation_supply_set SS_AON            \
  -isolation_signal     u_pmu/iso_en      \
  -isolation_sense      high              \
  -location             parent

#---------------------------------------------------------- retention (§7)
set_retention RET_CPU_CSR \
  -domain               PD_CPU                 \
  -elements             {u_cpu/u_csr}          \
  -retention_supply_set SS_AON                 \
  -save_signal          {u_pmu/save    high}   \
  -restore_signal       {u_pmu/restore high}

#---------------------------------------------------------- level shifters (§8)
set_level_shifter LS_DSP_OUT -domain PD_DSP -applies_to outputs -rule low_to_high -location parent
set_level_shifter LS_DSP_IN  -domain PD_DSP -applies_to inputs  -rule high_to_low -location self

#---------------------------------------------------------- power states (§9)
add_port_state VDD         -state {HV 0.9}
add_port_state VDD_LOW     -state {LV 0.7}
add_port_state SW_CPU/vout -state {CPU_ON 0.9} -state {CPU_OFF off}

create_pst SOC_PST    -supplies          {VDD  VDD_CPU  VDD_LOW}
add_pst_state RUN     -pst SOC_PST -state {HV   CPU_ON   LV}
add_pst_state CPU_OFF -pst SOC_PST -state {HV   CPU_OFF  LV}
```

**The RTL that goes with it.** The UPF only **refers** to RTL signals. Your RTL must provide them, and nothing else:

| UPF refers to | Must exist in RTL | Notes |
|---|---|---|
| `u_pmu/pwr_en`, `u_pmu/pwr_ack` | PMU output and input ports | `pwr_ack` has no RTL driver: the switch drives it. |
| `u_pmu/iso_en` | PMU output | Always-on logic. |
| `u_pmu/save`, `u_pmu/restore` | PMU outputs | Timing set by your FSM ([PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-)). |
| `u_cpu/stall_n`, `u_cpu/u_csr` | A port and an instance | Renaming them in RTL breaks the UPF. Keep the two in sync. |
| Isolation cells, retention flops, switches, level shifters | **Not** in RTL | Inserted by the tools from this file. |

> 💡 The domain's **clock gating** (`clk_en` → ICG) and **domain reset** (`dom_rst_n`) are ordinary RTL, not UPF.

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> load the same CPU UPF twice, once for each of two CPU instances, using <code>load_upf -scope</code>. What must change in the CPU's UPF to make that possible?</summary>

Write the CPU's own intent **relative to the CPU** (a block-level UPF), then load it once per instance:

```tcl
#----- cpu.upf  (block level: names are relative to the cpu instance)
upf_version 2.1
create_power_domain PD_CORE -include_scope
set_retention RET_CSR -domain PD_CORE -elements {u_csr} \
  -save_signal {save high} -restore_signal {restore high}
```

```tcl
#----- soc_top.upf  (chip level)
load_upf cpu.upf -scope u_cpu0
load_upf cpu.upf -scope u_cpu1
```

**What must change:**
- Every name inside `cpu.upf` is relative to the block (`u_csr`, not `u_cpu/u_csr`), and `-include_scope` means "this instance".
- Control signals become the block's **own ports** (`save`, `restore`). The chip-level RTL connects each instance's ports to its own PMU outputs.
- Supplies, switches and isolation **to the rest of the chip** stay in the chip-level file, because they depend on where each instance sits. This is the "hierarchical UPF" method big SoCs use, so that each block team owns its own UPF.

</details>

---

## 11. 🧪 Power-aware simulation: what happens to your RTL

### 🧠 Idea

A power-aware simulator reads RTL **and** UPF. When a domain's supply is off, it does what silicon would do:

| Situation | What the simulator does | What it's modelling |
|---|---|---|
| Domain supply OFF | Every flop, latch and driven wire in the domain → **X** (simstate CORRUPT) | No power = unknown values |
| Isolation enabled | Inserts a **virtual isolation cell**: output = clamp value | The cells synthesis will add |
| `save` / `restore` | Copies flop ↔ virtual shadow latch | Retention flops |
| Domain back ON | Flops **stay X** until reset or written. `initial` blocks do **not** run again. | Real flops power up random |
| Level shifter on a dead supply | Output X | A real shifter needs both supplies |

So a missing reset or a wrong sequence shows up as **X in the always-on logic**, which is exactly the bug class from [PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-).

### 🛠️ Basic code: driving supplies from the testbench

The IEEE 1801 standard defines a SystemVerilog package, `UPF`, that the power-aware simulator provides. The testbench turns the **chip supply pins** on; the switch model drives `VDD_CPU` from `pwr_en` by itself.

```systemverilog
module tb;
  import UPF::*;                       // provided by the power-aware simulator

  soc_top dut (/* ... */);

  initial begin
    supply_on ("tb/dut/VDD",     0.9);  // always-on rail
    supply_on ("tb/dut/VDD_LOW", 0.7);  // DSP rail
    supply_on ("tb/dut/VSS",     0.0);  // ground
    // ... reset, run traffic, request sleep and wake through the PMU ...
  end
endmodule
```

Run it by giving the simulator the UPF as well, e.g. `-upf soc_top.upf` (VCS), `-lps_1801 soc_top.upf` (Xcelium), `-pa_upf soc_top.upf` (Questa). Exact options and path formats differ by tool.

### What it looks like

This is the trace (shortened) from the low-power [PG3](low-power.md#-pg3--the-power-controller-sequence-fsm-) simulation (corruption modelled by hand there, because Icarus has no UPF support). A power-aware simulator gives the same picture automatically:

```text
  state        retained normal iso_out
  STOP_CLK        1       1      1
  ISOLATE         1       1      0     ← virtual isolation cell clamps
  OFF             x       x      0     ← simstate CORRUPT: whole domain X, blocked by isolation
  SWITCH_ON       x       0      0     ← domain reset makes normal flops known
  RESTORE         1       0      0     ← retention restored the shadow value
  RUN             1       1      1
```

### ❓ Questions

<details>
<summary><b>Q1.</b> A register in PD_CPU is initialized with <code>initial cfg = 8'h01;</code> and has no reset. It works in RTL simulation. What happens in power-aware simulation after the first power cycle?</summary>

It becomes **X** at power-off and **stays X** after power-on: `initial` blocks only run at time 0, and nothing re-initializes the flop. In silicon it would power up random, so this is a **real bug** the power-aware simulation found. Fix: a reset on the domain reset, or make it a retention flop.

</details>

<details>
<summary><b>Q2.</b> Power-aware simulation shows X in PD_TOP right after wake-up, for exactly one cycle. Where do you look first?</summary>

The **order** of the last power-up steps: isolation released before (a) `pwr_ack`, (b) restore, or (c) the domain reset finished. Look at the cycle where `iso_en` falls and check every PD_CPU output feeding PD_TOP at that moment. Also check that `iso_en` is not decoded combinationally from the FSM state (a glitch can open isolation briefly).

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> write a reusable SystemVerilog checker for power-aware simulation that checks, on every power cycle: (1) no X ever reaches PD_TOP, (2) retained registers come back with the value they had before sleep, (3) non-retained registers are at their reset value when isolation is released.</summary>

```systemverilog
module pa_power_cycle_checks (
  input logic       clk,           // always-on clock
  input logic       iso_en,
  input logic [7:0] csr_q,         // a RETAINED register inside PD_CPU
  input logic [7:0] cnt_q,         // a NORMAL register inside PD_CPU (reset value 0)
  input logic [7:0] out_iso        // PD_CPU outputs after isolation, as PD_TOP sees them
);
  logic [7:0] csr_before;
  logic       iso_q = 1'b0;        // iso_en one clock ago
  int errors = 0, cycles_checked = 0;

  always @(posedge clk) begin
    cycles_checked++;

    if ($isunknown(out_iso)) begin                         // rule 1: no X ever reaches PD_TOP
      errors++; $display("ERROR @%0t: X on isolated outputs", $time); end

    if (!iso_q && iso_en)                                  // isolation just started:
      csr_before = csr_q;                                  //   remember the state to retain

    if (iso_q && !iso_en) begin                            // isolation just released:
      if (csr_q !== csr_before) begin                      // rule 2: retained state is back
        errors++; $display("ERROR @%0t: retained csr=%h, expected %h", $time, csr_q, csr_before); end
      if (cnt_q !== 8'd0) begin                            // rule 3: normal state was reset
        errors++; $display("ERROR @%0t: non-retained cnt=%h, expected reset value 00", $time, cnt_q); end
    end

    iso_q = iso_en;
  end

  final $display("power-cycle checks: %0d cycles, %0d errors", cycles_checked, errors);
endmodule
```

**Result** (Icarus, with the PG3 PMU and a hand-written model of the CPU domain that goes X when off):

```text
correct PMU:                         power-cycle checks: 30 cycles, 0 errors
PMU without the domain reset:        ERROR @255: X on isolated outputs
                                     ERROR @255: non-retained cnt=xx, expected reset value 00
                                     ERROR @265: X on isolated outputs   ... (6 errors)
```

**Why it's written this way**

| Choice | Why |
|---|---|
| Everything sampled on the **always-on clock** | The first version used `@(negedge iso_en)`. It fired falsely: at time 0 (`iso_en` going X → 0), and on a **zero-width glitch** of the combinational `iso_en` decode in the simulator. Sampling on the clock, like SVA does, avoids both. (Also a reason to register `iso_en` in the PMU.) |
| `$isunknown` | One call checks every bit for X or Z. |
| Remember the value when isolation **starts** | That's the last moment the retained register is guaranteed valid before power-off. |
| Check at the moment isolation is **released** | That's when PD_CPU's state becomes visible to the rest of the chip again. |

</details>

---

## 12. 🔍 Static low-power checks (CLP)

### 🧠 Idea

Simulation only checks the scenarios you run. **Static** low-power checkers (Cadence Conformal Low Power "CLP", Synopsys VC LP, Siemens Questa Power Aware / PA-Lint, ...) read RTL or netlist **plus UPF** and check **every crossing in every power state**, without vectors.

| Check | Example of what it catches |
|---|---|
| **Missing isolation** | A PD_CPU output reaches PD_TOP with no isolation, although the PST has CPU off while TOP is on |
| **Redundant isolation** | Isolation between two domains that are always on or off together |
| **Isolation control from a switchable domain** | `-isolation_signal u_cpu/iso_en` |
| **Isolation supply can be off** | `-isolation_supply_set SS_CPU` |
| **Wrong clamp** | Clamp 0 on an active-low reset or a stall (needs design knowledge, often a waiver review) |
| **Missing level shifter** | Voltages differ in some PST state and there's no LS on the crossing |
| **Retention control from a switchable domain** | `save`/`restore` driven from inside PD_CPU |
| **Switch control from a switchable domain** | `pwr_en` comes from the domain it switches |
| **Netlist checks** (after synthesis/P&R) | Every inserted cell's supply pins (including secondary pins of ISO/LS/retention cells) are connected to the right rails, and the always-on buffers really are always on |

### ❓ Questions

<details>
<summary><b>Q1.</b> Why run static checks at all if you already do power-aware simulation?</summary>

Simulation checks only the states, transitions and signals that your tests exercise. A crossing that a test never toggles, or a power state the tests never enter, is never checked. Static checks are **exhaustive over structure**: every crossing, every PST state. They're fast and catch whole classes of mistakes early (even on RTL + UPF, before synthesis). Then they run again on the netlist to check the inserted cells.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> find the bugs. This UPF has <b>six</b> mistakes that a static checker (or a careful reviewer) would flag. Find them, then fix them.</summary>

```tcl
# (supplies, supply sets, PD_DSP and the add_port_state lines are as in §10; not repeated here)
create_power_domain PD_TOP -include_scope    -supply {primary SS_AON}
create_power_domain PD_CPU -elements {u_cpu} -supply {primary SS_CPU}

create_power_switch SW_CPU -domain PD_CPU \
  -input_supply_port {vin VDD} -output_supply_port {vout VDD_CPU} \
  -control_port {en u_cpu/pwr_en} \
  -on_state {ON vin {en}} -off_state {OFF {!en}}

set_isolation ISO_CPU_OUT -domain PD_CPU -applies_to outputs -clamp_value 0 \
  -isolation_supply_set SS_CPU \
  -isolation_signal u_cpu/iso_en -isolation_sense high -location parent

set_retention RET_CPU_CSR -domain PD_CPU -elements {u_cpu/u_csr} \
  -retention_supply_set SS_AON \
  -save_signal {u_pmu/save high} -restore_signal {u_cpu/restore high}

set_level_shifter LS_DSP_OUT -domain PD_DSP -applies_to outputs -rule high_to_low -location parent

create_pst SOC_PST    -supplies          {VDD  VDD_CPU  VDD_LOW}
add_pst_state RUN     -pst SOC_PST -state {HV   CPU_ON   LV}
```

**Answers**

| # | Mistake | Why it's wrong | Fix |
|---|---|---|---|
| 1 | `-control_port {en u_cpu/pwr_en}` | The switch is controlled from the domain it turns off, so it can never turn back on. | `u_pmu/pwr_en` |
| 2 | `-isolation_supply_set SS_CPU` | The isolation cells lose power exactly when they're needed. | `SS_AON` |
| 3 | `-isolation_signal u_cpu/iso_en` | The isolation enable is X when the CPU is off. | `u_pmu/iso_en` |
| 4 | `-restore_signal {u_cpu/restore high}` | Restore is driven from the domain being restored, so it's X when it matters. | `u_pmu/restore` |
| 5 | `-rule high_to_low` on DSP **outputs** | DSP (0.7 V) → TOP (0.9 V) is **low → high**. | `-rule low_to_high` |
| 6 | PST has no `CPU_OFF` row | The tools think the CPU is never off, so isolation is "redundant" and may be left out. | `add_pst_state CPU_OFF -pst SOC_PST -state {HV CPU_OFF LV}` |

Also worth mentioning: the switch has **no `-ack_port`**, so the PMU can't know when power is good. Not always an error, but a review comment.

</details>

---

## 13. 🏭 Implementation: synthesis, place-and-route, UPF'

### 🧠 Idea

The same UPF follows the design down the flow. Each tool **implements** part of it and writes out an updated UPF that describes what it built:

```text
   RTL + UPF
      │  SYNTHESIS: inserts isolation + level shifter cells, maps retention flops,
      │             keeps switches as "to be placed"
      ▼
   netlist + UPF'   (UPF' = same intent + the names of the inserted cells and their supplies)
      │  PLACE & ROUTE: places switch cells over PD_CPU, routes VDD / VDD_CPU / VSS rails,
      │                 connects secondary supply pins, inserts always-on buffers
      ▼
   PG netlist (with power pins) + UPF''
      │  SIGN-OFF: static checks (CLP) on the PG netlist, low-power-aware equivalence (LEC),
      │            IR drop / rush-current analysis of the switch network
      ▼
   GDS
```

| Step | What it does with the UPF | What you check |
|---|---|---|
| **Synthesis** | Inserts **isolation** and **level shifter** cells at the boundaries. Replaces retention elements with **retention flops**. Picks library cells for each strategy. | Count and placement of inserted cells; no strategy left unimplemented |
| **UPF'** | Written by synthesis: original intent + "this strategy is implemented by these instances" | Static checks on netlist + UPF' |
| **LEC** | Compares RTL + UPF vs netlist + UPF'. The tool knows ISO cells are transparent when `iso_en = 0`. | Equivalent with isolation off **and** correct clamps with it on |
| **Place & route** | Places **power switch** cells (as columns or a ring around PD_CPU), builds the daisy chain, routes **always-on** supplies to ISO/retention/AON cells inside switched regions | IR drop through switches, rush current, wake-up time, PG connectivity |

> 💡 **Secondary supply pins:** isolation cells, level shifters, retention flops and always-on buffers have an **extra** supply pin (for example a retention flop: VDD_CPU for the main flop, VDD for the shadow latch). Connecting those pins correctly is a big part of what the UPF tells P&R.

### ❓ Questions

<details>
<summary><b>Q1.</b> Why does synthesis write out a new UPF (UPF') instead of the original?</summary>

The original UPF says *what* to do (strategies). After synthesis, real cells exist that implement those strategies, each with supply pins. UPF' records **which instances implement which strategy** and how their supplies connect, so the next tools (P&R, LEC, static checks) don't re-insert cells or misread them.

</details>

<details>
<summary><b>Q2.</b> P&R spreads power switches over PD_CPU in columns. Why not put them all in one corner?</summary>

All of PD_CPU's current flows through the switches. One corner would give a long, resistive path to the far side of the domain, so there would be a large **IR drop** there and slow logic. Spreading the switches keeps every cell close to one. It also makes the daisy chain long and even, which controls rush current.

</details>

<details>
<summary>🏋️ <b>Optional advanced coding question:</b> for the complete UPF in §10, <code>u_cpu</code> has 40 output bits (one of them <code>stall_n</code>), 70 input bits, and <code>u_csr</code> has 128 flops; <code>u_dsp</code> has 20 outputs and 30 inputs. List every cell the tools insert, how many, and which supplies each one connects to.</summary>

| Strategy | Cells | Count | Primary supply | Secondary / notes |
|---|---|--:|---|---|
| `ISO_CPU_OUT` (clamp 0) | AND-type isolation | 39 | SS_AON (in PD_TOP, `-location parent`) | — |
| `ISO_CPU_STALL` (clamp 1) | OR-type isolation | 1 | SS_AON | More specific rule wins over the domain rule |
| CPU inputs | none | 0 | — | A dead receiver needs no isolation |
| `RET_CPU_CSR` | Retention flops | 128 | SS_CPU (main flop) | SS_AON for the shadow, plus `save`/`restore` routed to all 128 |
| `LS_DSP_OUT` (low → high) | Up-shifters | 20 | VDD (output side) | VDD_LOW (input side) |
| `LS_DSP_IN` (high → low) | Down-shifters | 30 | VDD_LOW (output side) | (input side VDD, depending on the cell) |
| `SW_CPU` | Header switch cells | many (sized for current and IR drop) | VDD in, VDD_CPU out | Chained; end of chain → `pwr_ack` |

**Why this exercise matters:** it shows you can read a UPF file and predict the hardware it produces, including where the always-on supply has to reach. That's the core skill interviewers test with UPF questions.

</details>

---

## 14. 🎤 Interview question bank

| Question | Short answer |
|---|---|
| What is a power domain? | A group of instances that share the same primary supply, so they're on/off together and at the same voltage. |
| Where is isolation needed? | On signals going from a domain that can be **off** to one that is **on** at the same time (from the PST). |
| Clamp 0 or clamp 1? | The value that means "inactive" to the receiver: 0 for active-high, 1 for active-low. |
| Who controls isolation, retention and switches? | Logic in an **always-on** domain (the PMU). |
| What supply powers an isolation cell? | An always-on supply (`-isolation_supply_set`). |
| `-location parent` vs `self`? | Outside the switched domain (simpler, always-on there) vs inside it (needs always-on routing in). |
| What's a retention flop? | A flop with a shadow latch on the always-on supply. `save` copies to the shadow, `restore` copies back. |
| Why not retain every flop? | Area (+20–30 %), always-on leakage, always-on routing of save/restore. |
| When do you need a level shifter? | When the two sides' voltages differ in **any** legal state. Low→high is the dangerous direction. |
| What is a PST? | A table of the legal combinations of supply states. The tools derive isolation/LS needs from it. |
| What happens to a domain's flops in power-aware simulation when it's off? | They become X, and stay X after power-up until reset, written, or restored. |
| Why does `pwr_ack` exist? | Switches turn on gradually (rush current). Ack = the domain is fully powered. |
| Correct power-down order? | Stop clock → isolate → save → switch off. |
| Correct power-up order? | Switch on (wait for ack, hold domain reset) → restore → release isolation → clock on. |
| What does UPF **not** describe? | Clock gating, clock frequencies, the PMU's sequence. Those are RTL and SDC. |
| What is UPF'? | The UPF written after synthesis, recording which inserted cells implement each strategy. |
| What's an enable level shifter? | One cell that both isolates and level-shifts, for a crossing that is switchable **and** multi-voltage. |
| Name three static low-power check failures. | Isolation control from a switchable domain; isolation powered by a switchable supply; missing level shifter in some PST state. |

---

[⬅ Study index](README.md) · [⬅ Low-power guide](low-power.md) · [Timing guide ➡](timing.md)
