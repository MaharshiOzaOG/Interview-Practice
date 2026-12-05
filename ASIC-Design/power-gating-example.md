# 🔋 Power Gating, Block by Block: Example 2 Explained

> **What this is:** a complete power-gated block written in plain SystemVerilog, explained one piece at a time:
> - the **PMU state machine** (the controller that runs the sequence)
> - the **power switches**
> - the **clock gate**
> - **retention** (keeping a value while the power is off)
> - **isolation** (protecting the rest of the chip)
> - the **switchable domain** (the logic whose power is cut)
>
> **Every waveform in this guide is real**: it comes from simulating this exact code.
>
> **Who it is for:** anyone who knows flip-flops, FSMs and Verilog. No power-gating background is needed. Each idea is first explained in plain words, then in RTL. New terms are defined in [§0](#0--words-you-will-meet) and again where they first appear.
>
> **How to read it:**
> 1. Read the [one-minute story](#1--the-story-in-one-minute).
> 2. Look at the [big picture](#3--the-big-picture).
> 3. Read one block at a time. Each block section opens with the same big picture, with that block lit up, so you always know where you are.
> 4. Try each ❓ question before you open its ✅ answer.
>
> **Built from** sections 3.5–3.7 of your notes (the power sequence, Example 2, power-aware simulation). The PMU FSM is rewritten in your RTL coding style (`coding_style/02_Verilog_RTL.md`):
> - a **control path**: an FSM that picks a `_sel` code for each control wire
> - a **datapath**: one register per control wire
>
> **Related guides:**
> - Power-gating overview: [low-power §9.3](low-power.md#93-power-gating-the-complete-picture).
> - Smaller coding exercises: [PG1 isolation](low-power.md#-pg1--isolation-cells-and-the-clamp-value-), [PG2 retention](low-power.md#-pg2--retention-flop-), [PG3 sequence FSM](low-power.md#-pg3--the-power-controller-sequence-fsm-), [PG4 switch chain](low-power.md#-pg4-optional--daisy-chained-power-switches-with-ack).
> - The power-intent file: [UPF guide](upf.md).

## 📑 Contents

| # | Section | In one line |
|:--:|---|---|
| 0 | [📖 Words you will meet](#0--words-you-will-meet) | Every low-power term used here, in plain words |
| 1 | [🧠 The story in one minute](#1--the-story-in-one-minute) | The whole idea, told as an office room at night |
| 2 | [🧭 Where this fits: RTL, UPF and the simulator](#2--where-this-fits-rtl-upf-and-the-simulator) | Which parts you write, and which parts UPF adds |
| 3 | [🧩 The big picture](#3--the-big-picture) | Every block and every wire on one page |
| 4 | [🔁 The power sequence](#4--the-power-sequence-memorise-the-order-and-the-reasons) | 5 steps down, 5 steps up, and the reason for each |
| 5 | [🏠 Block 1: pd_core, the switchable domain](#5--block-1-pd_core-the-switchable-domain) | What "power off" does to logic |
| 6 | [🔌 Block 2: pwr_switch_chain, the power switches](#6--block-2-pwr_switch_chain-the-power-switches) | How the power is cut and brought back safely |
| 7 | [🧱 Block 3: iso_cell, the isolation clamp](#7--block-3-iso_cell-the-isolation-clamp) | How X is stopped from leaking out |
| 8 | [💾 Block 4: ret_shadow, retention](#8--block-4-ret_shadow-retention) | How the important value survives |
| 9 | [🛑 Block 5: icg_cell, the clock gate](#9--block-5-icg_cell-the-clock-gate) | How the domain clock is stopped |
| 10 | [📋 Block 6: pmu_fsm, the manager](#10--block-6-pmu_fsm-the-manager) | The FSM that does every step in order |
| 11 | [🔗 pg_top: how the wires connect](#11--pg_top-how-the-wires-connect) | Every wire: where it comes from, where it goes, what it means |
| 12 | [🎬 Watch it run, cycle by cycle](#12--watch-it-run-cycle-by-cycle) | The real trace and waveforms |
| 13 | [🧪 The testbench and the six assertions](#13--the-testbench-and-the-six-assertions) | What is checked, and why |
| 14 | [🐞 Break it on purpose](#14--break-it-on-purpose) | Four bugs, and what catches each one |
| 15 | [🔬 What a power-aware simulator does](#15--what-a-power-aware-simulator-does) | What this example does by hand |
| 16 | [📝 Memory sheet](#16--memory-sheet) | One screen to revise from |
| 17 | [🎤 Interview questions](#17--interview-questions) | With answers |
| 18 | [📄 Full code and how to run](#18--full-code-and-how-to-run) | `design.sv` and `testbench.sv` |

---

## 0. 📖 Words you will meet

| Term | Plain meaning |
|---|---|
| **Leakage power** | Power a transistor burns just by being powered, even when nothing switches. In modern processes it can be a large share of the total. |
| **Clock gating vs power gating** | **Clock gating** stops the clock, so nothing switches. That saves dynamic power, but the logic still leaks. **Power gating** disconnects the supply. That also stops the leakage, but the logic **loses its state**. |
| **Power domain** | A group of logic that shares one supply and is switched on or off as one unit. |
| **Always-on domain (AON)** | Logic that never loses power. Here: the PMU, the switches' control, the retention shadow and the isolation cells. |
| **Switchable (power-gated) domain** | Logic whose supply can be disconnected. Here: `pd_core`. |
| **PMU** | *Power management unit*: an always-on controller that turns a domain off and on in the right order. |
| **Header switch** | A large PMOS transistor between the main supply (VDD) and the domain's own supply rail. A **footer** switch is an NMOS transistor on the ground side instead. |
| **In-rush current** | The surge of current that flows when an empty domain's capacitance is charged at power-up. |
| **IR drop** | The supply-voltage dip caused by current flowing through the power grid's resistance (V = I × R). |
| **Ack (handshake)** | A reply that confirms a request is done. Here `sw_en` is the request and `sw_ack` is the reply: "the domain's supply is fully on" (or fully off). |
| **X** | "Unknown" in simulation. It models a node whose value can't be trusted, for example because it has no power. |
| **Corruption** | What a power-aware simulator does to a domain whose supply is off: every flop and output becomes X. Tools call this *simstate CORRUPT*. |
| **Isolation cell (clamp)** | A gate on an output of the switchable domain. While enabled, it forces the output to a safe constant, whatever comes in. |
| **Retention flop** | A flop with a small extra storage element that stays powered (the **shadow**, or "balloon latch"). It keeps a copy of the value while the domain is off. **Save** copies the flop into the shadow; **restore** copies it back. |
| **Cold boot / warm boot** | A cold boot is a power-up with nothing saved. A warm boot is a power-up that restores saved state. |
| **UPF** | *Unified Power Format* (IEEE 1801): a Tcl file that describes the **power intent**: domains, supplies, switches, isolation and retention. The tools insert the cells from it. |
| **Power-aware (PA) simulation** | A simulator that reads the RTL **and** the UPF, so it shows what happens when power is off (corruption, clamps, save/restore). |
| **SVA** | *SystemVerilog Assertions*. `A \|-> B` means "whenever A is true, B must be true in the same cycle". |

---

## 1. 🧠 The story in one minute

Think of the chip as an office building at night.

- The **switchable domain** (`pd_core`) is one **room**. Nobody works there at night, so we want to cut its electricity (this saves the leakage power).
- The rest of the building (the **always-on domain**) keeps running. Some of it **listens** to what comes out of that room.

Cutting the power is easy. The hard part is doing it **without breaking anything**. So a **manager** (the PMU state machine) follows a checklist, one item per clock tick:

**Evening: power-down**

| Step | What happens | In the room story | Block that does it |
|:--:|---|---|---|
| 1 | Stop the clock | "Everyone, put your pens down." | `icg_cell` |
| 2 | Turn isolation on | Put a **guard at the door**, so nothing strange walks out of the dark room | `iso_cell` |
| 3 | Save | Copy today's important number onto a **sticky note in the hallway**, where the lights stay on | `ret_shadow` |
| 4 | Reset on | Tidy the room, so tomorrow starts clean | `pd_core` reset |
| 5 | Switch off | Flip the **breaker**, then wait until the lights are really out | `pwr_switch_chain` |

**Morning: power-up**

| Step | What happens | In the room story | Block that does it |
|:--:|---|---|---|
| 1 | Switch on, wait for ack | Flip the breaker back **one row of lights at a time** (no power surge), and wait until all of them are on | `pwr_switch_chain` |
| 2 | Restore | Copy the sticky note back onto the desk | `ret_shadow` → `pd_core` |
| 3 | Reset off | The room is tidy and the note is back: work may start | `pd_core` reset |
| 4 | Isolation off | Send the guard away: what comes out of the room is real again | `iso_cell` |
| 5 | Clock on | "Start writing." | `icg_cell` |

> 💡 **The whole example in one sentence:** the PMU walks through these steps **one per clock**. Each step changes **exactly one wire**, and that wire goes to **exactly one helper block**.

---

## 2. 🧭 Where this fits: RTL, UPF and the simulator

**Is this the core RTL part of low power, separate from UPF?** For **power gating**, yes. A power-gated domain is built from three layers:

```text
 ┌───────────────────────────────────────────────────────────────────┐
 │ 1. RTL you write         pmu_fsm: the sequence and the handshakes │
 │                          pd_core: logic with a proper reset       │
 ├───────────────────────────────────────────────────────────────────┤
 │ 2. Power intent (UPF)    which domain can be switched off, plus   │
 │                          its switches, isolation and retention.   │
 │                          The tools insert those cells from it.    │
 ├───────────────────────────────────────────────────────────────────┤
 │ 3. Power-aware simulator reads RTL + UPF, and turns a domain to X │
 │                          whenever its supply is off               │
 └───────────────────────────────────────────────────────────────────┘
```

In a real chip you normally **don't write** isolation cells or retention shadows in RTL: UPF asks for them and the tools insert them. **This example writes them by hand**, so that a plain simulator with no UPF support (such as EDA Playground) shows exactly what a power-aware simulator would show.

| Block in this example | In a real chip, who makes it | UPF that asks for it | More |
|---|---|---|---|
| `pmu_fsm` | **You (RTL)** | none (UPF only names its signals) | [§10](#10--block-6-pmu_fsm-the-manager) |
| `pd_core` logic | **You (RTL)** | `create_power_domain` places it in a switchable domain | [§5](#5--block-1-pd_core-the-switchable-domain) |
| `pd_core` "X when off" | The power-aware simulator (corruption) | the domain's supply goes off | [§15](#15--what-a-power-aware-simulator-does) |
| `pwr_switch_chain` | UPF, then physical design builds the switch chain | `create_power_switch` | [upf §5](upf.md#5--power-switches) |
| `iso_cell` | UPF, then synthesis inserts library isolation cells | `set_isolation` | [upf §6](upf.md#6--isolation) |
| `ret_shadow` | UPF, then synthesis uses library retention flops | `set_retention` | [upf §7](upf.md#7--retention) |
| `icg_cell` | A library clock-gating cell | none | [low-power CG2](low-power.md#-cg2--write-a-glitch-free-clock-gate-icg-) |

> 💡 **What an interviewer expects you, the RTL designer, to own:**
> - the **sequence**: which step comes first, and why ([§4](#4--the-power-sequence-memorise-the-order-and-the-reasons))
> - the **PMU FSM** that produces it ([§10](#10--block-6-pmu_fsm-the-manager))
> - the **handshake** with the power switches
> - RTL that comes out of reset cleanly
>
> These are the heart of this guide.

---

## 3. 🧩 The big picture

![Fig 0: every block and every wire of the example](img/pg/fig0_big_picture.png)

**How to read it:**
- The **PMU** (left) sends one **blue** wire per job to the helper blocks in the middle.
- The helpers act on the **switchable domain** (orange box).
- The **isolation cells** (right) sit between the domain and the rest of the chip.
- A small tag on each block says who makes it in a real chip: **your RTL**, **UPF** (inserted by the tools) or **lib cell** (a standard library cell).

### 3.1 The cast

| Block | In the room story | What it does | Always on? |
|---|---|---|:--:|
| `pmu_fsm` | the manager with the checklist | Walks through the steps in order, one per clock | ✅ |
| `pwr_switch_chain` | the breaker | Connects or disconnects the domain's supply, and reports when it is really on (`sw_ack`) | ✅ |
| `icg_cell` | "pens down" | Stops the domain's clock (`gclk`) | ✅ |
| `ret_shadow` | the sticky note in the hallway | Keeps a copy of `ctx` while the domain has no power | ✅ |
| `iso_cell` ×9 | the guard at the door | Forces the domain's 9 outputs to 0 while they can't be trusted | ✅ |
| `pd_core` | the room | The real logic: `ctx` (kept) and `acc` (lost) | ❌ switchable |

### 3.2 The seven control wires inside the PMU

| Wire | Goes to | Value 1 means | After chip reset | Changed in step |
|---|---|---|:--:|---|
| `sw_en` | `pwr_switch_chain` | close the switches (power on) | 0 | down 5 → 0 · up 1 → 1 |
| `clk_en` | `icg_cell` | the domain clock runs | 0 | down 1 → 0 · up 5 → 1 |
| `iso_en` | the 9 `iso_cell`s | the outputs are clamped to 0 | **1** | down 2 → 1 · up 4 → 0 |
| `save` | `ret_shadow` | (one-cycle pulse) copy `ctx` into the shadow | 0 | down 3 |
| `restore` | `pd_core` | (one-cycle pulse) copy the shadow back into `ctx` | 0 | up 2 |
| `dom_rst_n` | `pd_core` | the domain may run (**0** = held in reset: active low) | 0 | down 4 → 0 · up 3 → 1 |
| `ret_valid` | stays inside the PMU | the shadow holds a real saved value | 0 | down 3 → 1 |

One wire goes **back** to the PMU: `sw_ack` (1 = the domain's supply is fully on).

> 💡 **The pattern to remember:** every step changes **one** wire, and every wire goes to **one** block. Know the step order and you know the whole design.

---

## 4. 🔁 The power sequence (memorise the order and the reasons)

### 4.1 The memory picture

![Peel the onion from the outside in, then rebuild it from the inside out](img/pg/fig_onion.png)

- **Clock** is the outer skin: off first, back on last.
- **Isolation** is the next layer: on before the power goes, off only after the power, restore and reset are done.
- **Power** is the core: off last, on first.
- **Retention + reset** is the only layer that is **not** a mirror. **Retention goes first, reset second, both ways:**
  - **Down:** **save**, then reset on. The reset would wipe the value before we could copy it.
  - **Up:** **restore**, then reset off. The domain is released only once the saved value is back.

### 4.2 Power-down: why this order

| Step | FSM state | Why this order | Bug if wrong |
|:--:|---|---|---|
| 0 | *(not modelled)* Quiesce: let the domain finish its work and its transactions (a handshake) | No half-finished transactions | Lost or duplicated transactions, a hung bus |
| 1 | `S_CLK_OFF` | The state must stand still before we save it | Retention saves a value that is still changing |
| 2 | `S_ISO_ON` | Clamp the outputs **before** they can go X | X or glitches reach the always-on logic |
| 3 | `S_SAVE` | Copy the state while it is still powered | Garbage restored later |
| 4 | `S_RST_ON` | The domain will come back up in reset | Flops power up with random values |
| 5 | `S_SW_OFF` | Now it is safe. Wait for `sw_ack = 0` | — |

> Your notes number Quiesce as step 1. Here it is step **0** because the example doesn't model it. That way the FSM has exactly **five steps each way**.

### 4.3 Power-up: why this order

| Step | FSM state | Why this order | Bug if wrong |
|:--:|---|---|---|
| 1 | `S_SW_ON` | The supply must be stable first: wait for `sw_ack = 1` | Restore into an unpowered domain |
| 2 | `S_RESTORE` (warm boot only) | The supply is good and the clock is still off | Retained state lost |
| 3 | `S_RST_OFF` | The logic is now in a known state | X spreads once isolation is released |
| 4 | `S_ISO_OFF` | The outputs are now valid | Garbage seen by the always-on logic |
| 5 | `S_CLK_ON` | Everything is ready | Clocking before reset or restore corrupts state |

### 4.4 The rules that never change

Whatever exact order a design picks, these must always hold. They are exactly what the six assertions check ([§13](#13--the-testbench-and-the-six-assertions)):

| Rule | Assertion |
|---|:--:|
| Power off ⇒ isolation on | A1 |
| Isolation goes on only after the clock has stopped | A2 |
| Save and restore happen only with the clock stopped | A3 |
| Restore only when the supply is good | A4 |
| Isolation comes off only after reset is released, with the power on and the clock still off | A5 |
| The always-on side never sees X | A6 |

### 4.5 Interview one-liner (from your notes, word for word)

> **Down:** clock off → isolate → save → reset → power off.
>
> **Up:** power on (wait ack) → restore → release reset → de-isolate → clock on.
>
> Isolation is the first thing on and the last thing off around the unpowered period, and the clock is off during save and restore.
>
> *(Some flows enable the clock before releasing isolation. Say that ordering is design-specific, but the invariants above are not.)*

- "The first thing on and the last thing off" means: isolation goes on **before** the power is cut, and comes off only **after** power, restore and reset are back.
- "The invariants above" are the rules in §4.4.

---

## 5. 🏠 Block 1: pd_core, the switchable domain

<img src="img/pg/fig0_core.png" width="560" alt="Where pd_core sits in the big picture">

### 🧠 In plain words

`pd_core` is the room whose power can be cut. It holds two 8-bit registers:

| Register | Think of it as | After a power-off |
|---|---|---|
| `ctx` | an important value (configuration, a context register) | **retained**: it comes back with the value it had |
| `acc` | a working value (a running sum) | **not retained**: it comes back as its **reset value** (0) |

Its output `dout = ctx ^ acc` (plus `dvalid`) goes to the rest of the chip through the isolation cells.

**What "no power" means for logic:**
- A flop with no supply holds nothing: not 0, not 1. It is **unknown**, which simulation shows as **X**.
- When the power comes back, a flop wakes up with a **random** value, unless a reset is holding it.

That is why the PMU keeps the domain **in reset** during the whole power-up.

### 🛠️ The code

```systemverilog
// ============================================================
// pd_core : the switchable (power-gated) domain
//   ctx : RETAINED register   -> survives power-off through ret_shadow
//   acc : NON-retained        -> comes back as its reset value
//   vdd_on emulates the supply. In a real flow it is a supply net in UPF, and the
//   power-aware simulator adds the "X when off" and "restore" behaviour for you.
// ============================================================
module pd_core (
//---------------------------------------------------------------------------
//Power, clock and reset (from the always-on side)
  input  logic       vdd_on   ,   // emulated supply: 1 = powered
  input  logic       gclk     ,   // gated clock from icg_cell
  input  logic       rst_n    ,   // domain reset from the PMU (asynchronous: the clock is OFF when it is used)
//---------------------------------------------------------------------------
//Retention
  input  logic       restore  ,   // pulse from the PMU
  input  logic [7:0] shadow_q ,   // saved copy from ret_shadow
//---------------------------------------------------------------------------
//Work (from the testbench)
  input  logic       wr_ctx   ,
  input  logic       wr_acc   ,
  input  logic [7:0] wdata    ,
//---------------------------------------------------------------------------
//State (seen by the testbench) and outputs (to the isolation cells)
  output logic [7:0] ctx      ,
  output logic [7:0] acc      ,
  output logic [7:0] dout     ,
  output logic       dvalid
);
  // "posedge vdd_on" in both lists: a real async reset is LEVEL sensitive, so a flop that
  // powers up while reset is held low comes up IN reset. Verilog only wakes on edges, and
  // rst_n has no new edge then, so the supply's rising edge has to wake the block.

  //ctx_Logic : RETAINED register (restore beats reset)
  always @(posedge gclk or negedge rst_n or posedge restore or negedge vdd_on or posedge vdd_on) begin
         if(!vdd_on)   ctx <= 'x;          // supply gone: state lost
    else if(restore)   ctx <= shadow_q;    // shadow -> main flop
    else if(!rst_n)    ctx <= '0;
    else if(wr_ctx)    ctx <= wdata;
    else               ctx <= ctx;         // hold
  end

  //acc_Logic : NON-retained register
  always @(posedge gclk or negedge rst_n or negedge vdd_on or posedge vdd_on) begin
         if(!vdd_on)   acc <= 'x;          // supply gone: state lost
    else if(!rst_n)    acc <= '0;
    else if(wr_acc)    acc <= acc + wdata;
    else               acc <= acc;         // hold
  end

  // combinational, so they turn X the moment the supply drops
  assign dout   = vdd_on ? (ctx ^ acc) : 'x;
  assign dvalid = vdd_on ? 1'b1        : 1'bx;
endmodule
```

### Line by line: why

| Code | Why it is written this way |
|---|---|
| `if (!vdd_on) ctx <= 'x;` | Highest priority: no supply means the state is lost. A power-aware simulator does this automatically (corruption). |
| `else if (restore) ctx <= shadow_q;` | **Restore beats reset.** During power-up, the PMU restores **while the domain is still in reset**, so the restored value must win. |
| `else if (!rst_n) ctx <= '0;` | Domain reset. It is **asynchronous**, because when the PMU uses it the domain clock is already stopped. A synchronous reset would never be seen. |
| `else if (wr_ctx) ctx <= wdata;` | Normal work, on the gated clock `gclk`. |
| `negedge vdd_on` in the list | Wakes the block the moment the power goes, so `ctx` turns X at once. |
| `posedge vdd_on` in the list | Wakes the block when the power comes back. Reset is still held, so `ctx` becomes 0 (known) instead of staying X. See the ❌/✅ below. |
| `assign dout = vdd_on ? (ctx ^ acc) : 'x;` | The combinational outputs also turn X the moment the power drops. |
| `acc` block | The same, but without the `restore` line: `acc` can't be restored, so after power-up it is simply 0. |

### ❌ / ✅ The `posedge vdd_on` lesson (found while building this example)

> [!CAUTION]
> ❌ **Without `posedge vdd_on`** in `acc`'s list: when the power comes back, `rst_n` is **already** low, so it has no new edge. Nothing wakes the `always` block, and `acc` **stays X**. When isolation is released, that X leaks out.
>
> Real run (`acc` list without `or posedge vdd_on`): **A6 fires 25 times** and three checks fail.
>
> ![Without posedge vdd_on: acc stays X](img/pg/wave_vdd_bug.png)

> [!TIP]
> ✅ **With `posedge vdd_on`:** the rising supply wakes the block. `!rst_n` is true, so `acc <= 0`.
>
> This is how a real flop behaves. An asynchronous reset is **level**-sensitive, so a flop that powers up while reset is held comes up **in reset**. Verilog only wakes a block on **edges**, so the model needs the supply's edge.
>
> A power-aware simulator finds this class of bug for you. **The rule it teaches: hold reset during the whole power-up.**
>
> ![With posedge vdd_on: acc comes up in reset](img/pg/wave_vdd_ok.png)

### 🔗 How it connects

- **In:**
  - power (`vdd_on`) from the switch chain ([§6](#6--block-2-pwr_switch_chain-the-power-switches))
  - the clock (`gclk`) from the clock gate ([§9](#9--block-5-icg_cell-the-clock-gate))
  - `dom_rst_n` and `restore` from the PMU ([§10](#10--block-6-pmu_fsm-the-manager))
  - `shadow_q` from the retention shadow ([§8](#8--block-4-ret_shadow-retention))
- **Out:**
  - `dout` and `dvalid` go to the isolation cells ([§7](#7--block-3-iso_cell-the-isolation-clamp))
  - `ctx` is copied by the retention shadow

### ❓ Check yourself

**The PMU uses a synchronous reset, but `pd_core` uses an asynchronous domain reset. Why the difference?**

<details>
<summary>✅ Answer</summary>

The PMU always has its clock (it is always-on), so a synchronous reset works there.

The domain reset is different:
- It is asserted in power-down **step 4**, after **step 1** has already stopped the domain clock. A synchronous reset needs a clock edge to take effect, and there is none, so the domain would never actually reset.
- On power-up it is released in **step 3**, before the clock restarts in **step 5**.

</details>

---

## 6. 🔌 Block 2: pwr_switch_chain, the power switches

<img src="img/pg/fig0_switch.png" width="560" alt="Where the power switch chain sits in the big picture">

### 🧠 In plain words

- Between the always-on supply **VDD** and the domain's own supply rail sit large transistors used as **switches**. They are called **header** switches because they sit on the VDD side.
- Switches closed: the domain has power. Switches open: the domain is disconnected.

**The catch:** an unpowered domain is like an **empty water tank**: it has a lot of capacitance. Open every tap at once, and the rush of current (**in-rush current**) pulls down the shared supply. That can upset the always-on logic still running next door (**IR drop**). So the switches:
- **turn on gently**: one switch segment closes at a time (a **daisy chain**)
- **turn off all at once**: nothing needs charging, so there is no rush
- **tell the PMU when they are done**: `sw_ack` = the **last** segment is on = the whole rail is up

### Picture

```text
              always-on VDD rail
   ─────┬───────────┬───────────┬───────────┬─────
        │           │           │           │
      [S0]        [S1]        [S2]        [S3]       header switches
        │           │           │           │
   ─────┴───────────┴───────────┴───────────┴───── domain rail ─► pd_core

   sw_en ─► seg[0] ─► seg[1] ─► seg[2] ─► seg[3] ─► sw_ack (to the PMU)
            one more segment closes every clock
```

### 🛠️ The code

```systemverilog
// ============================================================
// pwr_switch_chain : N header-switch segments in a daisy chain
//   Turning on: one more segment per clock (staggered -> small in-rush current).
//   Turning off: all at once (nothing to charge, so no in-rush).
//   vdd_on / sw_ack = the LAST segment is on = the whole rail is up.
// ============================================================
module pwr_switch_chain #(parameter int N_SEG = 4) (
//---------------------------------------------------------------------------
//System signals (always-on)
  input  logic clk    ,
  input  logic rst_n  ,
//---------------------------------------------------------------------------
//From the PMU
  input  logic sw_en  ,   // 1 = close the switches (power on)
//---------------------------------------------------------------------------
//To the domain and back to the PMU
  output logic vdd_on ,   // domain supply is good
  output logic sw_ack     // handshake back to the PMU
);
  logic [N_SEG-1:0] seg;  // seg[i] = 1 : segment i is ON

  //Switch_Segment_Logic
  always @(posedge clk) begin
    if(!rst_n)
      seg <= '0;                                           // chip reset: all switches open
    else begin
           if(sw_en)   seg <= {seg[N_SEG-2:0], 1'b1};      // one more segment per clock
      else             seg <= '0;                          // open them all at once
    end
  end
  assign vdd_on = seg[N_SEG-1];
  assign sw_ack = seg[N_SEG-1];
endmodule
```

### Line by line: why

| Code | Why |
|---|---|
| `seg <= {seg[N_SEG-2:0], 1'b1};` | A shift register that fills with 1s: `0000 → 0001 → 0011 → 0111 → 1111`, one more segment per clock. |
| `else seg <= '0;` | Turning off: all segments at once. |
| `assign sw_ack = seg[N_SEG-1];` | The ack comes only when the **last** segment is on. Real chips also take the acknowledge from the end of the chain. |
| `assign vdd_on = seg[N_SEG-1];` | In this model the domain counts as powered only once the rail is fully up. A real rail rises gradually, and the logic is unreliable until it is up. |
| `if (!rst_n) seg <= '0;` | After a chip reset the domain is **off**. The PMU's cold boot powers it up. |

### What you see in simulation

![Power switches: all open at once, close one per clock](img/pg/wave_switch.png)

The chart below is a **model** (not silicon data). It shows *why* the switches close one at a time: the total charge is the same, but the peak current is 4× lower. The price is a slower wake-up.

![Why the switches close one at a time (simple RC model)](img/pg/fig_inrush_model.png)

> **In real silicon:**
> - The chain delay usually comes from buffers along the switch chain, not from a clock.
> - The first switches are often **weak** ("trickle") ones, followed by **strong** ("hammer") ones.
> - `sw_ack` must be **synchronised** into the PMU's clock domain.
>
> This model closes one segment per clock so the idea is easy to see. Exercise: [PG4](low-power.md#-pg4-optional--daisy-chained-power-switches-with-ack). UPF: [upf §5](upf.md#5--power-switches).

### 🔗 How it connects

- **In:** `sw_en` from the PMU. It goes to 0 in down step 5, and to 1 in up step 1.
- **Out:**
  - `vdd_on` powers `pd_core` ([§5](#5--block-1-pd_core-the-switchable-domain))
  - `sw_ack` goes back to the PMU, which **waits** for it in `S_SW_OFF` and `S_SW_ON` ([§10](#10--block-6-pmu_fsm-the-manager))

### ❓ Check yourself

**Why does the PMU wait for `sw_ack` instead of waiting a fixed number of cycles?**

<details>
<summary>✅ Answer</summary>

**Why a handshake:**
- How long the switch chain takes depends on process, voltage and temperature, and on the physical design.
- A handshake works for any delay.
- A fixed count is either too short (you restore into a domain that isn't powered yet, which is exactly what A4 catches) or wastefully long.

**In silicon:**
- Synchronise `sw_ack` into the PMU's clock.
- Add a **timeout**, so a missing ack raises an error instead of hanging the PMU forever. This FSM, like the original example, would wait in `S_SW_ON` forever.

</details>

---

## 7. 🧱 Block 3: iso_cell, the isolation clamp

<img src="img/pg/fig0_iso.png" width="560" alt="Where the isolation cells sit in the big picture">

### 🧠 In plain words

- When the room is dark, whatever comes out of its door is garbage (X).
- The always-on logic outside is still running, and it would **believe** that garbage: a random `dvalid = 1` could look like real data.
- The isolation cell is a **guard at the door**. While `iso_en = 1`, it ignores what comes from inside and shows a fixed, safe value (here **0**) to the outside.

### Picture

```text
   switchable domain            │  always-on side
                                │
   dout[i]  (X when off) ──────►┤ iso_cell ├──► dout_iso[i]  (never X)
                                │    ▲
                                │    │ iso_en (from the PMU)

   AND-type (clamp 0):  out = in & ~iso_en      for active-high signals
   OR-type  (clamp 1):  out = in |  iso_en      for active-low signals
```

### 🛠️ The code

```systemverilog
// ============================================================
// iso_cell : isolation clamp
//   iso_en = 1 -> out = CLAMP, whatever (even X) comes in
//   Sits on the ALWAYS-ON side: it must work while the domain is off.
// ============================================================
module iso_cell #(parameter bit CLAMP = 1'b0) (
  input  logic in     ,   // from the switchable domain (X when it is off)
  input  logic iso_en ,   // from the PMU
  output logic out        // to the always-on world
);
  assign out = iso_en ? CLAMP : in;
endmodule
```

and the nine copies in `pg_top` (8 data bits + `dvalid`):

```systemverilog
  for (genvar i = 0; i < 8; i++) begin : g_iso
    iso_cell #(.CLAMP(1'b0)) u_iso (.in(dout[i]), .iso_en, .out(dout_iso[i]));
  end
  iso_cell #(.CLAMP(1'b0)) u_iso_v (.in(dvalid), .iso_en, .out(dvalid_iso));
```

### Line by line: why

| Code / choice | Why |
|---|---|
| `assign out = iso_en ? CLAMP : in;` | When `iso_en = 1` the output is `CLAMP`, even if `in` is X. The select is known, so the X input is never looked at. |
| `CLAMP = 0` for `dout` and `dvalid` | Clamp each signal to its **inactive** value. `dvalid = 0` means "no data", so the outside simply sees nothing happening. An active-low signal such as `irq_n` would need clamp 1 ([choosing the clamp value](low-power.md#choosing-the-isolation-clamp-value)). |
| The cell sits on the **always-on** side | It must keep working while the domain is off, so it needs a supply that stays on. In UPF this is `-location parent` with an always-on isolation supply. |
| Only on the domain's **outputs** | Signals going **into** an off domain need no clamp: nobody is listening there. |
| `iso_en_R` resets to **1** in the PMU | At chip reset the domain is **off** (cold boot), so the outputs must be clamped from the very first cycle. It is the only control register that resets to 1. |

### ❌ / ✅ With and without isolation (real runs)

> [!TIP]
> ✅ **Correct run:** `iso_en` rises at 205 ns, 40 ns **before** the power goes at 245 ns. It falls at 405 ns, **after** the power is back (365 ns) and reset is released (395 ns). Inside, `dout` is X for the whole off period. Outside, `dout_iso` shows a clean `00`.
>
> ![With isolation: the outside sees a clean 00](img/pg/wave_iso_ok.png)

> [!CAUTION]
> ❌ **`+define+BUG_NO_ISO`:** the FSM never sets `iso_en`. The X inside the domain reaches the always-on side.
>
> Real run: **A1 fires 19 times** ("domain off without isolation"), **A6 fires 19 times** ("X leaked out of power domain"), and the check "dout_iso while OFF" gets `xx` instead of `00`.
>
> ![Without isolation: X leaks out](img/pg/wave_iso_bug.png)

### 🔗 How it connects

- **In:**
  - `dout` and `dvalid` from `pd_core` ([§5](#5--block-1-pd_core-the-switchable-domain))
  - `iso_en` from the PMU: on in down step 2, off in up step 4
- **Out:** `dout_iso` and `dvalid_iso` go to the always-on world (the testbench).
- **Watched by:** A1 and A6 ([§13](#13--the-testbench-and-the-six-assertions)).

### ❓ Check yourself

**An active-low interrupt `irq_n` leaves the domain. Which clamp value do you choose, and what goes wrong with the other one?**

<details>
<summary>✅ Answer</summary>

**Clamp 1** (an OR-type cell), because 1 is the *inactive* value of an active-low signal.

With clamp 0, the always-on interrupt controller would see `irq_n = 0` ("interrupt!") **every time** the domain sleeps. It would then wake software for an interrupt that doesn't exist, or even wake the domain right back up.

The rule: **clamp every output to the value that means "nothing is happening"**.

</details>

---

## 8. 💾 Block 4: ret_shadow, retention

<img src="img/pg/fig0_ret.png" width="560" alt="Where the retention shadow sits in the big picture">

### 🧠 In plain words

Before the lights go out, write the important number on a **sticky note in the hallway**, where the lights never go out. In the morning, copy it back to the desk.

- The **main flop** `ctx` lives in the switchable domain, so it loses its value when the power goes.
- The **shadow** `q_shadow` is a tiny storage element powered by the **always-on** supply, so it keeps the value.
- **`save`** (a pulse) copies main → shadow. **`restore`** (a pulse) copies shadow → main.

In a real chip, the main flop and its shadow are **one library cell**: a **retention flop**. In the "balloon latch" style, a small always-on latch hangs off the flop like a balloon.

### Picture

```text
    switchable domain                       always-on domain
    (loses power)                           (keeps power)
   ┌──────────────────────┐   1. save     ┌──────────────────────┐
   │  ctx  (main flop)    │ ────────────► │  q_shadow            │
   │                      │               │  ("balloon latch")   │
   │                      │ ◄──────────── │                      │
   └──────────────────────┘   2. restore  └──────────────────────┘
        down step 3 = save                 up step 2 = restore
```

### 🛠️ The code

The shadow:

```systemverilog
// ============================================================
// ret_shadow : always-on copy of the retained register
//   Captures on the rising edge of save, like the save pin of a retention flop.
//   Powered by the always-on supply, so it keeps its value while the domain is off.
// ============================================================
module ret_shadow #(parameter int W = 8) (
  input  logic         save     ,   // pulse from the PMU
  input  logic [W-1:0] d_main   ,   // ctx, the main (switchable) flop
  output logic [W-1:0] q_shadow     // back to pd_core for restore
);
  always @(posedge save) q_shadow <= d_main;
endmodule
```

The restore side is one line in `pd_core` ([§5](#5--block-1-pd_core-the-switchable-domain)):

```systemverilog
    else if(restore)   ctx <= shadow_q;    // shadow -> main flop
```

### Line by line: why

| Code / choice | Why |
|---|---|
| `always @(posedge save) q_shadow <= d_main;` | Copies on the **rising edge** of `save`, like the SAVE pin of a retention flop. It needs no clock, so it works while the domain clock is stopped. |
| No reset on the shadow | **Essential:** the domain reset goes active in step 4, **right after** the save. If that reset reached the shadow, it would wipe the saved value. |
| `restore` beats `rst_n` in `pd_core` | The restore happens while the domain is still in reset. The restored value must win over the reset value. |
| `ret_valid_R` in the PMU | The shadow has no reset, so until the first save it holds X (see the waveform below). `ret_valid` remembers that a real value was saved. A warm boot restores; a cold boot skips the restore. |

### What you see in simulation

![Retention: ctx survives the power-off, acc does not](img/pg/wave_retention.png)

| Mark | Time | What happens |
|:--:|---|---|
| **A** | 215 ns | `save` rises: `shadow_q` ← `a5`. `ret_valid` becomes 1. |
| **B** | 225 ns | `dom_rst_n` goes low: `ctx` and `acc` become `00`. **This is why the save had to come first.** |
| **C** | 245 ns | The power goes: `ctx` and `acc` become X. The shadow still holds `a5`. |
| **D** | 365 ns | The power is back while reset is held: `ctx` and `acc` come up as `00` (known, not X). |
| **E** | 385 ns | `restore`: `ctx` ← `a5`. `acc` stays `00`, because it is not retained. |

> [!CAUTION]
> ❌ **Reset before save:** look at mark **B**: the reset turns `ctx` into `00`. A save after that would store `00`, and the power-up would "restore" `00` instead of `a5`.
>
> No control-order assertion would complain, because every wire still moves in a legal way. Only a **data** check catches it. `BUG_NO_RESTORE` shows the same symptom in [§14](#14--break-it-on-purpose): `ctx` comes back as `00`.

> [!TIP]
> ✅ **Save one clock before reset** (A, then B). The saved value is taken while `ctx` is still powered and still correct.

### Real retention cells (interview depth)

| Retention style | How it keeps the value | Order of restore and reset release |
|---|---|---|
| **Balloon latch**, with separate save and restore pins (this example) | `save` copies into an always-on latch; `restore` copies it back | Restore while reset is held (restore beats reset), then release reset |
| **Live slave**, with a single retention pin | The slave latch itself is always on. Retention mode freezes it and blocks the clock and the reset | Release reset while retention still holds, then leave retention |
| **The rule behind both** | **A reset must never be able to wipe the retained value** | |

> Retention flops are larger and they leak (the shadow is always on). So retain **only** what you need (`set_retention -elements`). Everything else, like `acc` here, comes back from reset.

### 🔗 How it connects

- **In:**
  - `save` from the PMU (down step 3)
  - `ctx` from `pd_core`
- **Out:** `shadow_q` goes into `pd_core`. It is used when the PMU pulses `restore` (up step 2).
- **Inside the PMU:** `ret_valid` decides between a warm boot and a cold boot ([§10](#10--block-6-pmu_fsm-the-manager)).

### ❓ Check yourself

**Why does the PMU need `ret_valid`? What would happen on a cold boot without it?**

<details>
<summary>✅ Answer</summary>

**Without `ret_valid`:**
- After a chip reset, nothing has ever been saved, and the shadow (which has no reset) holds X.
- A restore would load X into `ctx`.
- Once isolation is released, that X would leak out (A6), and the domain would compute with garbage.

**With `ret_valid`:**
- `ret_valid = 0` after a chip reset, so `S_SW_ON` goes straight to `S_RST_OFF`.
- `ctx` keeps its reset value `00`.
- `S_SAVE` sets `ret_valid = 1`, so every later power-up is a warm boot.

The cold-boot waveform in [§10.6](#106-cold-boot-and-warm-boot) shows this.

</details>

---

## 9. 🛑 Block 5: icg_cell, the clock gate

<img src="img/pg/fig0_icg.png" width="560" alt="Where the clock gate sits in the big picture">

### 🧠 In plain words

This is the same latch-based clock gate as in [low-power CG2](low-power.md#-cg2--write-a-glitch-free-clock-gate-icg-). Its only job here: when the PMU drops `clk_en`, the domain clock `gclk` stops cleanly, without a glitch. That gives two guarantees:
- The state **stands still** while it is being saved.
- Nothing is clocked while the domain is in reset or has no power.

### 🛠️ The code

```systemverilog
// ============================================================
// icg_cell : latch-based clock gate (same as Example 1)
// ============================================================
module icg_cell (
  input  logic clk     ,
  input  logic en      ,
  input  logic test_en ,
  output logic gclk
);
  logic en_l;
  always_latch if (!clk) en_l = en | test_en;   // en may only change while clk is low
  assign gclk = clk & en_l;
endmodule
```

`test_en` is tied to 0 in `pg_top`. It is only used for scan testing.

### What you see in simulation (in [§12](#12--watch-it-run-cycle-by-cycle))

- **Power-down:** `clk_en` falls at 195 ns. The last `gclk` pulse is the one at 195 ns itself: the latch had already captured `en = 1` during the low phase before it. From 205 ns on, `gclk` is flat.
- **Power-up:** `clk_en` rises at 415 ns. The latch opens during the next low phase, so the first `gclk` pulse comes at 425 ns.

### 🔗 How it connects

- **In:** `clk_en` from the PMU. It goes to 0 in down step 1, and to 1 in up step 5.
- **Out:** `gclk` goes into `pd_core`.

### ❓ Check yourself

**Why must the clock stop *before* isolation turns on (assertion A2), not after?**

<details>
<summary>✅ Answer</summary>

**With the clock already stopped**, the domain's outputs are frozen at their last real values. When the clamp engages, the outside sees **one clean change**: from the last real value to the clamp value.

**If the clock were still running**, two problems appear:
- The outputs could change in the same cycle as the clamp engages (a race at the boundary).
- The domain could start new work or new transactions after the clamp, and nobody outside would ever see them (lost work).

The same reasoning puts "clock on" **after** "isolation off" on power-up: when the clock starts, both sides already see valid values.

</details>

---

## 10. 📋 Block 6: pmu_fsm, the manager

<img src="img/pg/fig0_pmu.png" width="560" alt="The PMU and its seven wires in the big picture">

### 10.1 🧠 In plain words

The PMU is a manager with a checklist and a metronome (the always-on clock). On every tick it:

1. looks at **where it is** in the checklist (`current_state`)
2. decides **which one wire** to change: a `_sel` code of **SET**, **CLR** or **HOLD** for each of the seven wires
3. decides **which line comes next** (`next_state`)

At the next tick, the wire actually changes, and the manager moves to the next line.

**Two lines are "wait" lines:**
- `S_SW_OFF` waits until `sw_ack = 0` (the lights are really out).
- `S_SW_ON` waits until `sw_ack = 1` (the lights are really on).

**Two states are "resting" states**, each waiting for a request:
- `S_ON` (the domain is working)
- `S_OFF` (the domain is off)

### 10.2 The state diagram

![The PMU FSM: power-down on the left, power-up on the right](img/pg/fig_fsm.png)

### 10.3 What each step changes: the whole design in one table

| Step | State | The `_sel` that is not HOLD | Wire change at the **end** of the step | Talks to | What physically happens |
|---|---|---|---|---|---|
| down 1 | `S_CLK_OFF` | `clk_en_sel = CLR` | `clk_en` 1 → 0 | `icg_cell` | `gclk` stops |
| down 2 | `S_ISO_ON` | `iso_en_sel = SET` | `iso_en` 0 → 1 | 9 × `iso_cell` | the outside sees `00`, `dvalid = 0` |
| down 3 | `S_SAVE` | `save_sel = SET`, `ret_valid_sel = SET` | `save` 0 → 1 (pulse), `ret_valid` → 1 | `ret_shadow` | shadow ← `ctx` |
| down 4 | `S_RST_ON` | `dom_rst_n_sel = CLR` | `dom_rst_n` 1 → 0 (`save` falls at the same edge) | `pd_core` | `ctx`, `acc` → `00` |
| down 5 | `S_SW_OFF` | `sw_en_sel = CLR` | `sw_en` 1 → 0, then wait for `sw_ack = 0` | `pwr_switch_chain` | the supply is cut |
| up 1 | `S_SW_ON` | `sw_en_sel = SET` | `sw_en` 0 → 1, then wait for `sw_ack = 1` | `pwr_switch_chain` | the segments close one by one |
| up 2 | `S_RESTORE` | `restore_sel = SET` | `restore` 0 → 1 (pulse) | `pd_core` | `ctx` ← shadow |
| up 3 | `S_RST_OFF` | `dom_rst_n_sel = SET` | `dom_rst_n` 0 → 1 (`restore` falls at the same edge) | `pd_core` | the domain leaves reset |
| up 4 | `S_ISO_OFF` | `iso_en_sel = CLR` | `iso_en` 1 → 0 | 9 × `iso_cell` | the outside sees the real `dout` |
| up 5 | `S_CLK_ON` | `clk_en_sel = SET` | `clk_en` 0 → 1 | `icg_cell` | `gclk` runs |

`save_sel` and `restore_sel` are **CLR in every other state**. That is what turns `save` and `restore` into one-cycle pulses.

### 10.4 The code structure (your style)

```text
                    ┌──────────────── Control path ──────────────────┐
  pwr_down_req ────►│  current_state ──► always @(*) case            │
  pwr_up_req ──────►│  (a flop)          every state assigns:        ├──► next_state
  sw_ack ──────────►│                    - all seven _sel codes      │
  ret_valid_R ─────►│                    - next_state                │
                    └───────────────────────┬────────────────────────┘
                                            │  clk_en_sel, iso_en_sel, save_sel, ...
                    ┌───────────────────────▼──── Datapath ──────────┐
                    │  one always @(posedge clk) per wire:           │
                    │     CLR → 0      SET → 1      HOLD → keep      │
                    │  xxx_R  ──►  assign xxx = xxx_R  (to a block)  │
                    └────────────────────────────────────────────────┘
```

| Piece | What it looks like | Why (your style rule) |
|---|---|---|
| State register | `always @(posedge clk)`, `if(!rst_n) current_state <= S_SW_ON; else current_state <= next_state;` | Two-block FSM with a synchronous, active-low reset |
| Next state and `_sel` decode | `always @(*) case (current_state)`. **Every** state assigns all seven `_sel` codes **and** `next_state` | No latch can be inferred, and reading one state tells you everything it does |
| The `_sel` codes | `CLR = 00`, `SET = 01`, `HOLD = 10` in `pmu_pkg` | One small vocabulary for every wire |
| One register per wire | `if (xxx_sel == CLR) ... else if (xxx_sel == SET) ... else hold` | A wire changes only through its own `_sel`, so it's easy to find who changes it |
| `_R` plus `assign` | `assign clk_en = clk_en_R;` | Every control wire is a **flop output**, so it is glitch-free |
| `default` | Safe settings (clock off, isolate, reset, forget the shadow), then `S_SW_OFF` | An illegal state can never leave the domain in a dangerous mix |

**Why must the seven wires be glitch-free?** A combinational decode such as `assign iso_en = (current_state == S_ISO_ON) | ...` can glitch while the state bits change. On these wires, a glitch does real damage:

| Wire | What one glitch does |
|---|---|
| `iso_en` | Un-clamps the outputs for a moment, so X can escape |
| `save`, `restore` | Triggers a copy. These are **edge**-triggered, so one glitch is a full save or restore of a wrong value |
| `dom_rst_n` | Resets the running domain |
| `sw_en` | Starts powering the domain on or off |

### 10.5 Decide during the step, apply at its end

![Inside the PMU: decide during the step, apply at its end](img/pg/wave_fsm_timing.png)

During `S_ISO_ON` (195–205 ns), `iso_en_sel` is `SET`, but nothing changes yet. At the edge that **ends** `S_ISO_ON` (205 ns), `iso_en_R` loads 1 and the FSM moves to `S_SAVE`.

**So in every waveform here, a step's wire changes at the right-hand edge of that step's state box.**

### 10.6 Cold boot and warm boot

- **Chip reset puts the FSM in `S_SW_ON`.** After reset the switches are open, so the domain is off, and the first job is to power it up. This is the **cold boot**.
- `ret_valid_R = 0` after chip reset, so `S_SW_ON` **skips** `S_RESTORE`.
- `S_SAVE` sets `ret_valid = 1`, so every later power-up is **warm** (it restores).
- `default` clears `ret_valid`: after an illegal state, the shadow can't be trusted.

**The chip-reset values are the safe "domain is off" settings:**

| `clk_en` | `iso_en` | `save` | `restore` | `dom_rst_n` | `sw_en` | `ret_valid` |
|:--:|:--:|:--:|:--:|:--:|:--:|:--:|
| 0 (stopped) | **1 (clamped)** | 0 | 0 | 0 (in reset) | 0 (off) | 0 (nothing saved) |

![Cold boot: chip reset starts the power-up steps, without restore](img/pg/wave_cold_boot.png)

### 10.7 The code

The module header and declarations:

```systemverilog
// ============================================================
// pmu_fsm : always-on power controller (the sequencer)
//   Control path : the FSM picks the next state and one _sel per control wire.
//   Datapath     : one register per control wire, changed only by its own _sel.
//   Each step changes ONE wire. The register applies it at the clock edge that
//   ends the step, so every control wire is a flop output (glitch-free).
// ============================================================
module pmu_fsm import pmu_pkg::*; (
//---------------------------------------------------------------------------
//System signals (always-on clock and chip reset)
  input  logic       clk           ,
  input  logic       rst_n         ,
//---------------------------------------------------------------------------
//Requests (from software / the rest of the chip)
  input  logic       pwr_down_req  ,
  input  logic       pwr_up_req    ,
//---------------------------------------------------------------------------
//Handshake from the power switches
  input  logic       sw_ack        ,   // 1 = domain supply is good
//---------------------------------------------------------------------------
//Controls to the switchable domain
  output logic       clk_en        ,   // -> icg_cell         : 1 = domain clock runs
  output logic       iso_en        ,   // -> iso_cell         : 1 = outputs clamped
  output logic       save          ,   // -> ret_shadow       : pulse = copy ctx into the shadow
  output logic       restore       ,   // -> pd_core          : pulse = copy the shadow into ctx
  output logic       dom_rst_n     ,   // -> pd_core          : 0 = domain held in reset
  output logic       sw_en         ,   // -> pwr_switch_chain : 1 = switches closed (power on)
//---------------------------------------------------------------------------
//Debug
  output pmu_state_e current_state
);
  pmu_state_e next_state;

  logic [1:0] clk_en_sel    ;
  logic [1:0] iso_en_sel    ;
  logic [1:0] save_sel      ;
  logic [1:0] restore_sel   ;
  logic [1:0] dom_rst_n_sel ;
  logic [1:0] sw_en_sel     ;
  logic [1:0] ret_valid_sel ;

  logic       clk_en_R      ;
  logic       iso_en_R      ;
  logic       save_R        ;
  logic       restore_R     ;
  logic       dom_rst_n_R   ;
  logic       sw_en_R       ;
  logic       ret_valid_R   ;   // 1 = the shadow holds a real saved ctx -> next power-up is a warm boot
```

The control path (4 of the 13 case branches shown; the others follow the same pattern):

```systemverilog
  // -------------------- Control path ------------------------
  always @(posedge clk) begin
    if(!rst_n) begin                       // synchronous reset
      current_state <= S_SW_ON;            // cold boot: the domain starts OFF, so run the power-UP steps
    end else begin
      current_state <= next_state;
    end
  end

  always @(*) begin
    case (current_state)
      S_ON      : begin                    // domain works; wait for a power-down request
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    if      (pwr_down_req) next_state = S_CLK_OFF;
                    else                   next_state = S_ON;         // wait
                  end

      S_ISO_ON  : begin                    // 2. clamp the outputs before they can go X
                    clk_en_sel     =   HOLD;
`ifdef BUG_NO_ISO
                    iso_en_sel     =   HOLD;        // BUG: isolation never turned on
`else
                    iso_en_sel     =   SET;
`endif
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    next_state     =   S_SAVE;
                  end

      // S_CLK_OFF, S_SAVE, S_RST_ON, S_SW_OFF, S_OFF, S_RESTORE, S_RST_OFF, S_ISO_OFF and
      // S_CLK_ON look exactly the same: all seven _sel, then next_state (full code in section 18)

      S_SW_ON   : begin                    // 1. close the switches; wait until the supply is good
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   SET;
                    ret_valid_sel  =   HOLD;
                    if      (!sw_ack)      next_state = S_SW_ON;      // wait for power good
`ifdef BUG_NO_RESTORE
                    else                   next_state = S_RST_OFF;    // BUG: restore skipped
`else
                    else if (ret_valid_R)  next_state = S_RESTORE;    // warm boot: something was saved
                    else                   next_state = S_RST_OFF;    // cold boot: nothing to restore
`endif
                  end

      default   : begin                    // illegal state: make the domain safe and switch it off
                    clk_en_sel     =   CLR;
                    iso_en_sel     =   SET;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   CLR;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   CLR;         // shadow can't be trusted: next power-up is a cold boot
                    next_state     =   S_SW_OFF;
                  end
    endcase
  end
```

The datapath (2 of the 7 registers shown. The other 5 have exactly the same shape and all reset to 0; only `iso_en_R` resets to 1):

```systemverilog
  // -------------------- Datapath: one register per control wire ------------------------

  //Clock_Enable_Logic : 1 = domain clock runs
  always @(posedge clk) begin
    if(!rst_n)
      clk_en_R <= 1'b0;                                       // chip reset: domain clock stopped
    else begin
           if(clk_en_sel == CLR)     clk_en_R <= 1'b0;
      else if(clk_en_sel == SET)     clk_en_R <= 1'b1;
      else                           clk_en_R <= clk_en_R;    // HOLD
    end
  end
  assign clk_en = clk_en_R;

  //Isolation_Enable_Logic : 1 = domain outputs clamped
  always @(posedge clk) begin
    if(!rst_n)
      iso_en_R <= 1'b1;                                       // chip reset: CLAMPED (the domain starts unpowered)
    else begin
           if(iso_en_sel == CLR)     iso_en_R <= 1'b0;
      else if(iso_en_sel == SET)     iso_en_R <= 1'b1;
      else                           iso_en_R <= iso_en_R;    // HOLD
    end
  end
  assign iso_en = iso_en_R;
```

### 10.8 What changed from the original Example 2

The original FSM was correct. The rewrite keeps its behaviour and changes the structure to your style:

| | Original | Rewritten (your style) |
|---|---|---|
| FSM blocks | `always_comb` next state + `always_ff` state | `always @(*)` + `always @(posedge clk)`: the same two-block idea |
| Outputs | One `always_ff` with `case (nxt)` that sets only the wire that changes | Every state lists all seven `_sel` codes, plus one register per wire |
| Reset | Asynchronous (`posedge clk or negedge rst_n`) | Synchronous, active-low |
| `ret_valid` | A separate flop, set when `nxt == S_SAVE` | An ordinary 7th control register, `SET` in `S_SAVE` |
| `default` | `nxt = S_ON` (the domain *running*) | Safe settings, then `S_SW_OFF` |
| Bug switch | `BUG_EARLY_ISO_RELEASE` | Renamed `BUG_CLK_BEFORE_ISO_OFF`, which says what actually goes wrong |
| Timing | A wire changes at the **start** of its state (decoded from `nxt`) | A wire changes at the **end** of its state. The sequence runs one clock later; each step still takes one clock |

### 🔗 How it connects

The PMU drives every other block:
- `sw_en` → the switch chain ([§6](#6--block-2-pwr_switch_chain-the-power-switches))
- `clk_en` → the clock gate ([§9](#9--block-5-icg_cell-the-clock-gate))
- `iso_en` → the isolation cells ([§7](#7--block-3-iso_cell-the-isolation-clamp))
- `save` → the retention shadow ([§8](#8--block-4-ret_shadow-retention))
- `restore` and `dom_rst_n` → `pd_core` ([§5](#5--block-1-pd_core-the-switchable-domain))

It listens to `sw_ack` from the switch chain, and to its own `ret_valid`.

### ❓ Check yourself

**1. Why does `iso_en_R` reset to 1, when every other control register resets to 0?**

<details>
<summary>✅ Answer</summary>

**At chip reset the domain has no power** (the switches are open), so its outputs are X. They must be clamped from the very first cycle.

**If `iso_en` reset to 0**, X would reach the always-on side during the whole cold boot, until the FSM got around to isolating.

**The other resets also describe "domain off":**
- clock stopped
- domain in reset
- switches open
- nothing saved

</details>

**2. The FSM somehow lands in state 12 to 15 (unused codes). What happens?**

<details>
<summary>✅ Answer</summary>

**The `default` branch makes everything safe**, and the next state is `S_SW_OFF`:

| Wire | `default` sets it to | So |
|---|---|---|
| `clk_en` | CLR | the clock stops |
| `iso_en` | SET | the outputs are clamped |
| `dom_rst_n` | CLR | the domain goes into reset |
| `save`, `restore` | CLR | no copy happens |
| `ret_valid` | CLR | the shadow is not trusted |

**From `S_SW_OFF`**, the normal path continues to `S_OFF`. The next `pwr_up_req` then does a **cold** boot, because nobody knows whether the shadow is valid.

**The original jumped to `S_ON`.** That would claim the domain is running while its clock, isolation and reset could be in any mix.

</details>

---

## 11. 🔗 pg_top: how the wires connect

| Wire | From | To | Meaning |
|---|---|---|---|
| `clk` | testbench | `pmu_fsm`, `pwr_switch_chain`, `icg_cell` | the always-on clock |
| `rst_n` | testbench | `pmu_fsm`, `pwr_switch_chain` | chip reset (active low) |
| `pwr_down_req`, `pwr_up_req` | testbench | `pmu_fsm` | "please turn the domain off / on" |
| `sw_en` | `pmu_fsm` | `pwr_switch_chain` | close (1) or open (0) the switches |
| `sw_ack` | `pwr_switch_chain` | `pmu_fsm` | the supply is fully on |
| `vdd_on` | `pwr_switch_chain` | `pd_core` | the domain's (emulated) supply |
| `clk_en` | `pmu_fsm` | `icg_cell .en` | let the domain clock run |
| `gclk` | `icg_cell` | `pd_core` | the domain clock |
| `save` | `pmu_fsm` | `ret_shadow` | pulse: copy `ctx` into the shadow |
| `ctx` | `pd_core` | `ret_shadow .d_main` | the value to save (also watched by the testbench) |
| `shadow_q` | `ret_shadow .q_shadow` | `pd_core` | the saved copy |
| `restore` | `pmu_fsm` | `pd_core` | pulse: copy the shadow back into `ctx` |
| `dom_rst_n` | `pmu_fsm` | `pd_core .rst_n` | domain reset (active low) |
| `dout[7:0]`, `dvalid` | `pd_core` | 9 × `iso_cell .in` | the domain's outputs (X when off) |
| `iso_en` | `pmu_fsm` | all 9 `iso_cell .iso_en` | clamp the outputs |
| `dout_iso`, `dvalid_iso` | 9 × `iso_cell .out` | testbench (the always-on world) | what the rest of the chip sees: never X |
| `pmu_state` | `pmu_fsm .current_state` | testbench | debug: the current step |

**Follow one wire from end to end: `iso_en`**

1. It is born in `pmu_fsm` as `iso_en_R`, which resets to 1.
2. `S_ISO_ON` sets it; `S_ISO_OFF` clears it.
3. `assign iso_en = iso_en_R;` puts it on the `pg_top` wire `iso_en`.
4. That wire reaches all nine `iso_cell`s.
5. Each one computes `out = iso_en ? 0 : in`.
6. The result is `dout_iso`, which the testbench, and assertions A1, A5 and A6, watch.

```systemverilog
// ============================================================
// pg_top : ties it all together
// ============================================================
module pg_top import pmu_pkg::*; (
//---------------------------------------------------------------------------
//System signals (always-on)
  input  logic       clk          ,
  input  logic       rst_n        ,
//---------------------------------------------------------------------------
//Power requests
  input  logic       pwr_down_req ,
  input  logic       pwr_up_req   ,
//---------------------------------------------------------------------------
//Work into the domain
  input  logic       wr_ctx       ,
  input  logic       wr_acc       ,
  input  logic [7:0] wdata        ,
//---------------------------------------------------------------------------
//What the always-on world sees
  output logic [7:0] dout_iso     ,
  output logic       dvalid_iso   ,
  output pmu_state_e pmu_state
);
  logic       clk_en, iso_en, save, restore, dom_rst_n, sw_en;   // PMU -> helpers / domain
  logic       sw_ack, vdd_on, gclk;
  logic [7:0] ctx, acc, dout, shadow_q;
  logic       dvalid;

  /*  requests, sw_ack ----> pmu_fsm ----> clk_en, iso_en, save, restore, dom_rst_n, sw_en  */
  pmu_fsm u_pmu (.clk, .rst_n, .pwr_down_req, .pwr_up_req, .sw_ack,
                 .clk_en, .iso_en, .save, .restore, .dom_rst_n, .sw_en,
                 .current_state(pmu_state));

  /*  sw_en ----> pwr_switch_chain ----> vdd_on (domain supply), sw_ack (back to PMU)  */
  pwr_switch_chain #(.N_SEG(4)) u_sw (.clk, .rst_n, .sw_en, .vdd_on, .sw_ack);

  /*  clk_en ----> icg_cell ----> gclk (domain clock)  */
  icg_cell u_icg (.clk, .en(clk_en), .test_en(1'b0), .gclk);

  /*  save + ctx ----> ret_shadow ----> shadow_q (kept while the domain is off)  */
  ret_shadow #(.W(8)) u_ret (.save, .d_main(ctx), .q_shadow(shadow_q));

  /*  vdd_on, gclk, dom_rst_n, restore + shadow_q ----> pd_core ----> dout, dvalid  */
  pd_core u_core (.vdd_on, .gclk, .rst_n(dom_rst_n), .restore, .shadow_q,
                  .wr_ctx, .wr_acc, .wdata, .ctx, .acc, .dout, .dvalid);

  /*  dout, dvalid + iso_en ----> iso_cell x9 ----> dout_iso, dvalid_iso (always-on world)  */
  for (genvar i = 0; i < 8; i++) begin : g_iso
    iso_cell #(.CLAMP(1'b0)) u_iso (.in(dout[i]), .iso_en, .out(dout_iso[i]));
  end
  iso_cell #(.CLAMP(1'b0)) u_iso_v (.in(dvalid), .iso_en, .out(dvalid_iso));
endmodule
```

---

## 12. 🎬 Watch it run, cycle by cycle

### 12.1 The trace the testbench prints

How to read a trace line:
- `[ 206] S_ISO_ON -> ... iso_en=1` means: the step `S_ISO_ON` ended at the 205 ns clock edge, and these are the wires just after that edge.
- The trace prints 1 ns after the edge, so the flops have already updated.
- A line is printed only when a wire changes.

Below is the real output of the clean run (Icarus Verilog 12):

```text
---- cold boot (chip reset) ----
[  26] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=0
[  66] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[  86] S_RST_OFF -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[  96] S_ISO_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 106] S_CLK_ON  -> clk_en=1 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
   PASS ctx before power-down          = a5
   PASS acc before power-down          = 13
---- power-down request ----
[ 196] S_CLK_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 206] S_ISO_ON  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 216] S_SAVE    -> clk_en=0 iso_en=1 save=1 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 226] S_RST_ON  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 236] S_SW_OFF  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=1
[ 246] S_SW_OFF  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=0
[ 255] domain OFF   (ctx=xx acc=xx  dout_iso=00 valid=0)
   PASS dout_iso while OFF (clamp)     = 00
   PASS ctx is X while OFF (state lost)
---- power-up request ----
[ 326] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=0
[ 366] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 386] S_RESTORE -> clk_en=0 iso_en=1 save=0 restore=1 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 396] S_RST_OFF -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 406] S_ISO_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 416] S_CLK_ON  -> clk_en=1 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 420] domain ON    (ctx=a5 acc=00  dout_iso=a5 valid=1)
   PASS ctx after power-up (retained)  = a5
   PASS acc after power-up (reset)     = 00
   PASS dout after resume              = a4
---- power-down request ----
[ 496] S_CLK_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 506] S_ISO_ON  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 516] S_SAVE    -> clk_en=0 iso_en=1 save=1 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 526] S_RST_ON  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 536] S_SW_OFF  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=1
[ 546] S_SW_OFF  -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=0
[ 555] domain OFF   (ctx=xx acc=xx  dout_iso=00 valid=0)
---- power-up request ----
[ 576] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=0
[ 616] S_SW_ON   -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 636] S_RESTORE -> clk_en=0 iso_en=1 save=0 restore=1 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 646] S_RST_OFF -> clk_en=0 iso_en=1 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 656] S_ISO_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 666] S_CLK_ON  -> clk_en=1 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 670] domain ON    (ctx=3c acc=00  dout_iso=3c valid=1)
   PASS ctx after 2nd cycle            = 3c
==============================================
 checks passed = 8   failures = 0
 TEST PASSED
==============================================
```

### 12.2 Power-down

![Power-down: one wire changes per clock edge](img/pg/wave_power_down.png)

| Clock edge | Step that ends | What changes | What it means |
|:--:|---|---|---|
| 185 ns | `S_ON` sees `pwr_down_req` | state → `S_CLK_OFF` | the sequence starts |
| 195 ns | **1** `S_CLK_OFF` | `clk_en` 1 → 0 | this edge carries the last `gclk` pulse |
| 205 ns | **2** `S_ISO_ON` | `iso_en` 0 → 1 | outside: `dout_iso = 00`, `dvalid_iso = 0` |
| 215 ns | **3** `S_SAVE` | `save` 0 → 1, `ret_valid` → 1 | `shadow_q` ← `a5` |
| 225 ns | **4** `S_RST_ON` | `dom_rst_n` 1 → 0, `save` 1 → 0 | `ctx`, `acc` → `00` |
| 235 ns | **5** `S_SW_OFF` (first cycle) | `sw_en` 1 → 0 | the switches are told to open |
| 245 ns | `S_SW_OFF` (waiting) | `seg` → `0000`, `vdd_on = sw_ack = 0` | inside: `ctx`, `acc`, `dout` → X |
| 255 ns | `S_SW_OFF` sees `sw_ack = 0` | state → `S_OFF` | the domain is off |

### 12.3 Power-up

![Power-up: the same steps, walked back out](img/pg/wave_power_up.png)

| Clock edge | Step that ends | What changes | What it means |
|:--:|---|---|---|
| 315 ns | `S_OFF` sees `pwr_up_req` | state → `S_SW_ON` | the sequence starts |
| 325 ns | **1** `S_SW_ON` (first cycle) | `sw_en` 0 → 1 | the switches are told to close |
| 335 / 345 / 355 ns | `S_SW_ON` (waiting) | `seg` → `0001` → `0011` → `0111` | one more segment per clock |
| 365 ns | `S_SW_ON` (waiting) | `seg` → `1111`, `vdd_on = sw_ack = 1` | the power is back **while reset is held**: `ctx`, `acc` → `00` |
| 375 ns | `S_SW_ON` sees `sw_ack = 1` and `ret_valid = 1` | state → `S_RESTORE` | warm boot |
| 385 ns | **2** `S_RESTORE` | `restore` 0 → 1 | `ctx` ← `a5` |
| 395 ns | **3** `S_RST_OFF` | `dom_rst_n` 0 → 1, `restore` 1 → 0 | the domain leaves reset |
| 405 ns | **4** `S_ISO_OFF` | `iso_en` 1 → 0 | outside: `dout_iso = a5`, `dvalid_iso = 1` |
| 415 ns | **5** `S_CLK_ON` | `clk_en` 0 → 1 | state → `S_ON` |
| 425 ns | — | the first `gclk` pulse | the domain runs again |

---

## 13. 🧪 The testbench and the six assertions

### 13.1 The test plan

```text
 chip reset ─► cold boot (PMU powers the domain up, no restore)
   ─► write ctx = A5, add 10 and 03 into acc ─► check ctx = A5, acc = 13
   ─► power down ─► check dout_iso = 00 (clamped) and ctx = X (state lost)
   ─► wait 5 cycles
   ─► power up   ─► check ctx = A5 (retained) and acc = 00 (reset)
   ─► add 01     ─► check dout_iso = A5 ^ 01 = A4 (the domain works again)
   ─► write ctx = 3C ─► power down + power up ─► check ctx = 3C
   ─► 8 checks, 6 assertions all the time ─► "TEST PASSED"
```

```systemverilog
  /*----------------------------------------------------------------------------*/
  /*  Test: cold boot -> work -> power-down -> power-up -> work -> 2nd cycle    */
  /*----------------------------------------------------------------------------*/
  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    repeat (2) @(negedge clk);
    rst_n = 1;
    $display("---- cold boot (chip reset) ----");
    wait (st == S_ON);                           // cold boot finished

    write_ctx(8'hA5);
    add_acc(8'h10); add_acc(8'h03);
    @(negedge clk);
    check("ctx before power-down", dut.ctx, 8'hA5);
    check("acc before power-down", dut.acc, 8'h13);

    power_down();
    check("dout_iso while OFF (clamp)", dout_iso, 8'h00);
    if (!$isunknown(dut.ctx)) begin
      fail_cnt++; $error("ctx should be corrupted (X) while off");
    end else begin
      pass_cnt++; $display("   PASS ctx is X while OFF (state lost)");
    end

    repeat (5) @(negedge clk);
    power_up();
    check("ctx after power-up (retained)", dut.ctx, 8'hA5);
    check("acc after power-up (reset)",    dut.acc, 8'h00);

    add_acc(8'h01);                              // the domain works again
    @(negedge clk);
    check("dout after resume", dout_iso, 8'hA5 ^ 8'h01);

    write_ctx(8'h3C);                            // second cycle, back to back
    power_down(); power_up();
    check("ctx after 2nd cycle", dut.ctx, 8'h3C);

    repeat (3) @(negedge clk);                   // let the assertions sample the last edges
    $display("==============================================");
    $display(" checks passed = %0d   failures = %0d", pass_cnt, fail_cnt);
    if (fail_cnt == 0) $display(" TEST PASSED");
    else               $display(" TEST FAILED");
    $display("==============================================");
    $finish;
  end
```

### 13.2 The six assertions

How to read one of them:
- `@(posedge clk) disable iff (!rst_n) A |-> B` means: "at every clock edge after chip reset, whenever A is true, B must also be true".
- Signals are sampled **just before** the edge.
- `$rose(x)` and `$fell(x)` compare that sample with the one from the previous edge.

```systemverilog
  /*----------------------------------------------------------------------------*/
  /*  Power-intent assertions (what UPF + a power-aware simulator check)        */
  /*----------------------------------------------------------------------------*/
  // A1: whenever the domain supply is off, isolation MUST be on
  a_iso_when_off      : assert property (@(posedge clk) disable iff (!rst_n)
                          !dut.vdd_on |-> dut.iso_en)
                        else begin fail_cnt++; $error("A1: domain off without isolation"); end

  // A2: isolation turns on only after the clock is already stopped
  a_iso_after_clk_off : assert property (@(posedge clk) disable iff (!rst_n)
                          $rose(dut.iso_en) |-> !dut.clk_en)
                        else begin fail_cnt++; $error("A2: isolation enabled with clock running"); end

  // A3: save / restore only with the clock stopped
  a_save_clk_off      : assert property (@(posedge clk) disable iff (!rst_n)
                          (dut.save || dut.restore) |-> !dut.clk_en)
                        else begin fail_cnt++; $error("A3: save/restore with clock running"); end

  // A4: restore only when the supply is good (ack received)
  a_restore_pwr_ok    : assert property (@(posedge clk) disable iff (!rst_n)
                          dut.restore |-> dut.sw_ack)
                        else begin fail_cnt++; $error("A4: restore before power good"); end

  // A5: isolation released only after reset is released, and before the clock restarts
  a_iso_release_order : assert property (@(posedge clk) disable iff (!rst_n)
                          $fell(dut.iso_en) |-> (dut.dom_rst_n && dut.vdd_on && !dut.clk_en))
                        else begin fail_cnt++; $error("A5: isolation released in wrong order"); end

  // A6: what the always-on world sees is NEVER X (after chip reset)
  a_no_x_out          : assert property (@(posedge clk) disable iff (!rst_n)
                          !$isunknown({dout_iso, dvalid_iso}))
                        else begin fail_cnt++; $error("A6: X leaked out of power domain"); end
```

| # | The rule in plain words | Which order it guards | What trips it |
|:--:|---|---|---|
| A1 | While the power is off, isolation is on | down 2 before down 5; up 4 after up 1 | `BUG_NO_ISO`: 19 times |
| A2 | Isolation turns on only after the clock has stopped | down 1 before down 2 | Swapping down steps 1 and 2 |
| A3 | Save and restore only with the clock stopped | down 1 before 3; up 2 before 5 | Saving or restoring a running domain |
| A4 | Restore only when the supply is good | up 1 (wait for ack) before up 2 | Restoring before `sw_ack` |
| A5 | Isolation is released only after reset is released, with power on and the clock still off | up 3 before up 4 before up 5 | `BUG_CLK_BEFORE_ISO_OFF`: 3 times |
| A6 | The always-on side never sees X | everything | `BUG_NO_ISO`: 19 times; missing `posedge vdd_on`: 25 times |

The counts come from real runs of the bug options in [§14](#14--break-it-on-purpose). A2, A3 and A4 have no bug option: their entries name the mistake each one would catch.

> 💡 The assertions check the **order of the control wires**. The `check()` calls check the **data** (retained, reset, clamped). You need both: a "reset before save" bug moves every wire legally, and only the data check catches it.

### 13.3 Map of the testbench

| Block | When it acts | What drives it | Why it exists |
|---|---|---|---|
| A1 `a_iso_when_off` | every always-on clock | `vdd_on`, `iso_en` | isolation covers the whole unpowered time |
| A2, A3 | when `iso_en` rises / whenever `save` or `restore` is 1 | `clk_en` | the clock must already be stopped |
| A4 | whenever `restore = 1` | `sw_ack` | restore only into a powered domain |
| A5 | when `iso_en` falls | `dom_rst_n`, `vdd_on`, `clk_en` | the de-isolation order |
| A6 | every always-on clock | `dout_iso`, `dvalid_iso` | X must never leak into the always-on world |
| Trace | every clock | the control wires | prints one line per change (`+notrace` turns it off) |
| Directed test | write → down → check → up → check, twice | the tasks | retained vs not retained, clamps, resume |

---

## 14. 🐞 Break it on purpose

Each bug is a compile option: add it to the compile options in EDA Playground, or pass it to the simulator. The results below are from real runs.

| Compile with | What changes | What catches it (real run) |
|---|---|---|
| *(nothing)* | — | `checks passed = 8   failures = 0`, **TEST PASSED** |
| `+define+BUG_NO_ISO` | `S_ISO_ON` leaves `iso_en_sel` on HOLD, so isolation never turns on | **A1 ×19, A6 ×19**, and "dout_iso while OFF (clamp): got xx exp 00" |
| `+define+BUG_CLK_BEFORE_ISO_OFF` | Power-up order becomes `S_RST_OFF → S_CLK_ON → S_ISO_OFF → S_ON` | **A5 ×3** (the cold boot and both power-ups) |
| `+define+BUG_NO_RESTORE` | `S_SW_ON` always skips `S_RESTORE` | 3 data checks fail: `ctx` after power-up `00` (expected `a5`), dout after resume `01` (expected `a4`), `ctx` after the 2nd cycle `00` (expected `3c`) |
| Delete `or posedge vdd_on` from `acc`'s list | `acc` is never woken when the power returns | **A6 ×25** and 3 checks: `acc` is X from the cold boot onwards ([§5](#5--block-1-pd_core-the-switchable-domain)) |

**Notes:**
- In your notes, `BUG_CLK_BEFORE_ISO_OFF` is called `BUG_EARLY_ISO_RELEASE`. It was renamed because the bug is really "the clock restarts while the domain is still isolated".
- Why that is a bug:
  - The domain runs for a cycle with its outputs clamped, so anything it does in that cycle is invisible outside.
  - When the clamp is then released, the outside sees the domain mid-operation.

**What the `BUG_NO_ISO` run prints at the first power-down** (Icarus Verilog 12, with the six assertions written as an equivalent procedural block, see [§18](#18--full-code-and-how-to-run). The file name and line number at the start of each ERROR line are left out):

```text
---- power-down request ----
[ 196] S_CLK_OFF -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 216] S_SAVE    -> clk_en=0 iso_en=0 save=1 restore=0 dom_rst_n=1 sw_en=1 | vdd_on=1
[ 226] S_RST_ON  -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=0 sw_en=1 | vdd_on=1
[ 236] S_SW_OFF  -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=1
[ 246] S_SW_OFF  -> clk_en=0 iso_en=0 save=0 restore=0 dom_rst_n=0 sw_en=0 | vdd_on=0
ERROR: A1: domain off without isolation
       Time: 255  Scope: tb
ERROR: A6: X leaked out of power domain
       Time: 255  Scope: tb
[ 255] domain OFF   (ctx=xx acc=xx  dout_iso=xx valid=x)
ERROR: dout_iso while OFF (clamp): got xx exp 00
       Time: 255  Scope: tb.check
   PASS ctx is X while OFF (state lost)
```

There is **no `S_ISO_ON` line** in this trace: the trace prints a line only when a wire changes, and with this bug `iso_en` never changes.

---

## 15. 🔬 What a power-aware simulator does

From your notes (3.7), a power-aware simulator does two big things:

- **Corruption:** when a domain's supply is OFF, all its flops and outputs are driven to X (simstate CORRUPT).
- **Virtual cells:** the isolation, retention and level-shifter cells written in UPF are added to the simulation model, even though your RTL does not contain them.

**This example does both by hand.** That is why it runs on any simulator:

| In this example (by hand) | What a power-aware simulator does from UPF | UPF command |
|---|---|---|
| `if (!vdd_on) ctx <= 'x;` and `dout = vdd_on ? ... : 'x` | Corrupts the whole domain to X while its supply is off | the domain's supply net is switched off |
| `pwr_switch_chain` driving `vdd_on` | A switch model drives the domain supply from the control port and reports the ack | `create_power_switch` |
| the 9 `iso_cell`s | Virtual isolation cells on the domain's outputs | `set_isolation` |
| `ret_shadow` plus `else if (restore)` | Virtual retention: save and restore of the listed flops | `set_retention` |
| `posedge vdd_on` with reset priority | Flops stay X at power-on until a reset or a write | automatic |
| *(not needed here: one voltage)* | Level shifters between domains at different voltages | `set_level_shifter` |

**The power intent for this example**, sketched in the same style as the [complete UPF file](upf.md#10--the-complete-upf-file):

```tcl
create_power_domain PD_CORE -elements {u_core} -supply {primary SS_CORE}

create_power_switch SW_CORE \
  -domain             PD_CORE               \
  -input_supply_port  {vin  VDD}            \
  -output_supply_port {vout VDD_CORE}       \
  -control_port       {en   u_pmu/sw_en}    \
  -ack_port           {ack  u_pmu/sw_ack}   \
  -on_state           {ON   vin {en}}       \
  -off_state          {OFF  {!en}}

set_isolation ISO_CORE \
  -domain               PD_CORE           \
  -applies_to           outputs           \
  -clamp_value          0                 \
  -isolation_supply_set SS_AON            \
  -isolation_signal     u_pmu/iso_en      \
  -isolation_sense      high              \
  -location             parent

set_retention RET_CORE_CTX \
  -domain               PD_CORE                 \
  -elements             {u_core/ctx}            \
  -retention_supply_set SS_AON                  \
  -save_signal          {u_pmu/save    high}    \
  -restore_signal       {u_pmu/restore high}
```

**What UPF does not do for you:** it doesn't generate `sw_en`, `iso_en`, `save` or `restore`, or their timing. That is the PMU RTL of [§10](#10--block-6-pmu_fsm-the-manager). Running it under power-aware simulation is how you prove the timing is right. More: [upf §11](upf.md#11--power-aware-simulation-what-happens-to-your-rtl).

**Why a normal simulator is not enough:** without corruption, an "off" domain keeps its values in simulation. A missing isolation cell or a missing reset then looks fine, and the bug only shows up in silicon.

---

## 16. 📝 Memory sheet

```text
SEQUENCE
  DOWN  1 clock off   2 iso on   3 save   4 reset on   5 switch off (wait ack = 0)
  UP    1 switch on (wait ack = 1)   2 restore   3 reset off   4 iso off   5 clock on
  Onion: clock is the skin, isolation next, power is the core.
         Retention + reset is the one ring that is not a mirror:
         retention first, reset second, both ways.

PMU FSM (your style)
  state register: sync active-low reset -> S_SW_ON (cold boot = power-up steps)
  always @(*) case: EVERY state assigns all 7 _sel codes + next_state
  one register per wire: CLR -> 0, SET -> 1, HOLD -> keep; xxx_R -> assign xxx
  a step's wire changes at the clock edge that ENDS the step (flop output, no glitch)
  iso_en resets to 1 (the domain starts unpowered)
  ret_valid: 1 after a save -> warm boot (restore); 0 -> cold boot (skip restore)
  default: clock off, isolate, reset, forget the shadow -> S_SW_OFF

BLOCKS
  switch chain : on one segment per clock, off all at once, ack = last segment
  iso_cell     : out = iso_en ? CLAMP : in; on the always-on side; clamp = inactive value
  ret_shadow   : save copies main -> shadow (always-on); no reset on the shadow
  pd_core      : X when off; async domain reset; restore beats reset; posedge vdd_on

CHECKS
  A1 power off => iso on          A2 iso rises  => clock already off
  A3 save/restore => clock off    A4 restore    => sw_ack
  A5 iso falls => reset released, power on, clock still off
  A6 the outside never sees X
```

---

## 17. 🎤 Interview questions

**1. Walk me through power-down and power-up. Why that order?**

<details>
<summary>✅ Answer</summary>

**Down:** quiesce, then:
1. Clock off, so the state stands still.
2. Isolate, so the outputs are clamped before they can go X.
3. Save, while the state is still powered.
4. Reset on, so the domain will wake up in a known state.
5. Switch off, and wait for the ack.

**Up:**
1. Switch on, and wait for the ack: the supply must be stable first.
2. Restore, while the clock is still off and the domain is still in reset.
3. Release reset: everything is now known.
4. De-isolate: the outputs are now valid.
5. Clock on: everything is ready.

**Memory aid:** an onion. Clock outside, then isolation, then power at the core. Retention always comes before reset, both ways.

</details>

**2. Why save before reset? What happens if they are swapped?**

<details>
<summary>✅ Answer</summary>

The domain reset clears `ctx` to `00` (mark B in [§8](#8--block-4-ret_shadow-retention)). A save after that stores `00`, so the power-up "restores" `00`: the data is **silently** lost.

The sequence assertions don't catch this, because every wire still moves in a legal way. **Only a data check** (`ctx` after power-up) catches it.

</details>

**3. Why do the power switches turn on gradually but turn off all at once?**

<details>
<summary>✅ Answer</summary>

**Turning on** has to charge the domain's capacitance. Closing every switch at once draws a large **in-rush current**. That causes **IR drop** on the shared supply, which can upset the always-on logic that is still running, and the large di/dt adds noise.

**Closing one segment at a time** spreads the same charge over time. In the simple RC model the peak is 4× lower. The price is a slower wake-up.

**Turning off** has nothing to charge, so there is no surge and all the switches can open together.

</details>

**4. What is `sw_ack`, why wait for it, and what if it never comes?**

<details>
<summary>✅ Answer</summary>

**What it is:** the switch chain's "the supply is fully on" signal (here, the last segment of the chain).

**Why wait for it:** the delay depends on PVT and on the physical design. So the PMU waits for the handshake instead of counting a fixed number of cycles. A4 checks that restore never comes before it.

**If it never comes:** this FSM would wait in `S_SW_ON` forever. A real PMU:
- synchronises `sw_ack` into its own clock
- adds a **timeout counter** that reports an error (an interrupt or status bit) instead of hanging

</details>

**5. Where do isolation cells sit, which signals need them, and which clamp value do you use?**

<details>
<summary>✅ Answer</summary>

**Which signals:** the **outputs** of the domain that can be switched off, going to logic that stays on. Inputs into an off domain need nothing.

**Where:** on the **always-on** side (`-location parent`), powered by an always-on supply, because they must work while the domain is off.

**Which clamp value:** each signal's **inactive** value:
- 0 for active-high signals (`valid`, `req`), with an AND-type cell
- 1 for active-low signals (`irq_n`), with an OR-type cell

Some designs use a latch-type isolation cell, which holds the last value instead of a constant.

</details>

**6. Why are the PMU outputs registered?**

<details>
<summary>✅ Answer</summary>

A combinational decode of the state can **glitch** while the state bits change. On these wires a glitch is a real event:
- `iso_en`: un-clamps for a moment, so X can escape
- `save` / `restore`: these are **edge**-triggered, so one glitch is a full copy of a wrong value
- `dom_rst_n`: resets the running domain
- `sw_en`: starts powering the domain on or off

Taking each wire straight from a flop (`xxx_R`) makes it glitch-free.

</details>

**7. Why is the domain reset asynchronous?**

<details>
<summary>✅ Answer</summary>

It is used while the domain **clock is stopped**: it is asserted in down step 4, after the clock stopped in step 1, and released in up step 3, before the clock restarts in step 5. A synchronous reset would need a clock edge to take effect, and none comes.

</details>

**8. Why is `posedge vdd_on` in the sensitivity lists? Would real hardware need anything like it?**

<details>
<summary>✅ Answer</summary>

**It is a simulation-model detail.** Real asynchronous reset is **level**-sensitive: a flop that powers up while reset is held simply comes up in reset.

**In Verilog**, an `always` block wakes only on an edge. During power-up `rst_n` is *already* low, so it has no new edge. Without the supply's edge, the flop stays X.

**Hardware needs no extra logic.** What hardware does need is the **rule** this exposes: hold reset during the whole power-up. A power-aware simulator models this for you.

</details>

**9. Restore before reset release, or after? Is it always the same?**

<details>
<summary>✅ Answer</summary>

**In this example: restore first, while reset is still held** (restore beats reset in `pd_core`). Then release reset. When the domain is let go, the retained flops already hold their saved values, and every other flop holds its reset value.

**It depends on the retention cell:**
- **Single-pin "live slave" cell:** the retention mode blocks the flop's reset, so the order is the other way round. Release reset while retention still holds, then leave retention.

**The rule behind both:** a reset must never be able to wipe the retained value.

</details>

**10. What is a cold boot vs a warm boot, and how does the PMU know which one it is doing?**

<details>
<summary>✅ Answer</summary>

| | Cold boot | Warm boot |
|---|---|---|
| When | after a chip reset | after a normal power-down |
| Saved state | nothing ever saved (the shadow holds X) | the shadow holds a real value |
| `ret_valid` | 0 | 1 (set in `S_SAVE`) |
| Path from `S_SW_ON` | straight to `S_RST_OFF` (no restore) | through `S_RESTORE` |

The `default` state clears `ret_valid`, so after any upset the next power-up is a cold boot.

</details>

**11. What does a power-aware simulator add, and why can't a normal simulator find these bugs?**

<details>
<summary>✅ Answer</summary>

**It reads the UPF and adds:**
- **corruption** (X) for every domain whose supply is off
- virtual **isolation**, **retention** and **level-shifter** cells
- supply states that the testbench can drive

**Why a normal simulator misses these bugs:** in a normal simulation an "off" domain keeps its values. A missing clamp, a missing reset or a wrong sequence then looks fine, and the bug only appears in silicon.

</details>

**12. In a real project, which of these blocks would you write as the RTL designer?**

<details>
<summary>✅ Answer</summary>

**You write:**
- the **PMU sequencer** (this FSM, plus the handshakes and timeouts)
- the domain's RTL, with proper resets and the quiesce handshake (idle/ack before power-down)
- the assertions and the power-aware testbench

**UPF and the library supply** the isolation cells, retention flops and power switches (`set_isolation`, `set_retention`, `create_power_switch`). You also review the UPF with the low-power team.

</details>

**13. The shadow `q_shadow` has no reset. Isn't that a bug?**

<details>
<summary>✅ Answer</summary>

**No, it is required.** The domain reset is asserted in down step 4, **one clock after** the save. If that reset reached the shadow, it would wipe the value we just saved.

The only cost is that the shadow is X until the first save. `ret_valid` handles that: no restore happens until a real save has occurred.

</details>

**14. Why not turn the clock on before releasing isolation (`BUG_CLK_BEFORE_ISO_OFF`)? Some flows do.**

<details>
<summary>✅ Answer</summary>

**In this design, A5 requires the clock to still be off when isolation drops.** Then the outside sees one clean change from the clamp to a static, valid value, and both sides start clocking together.

**If the clock runs while the domain is still isolated**, the domain can start work or transactions that the outside can't see. When the clamp is released, the outside catches the domain mid-operation.

**Some flows do run a few clocks while isolated**, for example to settle a reset synchroniser or initialise a memory. That is fine only if the design guarantees that nothing in that window needs to be seen outside.

**The interview point:** the exact order depends on the design, but the rules in §4.4 do not.

</details>

---

## 18. 📄 Full code and how to run

### How to run

| Simulator | How |
|---|---|
| **EDA Playground** | Paste `design.sv` and `testbench.sv`. Choose **Aldec Riviera-PRO** or **Synopsys VCS**: the concurrent assertions need a commercial simulator. Add `+define+BUG_NO_ISO` (or another bug) to the compile options to try a bug. Add `+notrace` to the run options to hide the trace. |
| **VCS** | `vcs -sverilog design.sv testbench.sv && ./simv` (bug: add `+define+BUG_NO_ISO` to the `vcs` line) |
| **Icarus Verilog 12** | It cannot compile `assert property`. To check this guide, the same six rules were also written as a procedural `always @(posedge clk)` block. One Icarus pitfall found on the way: `$isunknown` on a concatenation gave wrong answers, but `(^{dout_iso, dvalid_iso}) === 1'bx` works. |

### Map of `design.sv`

| Block | When it acts | What drives it | Why it exists |
|---|---|---|---|
| `pmu_pkg` | compile time | — | the state names and the CLR / SET / HOLD codes, shared with the testbench |
| `icg_cell` | every `clk`; `en` is sampled while `clk` is low | `clk_en` | stops the domain clock without a glitch |
| `iso_cell` ×9 | combinational | `dout`, `dvalid`, `iso_en` | clamps the outputs to 0 while isolated |
| `pwr_switch_chain` | every always-on clock: one more segment while `sw_en = 1`, all off when 0 | `sw_en` | staggered turn-on limits in-rush; ack = last segment = power good |
| `ret_shadow` | rising edge of `save` | `ctx` (`d_main`) | an always-on copy of the retained register |
| `pd_core.ctx` | `gclk`, reset, `restore`, or a `vdd_on` edge | `wdata`, `shadow_q`, `vdd_on` | retained: X when off, restore beats reset |
| `pd_core.acc` | `gclk`, reset, or a `vdd_on` edge | `wdata`, `vdd_on` | not retained: X when off, reset value at power-up |
| `pmu_fsm` control path | every always-on clock | requests, `sw_ack`, `ret_valid_R` | walks the sequence and picks one `_sel` per wire; cold vs warm boot |
| `pmu_fsm` datapath | every always-on clock | the seven `_sel` codes | one register per control wire, so the outputs are glitch-free |
| `pg_top` | — | — | wiring only |

### design.sv

<details>
<summary>📄 design.sv (all of it)</summary>

```systemverilog
// design.sv : power gating, emulated in plain SystemVerilog (no UPF needed)
//
//   pmu_fsm          : always-on power controller (the sequencer)       <- the RTL you really write
//   pwr_switch_chain : daisy-chained header switches (limits in-rush)   <- from UPF in a real flow
//   icg_cell         : latch-based clock gate                           <- library cell
//   ret_shadow       : always-on retention storage ("balloon latch")    <- from UPF in a real flow
//   iso_cell         : isolation clamp on the domain outputs            <- from UPF in a real flow
//   pd_core          : the switchable (power-gated) domain              <- your RTL + X-modelling
//   pg_top           : ties it all together
//
// "Supply off" is modelled by forcing state to X: exactly what a power-aware simulator does.
//
// Break it on purpose (compile option):
//   +define+BUG_NO_ISO              isolation is never turned on        -> A1, A6 fire
//   +define+BUG_CLK_BEFORE_ISO_OFF  clock restarts before iso release   -> A5 fires
//   +define+BUG_NO_RESTORE          retention never restored            -> retention check fails

// ============================================================
// pmu_pkg : state names and _sel codes (shared with the testbench)
// ============================================================
package pmu_pkg;
  typedef enum logic [3:0] {
    S_ON      = 4'd0,    // domain running
    //-----POWER-DOWN steps-----
    S_CLK_OFF = 4'd1,    // 1. stop the domain clock
    S_ISO_ON  = 4'd2,    // 2. clamp the domain outputs
    S_SAVE    = 4'd3,    // 3. copy ctx into the always-on shadow
    S_RST_ON  = 4'd4,    // 4. put the domain into reset
    S_SW_OFF  = 4'd5,    // 5. open the power switches, wait for sw_ack = 0
    S_OFF     = 4'd6,    // domain off
    //-----POWER-UP steps-----
    S_SW_ON   = 4'd7,    // 1. close the power switches, wait for sw_ack = 1
    S_RESTORE = 4'd8,    // 2. copy the shadow back into ctx (warm boot only)
    S_RST_OFF = 4'd9,    // 3. release the domain reset
    S_ISO_OFF = 4'd10,   // 4. release the clamps
    S_CLK_ON  = 4'd11    // 5. restart the domain clock
  } pmu_state_e;

  // _sel code of every 1-bit control register
  localparam logic [1:0] CLR  = 2'b00;   // load 0
  localparam logic [1:0] SET  = 2'b01;   // load 1
  localparam logic [1:0] HOLD = 2'b10;   // keep the old value
endpackage


// ============================================================
// icg_cell : latch-based clock gate (same as Example 1)
// ============================================================
module icg_cell (
  input  logic clk     ,
  input  logic en      ,
  input  logic test_en ,
  output logic gclk
);
  logic en_l;
  always_latch if (!clk) en_l = en | test_en;   // en may only change while clk is low
  assign gclk = clk & en_l;
endmodule


// ============================================================
// iso_cell : isolation clamp
//   iso_en = 1 -> out = CLAMP, whatever (even X) comes in
//   Sits on the ALWAYS-ON side: it must work while the domain is off.
// ============================================================
module iso_cell #(parameter bit CLAMP = 1'b0) (
  input  logic in     ,   // from the switchable domain (X when it is off)
  input  logic iso_en ,   // from the PMU
  output logic out        // to the always-on world
);
  assign out = iso_en ? CLAMP : in;
endmodule


// ============================================================
// pwr_switch_chain : N header-switch segments in a daisy chain
//   Turning on: one more segment per clock (staggered -> small in-rush current).
//   Turning off: all at once (nothing to charge, so no in-rush).
//   vdd_on / sw_ack = the LAST segment is on = the whole rail is up.
// ============================================================
module pwr_switch_chain #(parameter int N_SEG = 4) (
//---------------------------------------------------------------------------
//System signals (always-on)
  input  logic clk    ,
  input  logic rst_n  ,
//---------------------------------------------------------------------------
//From the PMU
  input  logic sw_en  ,   // 1 = close the switches (power on)
//---------------------------------------------------------------------------
//To the domain and back to the PMU
  output logic vdd_on ,   // domain supply is good
  output logic sw_ack     // handshake back to the PMU
);
  logic [N_SEG-1:0] seg;  // seg[i] = 1 : segment i is ON

  //Switch_Segment_Logic
  always @(posedge clk) begin
    if(!rst_n)
      seg <= '0;                                           // chip reset: all switches open
    else begin
           if(sw_en)   seg <= {seg[N_SEG-2:0], 1'b1};      // one more segment per clock
      else             seg <= '0;                          // open them all at once
    end
  end
  assign vdd_on = seg[N_SEG-1];
  assign sw_ack = seg[N_SEG-1];
endmodule


// ============================================================
// ret_shadow : always-on copy of the retained register
//   Captures on the rising edge of save, like the save pin of a retention flop.
//   Powered by the always-on supply, so it keeps its value while the domain is off.
// ============================================================
module ret_shadow #(parameter int W = 8) (
  input  logic         save     ,   // pulse from the PMU
  input  logic [W-1:0] d_main   ,   // ctx, the main (switchable) flop
  output logic [W-1:0] q_shadow     // back to pd_core for restore
);
  always @(posedge save) q_shadow <= d_main;
endmodule


// ============================================================
// pd_core : the switchable (power-gated) domain
//   ctx : RETAINED register   -> survives power-off through ret_shadow
//   acc : NON-retained        -> comes back as its reset value
//   vdd_on emulates the supply. In a real flow it is a supply net in UPF, and the
//   power-aware simulator adds the "X when off" and "restore" behaviour for you.
// ============================================================
module pd_core (
//---------------------------------------------------------------------------
//Power, clock and reset (from the always-on side)
  input  logic       vdd_on   ,   // emulated supply: 1 = powered
  input  logic       gclk     ,   // gated clock from icg_cell
  input  logic       rst_n    ,   // domain reset from the PMU (asynchronous: the clock is OFF when it is used)
//---------------------------------------------------------------------------
//Retention
  input  logic       restore  ,   // pulse from the PMU
  input  logic [7:0] shadow_q ,   // saved copy from ret_shadow
//---------------------------------------------------------------------------
//Work (from the testbench)
  input  logic       wr_ctx   ,
  input  logic       wr_acc   ,
  input  logic [7:0] wdata    ,
//---------------------------------------------------------------------------
//State (seen by the testbench) and outputs (to the isolation cells)
  output logic [7:0] ctx      ,
  output logic [7:0] acc      ,
  output logic [7:0] dout     ,
  output logic       dvalid
);
  // "posedge vdd_on" in both lists: a real async reset is LEVEL sensitive, so a flop that
  // powers up while reset is held low comes up IN reset. Verilog only wakes on edges, and
  // rst_n has no new edge then, so the supply's rising edge has to wake the block.

  //ctx_Logic : RETAINED register (restore beats reset)
  always @(posedge gclk or negedge rst_n or posedge restore or negedge vdd_on or posedge vdd_on) begin
         if(!vdd_on)   ctx <= 'x;          // supply gone: state lost
    else if(restore)   ctx <= shadow_q;    // shadow -> main flop
    else if(!rst_n)    ctx <= '0;
    else if(wr_ctx)    ctx <= wdata;
    else               ctx <= ctx;         // hold
  end

  //acc_Logic : NON-retained register
  always @(posedge gclk or negedge rst_n or negedge vdd_on or posedge vdd_on) begin
         if(!vdd_on)   acc <= 'x;          // supply gone: state lost
    else if(!rst_n)    acc <= '0;
    else if(wr_acc)    acc <= acc + wdata;
    else               acc <= acc;         // hold
  end

  // combinational, so they turn X the moment the supply drops
  assign dout   = vdd_on ? (ctx ^ acc) : 'x;
  assign dvalid = vdd_on ? 1'b1        : 1'bx;
endmodule


// ============================================================
// pmu_fsm : always-on power controller (the sequencer)
//   Control path : the FSM picks the next state and one _sel per control wire.
//   Datapath     : one register per control wire, changed only by its own _sel.
//   Each step changes ONE wire. The register applies it at the clock edge that
//   ends the step, so every control wire is a flop output (glitch-free).
// ============================================================
module pmu_fsm import pmu_pkg::*; (
//---------------------------------------------------------------------------
//System signals (always-on clock and chip reset)
  input  logic       clk           ,
  input  logic       rst_n         ,
//---------------------------------------------------------------------------
//Requests (from software / the rest of the chip)
  input  logic       pwr_down_req  ,
  input  logic       pwr_up_req    ,
//---------------------------------------------------------------------------
//Handshake from the power switches
  input  logic       sw_ack        ,   // 1 = domain supply is good
//---------------------------------------------------------------------------
//Controls to the switchable domain
  output logic       clk_en        ,   // -> icg_cell         : 1 = domain clock runs
  output logic       iso_en        ,   // -> iso_cell         : 1 = outputs clamped
  output logic       save          ,   // -> ret_shadow       : pulse = copy ctx into the shadow
  output logic       restore       ,   // -> pd_core          : pulse = copy the shadow into ctx
  output logic       dom_rst_n     ,   // -> pd_core          : 0 = domain held in reset
  output logic       sw_en         ,   // -> pwr_switch_chain : 1 = switches closed (power on)
//---------------------------------------------------------------------------
//Debug
  output pmu_state_e current_state
);
  pmu_state_e next_state;

  logic [1:0] clk_en_sel    ;
  logic [1:0] iso_en_sel    ;
  logic [1:0] save_sel      ;
  logic [1:0] restore_sel   ;
  logic [1:0] dom_rst_n_sel ;
  logic [1:0] sw_en_sel     ;
  logic [1:0] ret_valid_sel ;

  logic       clk_en_R      ;
  logic       iso_en_R      ;
  logic       save_R        ;
  logic       restore_R     ;
  logic       dom_rst_n_R   ;
  logic       sw_en_R       ;
  logic       ret_valid_R   ;   // 1 = the shadow holds a real saved ctx -> next power-up is a warm boot

  // -------------------- Control path ------------------------
  always @(posedge clk) begin
    if(!rst_n) begin                       // synchronous reset
      current_state <= S_SW_ON;            // cold boot: the domain starts OFF, so run the power-UP steps
    end else begin
      current_state <= next_state;
    end
  end

  always @(*) begin
    case (current_state)
      //-----RUNNING-----
      S_ON      : begin                    // domain works; wait for a power-down request
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    if      (pwr_down_req) next_state = S_CLK_OFF;
                    else                   next_state = S_ON;         // wait
                  end

      //-----POWER-DOWN-START-----
      S_CLK_OFF : begin                    // 1. stop the clock: the state must stand still before we save it
                    clk_en_sel     =   CLR;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    next_state     =   S_ISO_ON;
                  end
      S_ISO_ON  : begin                    // 2. clamp the outputs before they can go X
                    clk_en_sel     =   HOLD;
`ifdef BUG_NO_ISO
                    iso_en_sel     =   HOLD;        // BUG: isolation never turned on
`else
                    iso_en_sel     =   SET;
`endif
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    next_state     =   S_SAVE;
                  end
      S_SAVE    : begin                    // 3. copy ctx into the shadow (still powered, clock stopped)
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   SET;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   SET;         // remember: there is something to restore
                    next_state     =   S_RST_ON;
                  end
      S_RST_ON  : begin                    // 4. reset the domain, so it wakes up in a known state
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   CLR;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    next_state     =   S_SW_OFF;
                  end
      S_SW_OFF  : begin                    // 5. open the switches; wait until the supply is really gone
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   CLR;
                    ret_valid_sel  =   HOLD;
                    if      (!sw_ack)      next_state = S_OFF;        // supply really gone
                    else                   next_state = S_SW_OFF;     // wait
                  end
      //-----POWER-DOWN-OVER-----

      //-----OFF-----
      S_OFF     : begin                    // domain off; wait for a power-up request
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    if      (pwr_up_req)   next_state = S_SW_ON;
                    else                   next_state = S_OFF;        // wait
                  end

      //-----POWER-UP-START-----
      S_SW_ON   : begin                    // 1. close the switches; wait until the supply is good
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   SET;
                    ret_valid_sel  =   HOLD;
                    if      (!sw_ack)      next_state = S_SW_ON;      // wait for power good
`ifdef BUG_NO_RESTORE
                    else                   next_state = S_RST_OFF;    // BUG: restore skipped
`else
                    else if (ret_valid_R)  next_state = S_RESTORE;    // warm boot: something was saved
                    else                   next_state = S_RST_OFF;    // cold boot: nothing to restore
`endif
                  end
      S_RESTORE : begin                    // 2. copy the shadow back (supply good, clock still off)
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   SET;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
                    next_state     =   S_RST_OFF;
                  end
      S_RST_OFF : begin                    // 3. release reset: the logic is now in a known state
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   SET;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
`ifdef BUG_CLK_BEFORE_ISO_OFF
                    next_state     =   S_CLK_ON;    // BUG: clock restarts while still isolated
`else
                    next_state     =   S_ISO_OFF;
`endif
                  end
      S_ISO_OFF : begin                    // 4. release the clamps: the outputs are valid now
                    clk_en_sel     =   HOLD;
                    iso_en_sel     =   CLR;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
`ifdef BUG_CLK_BEFORE_ISO_OFF
                    next_state     =   S_ON;
`else
                    next_state     =   S_CLK_ON;
`endif
                  end
      S_CLK_ON  : begin                    // 5. restart the clock: everything is ready
                    clk_en_sel     =   SET;
                    iso_en_sel     =   HOLD;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   HOLD;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   HOLD;
`ifdef BUG_CLK_BEFORE_ISO_OFF
                    next_state     =   S_ISO_OFF;
`else
                    next_state     =   S_ON;
`endif
                  end
      //-----POWER-UP-OVER-----

      default   : begin                    // illegal state: make the domain safe and switch it off
                    clk_en_sel     =   CLR;
                    iso_en_sel     =   SET;
                    save_sel       =   CLR;
                    restore_sel    =   CLR;
                    dom_rst_n_sel  =   CLR;
                    sw_en_sel      =   HOLD;
                    ret_valid_sel  =   CLR;         // shadow can't be trusted: next power-up is a cold boot
                    next_state     =   S_SW_OFF;
                  end
    endcase
  end

  // -------------------- Datapath: one register per control wire ------------------------

  //Clock_Enable_Logic : 1 = domain clock runs
  always @(posedge clk) begin
    if(!rst_n)
      clk_en_R <= 1'b0;                                       // chip reset: domain clock stopped
    else begin
           if(clk_en_sel == CLR)     clk_en_R <= 1'b0;
      else if(clk_en_sel == SET)     clk_en_R <= 1'b1;
      else                           clk_en_R <= clk_en_R;    // HOLD
    end
  end
  assign clk_en = clk_en_R;

  //Isolation_Enable_Logic : 1 = domain outputs clamped
  always @(posedge clk) begin
    if(!rst_n)
      iso_en_R <= 1'b1;                                       // chip reset: CLAMPED (the domain starts unpowered)
    else begin
           if(iso_en_sel == CLR)     iso_en_R <= 1'b0;
      else if(iso_en_sel == SET)     iso_en_R <= 1'b1;
      else                           iso_en_R <= iso_en_R;    // HOLD
    end
  end
  assign iso_en = iso_en_R;

  //Save_Logic : one-cycle pulse (SET only in S_SAVE, CLR everywhere else)
  always @(posedge clk) begin
    if(!rst_n)
      save_R <= 1'b0;
    else begin
           if(save_sel == CLR)       save_R <= 1'b0;
      else if(save_sel == SET)       save_R <= 1'b1;
      else                           save_R <= save_R;        // HOLD
    end
  end
  assign save = save_R;

  //Restore_Logic : one-cycle pulse (SET only in S_RESTORE, CLR everywhere else)
  always @(posedge clk) begin
    if(!rst_n)
      restore_R <= 1'b0;
    else begin
           if(restore_sel == CLR)    restore_R <= 1'b0;
      else if(restore_sel == SET)    restore_R <= 1'b1;
      else                           restore_R <= restore_R;  // HOLD
    end
  end
  assign restore = restore_R;

  //Domain_Reset_Logic : 0 = domain held in reset
  always @(posedge clk) begin
    if(!rst_n)
      dom_rst_n_R <= 1'b0;                                    // chip reset: domain in reset
    else begin
           if(dom_rst_n_sel == CLR)  dom_rst_n_R <= 1'b0;
      else if(dom_rst_n_sel == SET)  dom_rst_n_R <= 1'b1;
      else                           dom_rst_n_R <= dom_rst_n_R;  // HOLD
    end
  end
  assign dom_rst_n = dom_rst_n_R;

  //Switch_Enable_Logic : 1 = power switches closed
  always @(posedge clk) begin
    if(!rst_n)
      sw_en_R <= 1'b0;                                        // chip reset: switches open (S_SW_ON closes them)
    else begin
           if(sw_en_sel == CLR)      sw_en_R <= 1'b0;
      else if(sw_en_sel == SET)      sw_en_R <= 1'b1;
      else                           sw_en_R <= sw_en_R;      // HOLD
    end
  end
  assign sw_en = sw_en_R;

  //Retention_Valid_Logic : 1 = a real ctx was saved (warm boot possible)
  always @(posedge clk) begin
    if(!rst_n)
      ret_valid_R <= 1'b0;                                    // chip reset: nothing saved yet
    else begin
           if(ret_valid_sel == CLR)  ret_valid_R <= 1'b0;
      else if(ret_valid_sel == SET)  ret_valid_R <= 1'b1;
      else                           ret_valid_R <= ret_valid_R;  // HOLD
    end
  end
endmodule


// ============================================================
// pg_top : ties it all together
// ============================================================
module pg_top import pmu_pkg::*; (
//---------------------------------------------------------------------------
//System signals (always-on)
  input  logic       clk          ,
  input  logic       rst_n        ,
//---------------------------------------------------------------------------
//Power requests
  input  logic       pwr_down_req ,
  input  logic       pwr_up_req   ,
//---------------------------------------------------------------------------
//Work into the domain
  input  logic       wr_ctx       ,
  input  logic       wr_acc       ,
  input  logic [7:0] wdata        ,
//---------------------------------------------------------------------------
//What the always-on world sees
  output logic [7:0] dout_iso     ,
  output logic       dvalid_iso   ,
  output pmu_state_e pmu_state
);
  logic       clk_en, iso_en, save, restore, dom_rst_n, sw_en;   // PMU -> helpers / domain
  logic       sw_ack, vdd_on, gclk;
  logic [7:0] ctx, acc, dout, shadow_q;
  logic       dvalid;

  /*  requests, sw_ack ----> pmu_fsm ----> clk_en, iso_en, save, restore, dom_rst_n, sw_en  */
  pmu_fsm u_pmu (.clk, .rst_n, .pwr_down_req, .pwr_up_req, .sw_ack,
                 .clk_en, .iso_en, .save, .restore, .dom_rst_n, .sw_en,
                 .current_state(pmu_state));

  /*  sw_en ----> pwr_switch_chain ----> vdd_on (domain supply), sw_ack (back to PMU)  */
  pwr_switch_chain #(.N_SEG(4)) u_sw (.clk, .rst_n, .sw_en, .vdd_on, .sw_ack);

  /*  clk_en ----> icg_cell ----> gclk (domain clock)  */
  icg_cell u_icg (.clk, .en(clk_en), .test_en(1'b0), .gclk);

  /*  save + ctx ----> ret_shadow ----> shadow_q (kept while the domain is off)  */
  ret_shadow #(.W(8)) u_ret (.save, .d_main(ctx), .q_shadow(shadow_q));

  /*  vdd_on, gclk, dom_rst_n, restore + shadow_q ----> pd_core ----> dout, dvalid  */
  pd_core u_core (.vdd_on, .gclk, .rst_n(dom_rst_n), .restore, .shadow_q,
                  .wr_ctx, .wr_acc, .wdata, .ctx, .acc, .dout, .dvalid);

  /*  dout, dvalid + iso_en ----> iso_cell x9 ----> dout_iso, dvalid_iso (always-on world)  */
  for (genvar i = 0; i < 8; i++) begin : g_iso
    iso_cell #(.CLAMP(1'b0)) u_iso (.in(dout[i]), .iso_en, .out(dout_iso[i]));
  end
  iso_cell #(.CLAMP(1'b0)) u_iso_v (.in(dvalid), .iso_en, .out(dvalid_iso));
endmodule
```

</details>

### testbench.sv

<details>
<summary>📄 testbench.sv (all of it)</summary>

```systemverilog
// testbench.sv : power-down / power-up with checks
// Recommended EDA Playground tool: Aldec Riviera-PRO or Synopsys VCS (SVA needed)
// Plusargs: +notrace  turns off the step-by-step trace
module tb;
  import pmu_pkg::*;

  //---------------------------------------------------------------------------
  //Clock, reset and DUT signals
  logic       clk          = 0;
  logic       rst_n        = 0;
  logic       pwr_down_req = 0;
  logic       pwr_up_req   = 0;
  logic       wr_ctx       = 0;
  logic       wr_acc       = 0;
  logic [7:0] wdata        = 0;
  logic [7:0] dout_iso;
  logic       dvalid_iso;
  pmu_state_e st;

  int         pass_cnt     = 0;    // checks that passed
  int         fail_cnt     = 0;    // failed checks + assertion failures

  always #5 clk = ~clk;

  pg_top dut (.clk, .rst_n, .pwr_down_req, .pwr_up_req, .wr_ctx, .wr_acc,
              .wdata, .dout_iso, .dvalid_iso, .pmu_state(st));

  /*----------------------------------------------------------------------------*/
  /*  Power-intent assertions (what UPF + a power-aware simulator check)        */
  /*----------------------------------------------------------------------------*/
  // A1: whenever the domain supply is off, isolation MUST be on
  a_iso_when_off      : assert property (@(posedge clk) disable iff (!rst_n)
                          !dut.vdd_on |-> dut.iso_en)
                        else begin fail_cnt++; $error("A1: domain off without isolation"); end

  // A2: isolation turns on only after the clock is already stopped
  a_iso_after_clk_off : assert property (@(posedge clk) disable iff (!rst_n)
                          $rose(dut.iso_en) |-> !dut.clk_en)
                        else begin fail_cnt++; $error("A2: isolation enabled with clock running"); end

  // A3: save / restore only with the clock stopped
  a_save_clk_off      : assert property (@(posedge clk) disable iff (!rst_n)
                          (dut.save || dut.restore) |-> !dut.clk_en)
                        else begin fail_cnt++; $error("A3: save/restore with clock running"); end

  // A4: restore only when the supply is good (ack received)
  a_restore_pwr_ok    : assert property (@(posedge clk) disable iff (!rst_n)
                          dut.restore |-> dut.sw_ack)
                        else begin fail_cnt++; $error("A4: restore before power good"); end

  // A5: isolation released only after reset is released, and before the clock restarts
  a_iso_release_order : assert property (@(posedge clk) disable iff (!rst_n)
                          $fell(dut.iso_en) |-> (dut.dom_rst_n && dut.vdd_on && !dut.clk_en))
                        else begin fail_cnt++; $error("A5: isolation released in wrong order"); end

  // A6: what the always-on world sees is NEVER X (after chip reset)
  a_no_x_out          : assert property (@(posedge clk) disable iff (!rst_n)
                          !$isunknown({dout_iso, dvalid_iso}))
                        else begin fail_cnt++; $error("A6: X leaked out of power domain"); end
  /*----------------------------------------------------------------------------*/

  /*----------------------------------------------------------------------------*/
  /*  Trace: one line each time a control wire (or the supply) changes          */
  /*  "S_ISO_ON -> iso_en=1" = the step that was active when the wire changed   */
  /*----------------------------------------------------------------------------*/
  bit         notrace;
  logic [6:0] wires_prev;
  pmu_state_e step;
  initial notrace = $test$plusargs("notrace");
  always @(posedge clk) begin
    step = st;                                   // the step that is ending at this edge
    #1;                                          // look after the flops have updated
    if (rst_n && !notrace &&
        {dut.clk_en, dut.iso_en, dut.save, dut.restore, dut.dom_rst_n, dut.sw_en, dut.vdd_on} !== wires_prev)
      $display("[%4t] %-9s -> clk_en=%b iso_en=%b save=%b restore=%b dom_rst_n=%b sw_en=%b | vdd_on=%b",
               $time, step.name(), dut.clk_en, dut.iso_en, dut.save, dut.restore,
               dut.dom_rst_n, dut.sw_en, dut.vdd_on);
    wires_prev = {dut.clk_en, dut.iso_en, dut.save, dut.restore, dut.dom_rst_n, dut.sw_en, dut.vdd_on};
  end

  /*----------------------------------------------------------------------------*/
  /*  Helpers                                                                   */
  /*----------------------------------------------------------------------------*/
  //----------------------------------------------------------
  // Write the retained register / add into the non-retained one
  //----------------------------------------------------------
  task automatic write_ctx(input logic [7:0] v);
    @(negedge clk); wr_ctx = 1; wdata = v;
    @(negedge clk); wr_ctx = 0;
  endtask
  task automatic add_acc(input logic [7:0] v);
    @(negedge clk); wr_acc = 1; wdata = v;
    @(negedge clk); wr_acc = 0;
  endtask

  //----------------------------------------------------------
  // Ask the PMU for a power-down / power-up and wait until it is done
  //----------------------------------------------------------
  task automatic power_down();
    $display("---- power-down request ----");
    @(negedge clk) pwr_down_req = 1;
    @(negedge clk) pwr_down_req = 0;
    wait (st == S_OFF);
    $display("[%4t] domain OFF   (ctx=%h acc=%h  dout_iso=%h valid=%b)",
             $time, dut.ctx, dut.acc, dout_iso, dvalid_iso);
  endtask
  task automatic power_up();
    $display("---- power-up request ----");
    @(negedge clk) pwr_up_req = 1;
    @(negedge clk) pwr_up_req = 0;
    wait (st == S_ON);
    @(negedge clk);
    $display("[%4t] domain ON    (ctx=%h acc=%h  dout_iso=%h valid=%b)",
             $time, dut.ctx, dut.acc, dout_iso, dvalid_iso);
  endtask

  //----------------------------------------------------------
  // Compare and count
  //----------------------------------------------------------
  task automatic check(input string what, input logic [7:0] got, exp);
    if (got !== exp) begin fail_cnt++; $error("%s: got %h exp %h", what, got, exp); end
    else begin pass_cnt++; $display("   PASS %-30s = %h", what, got); end
  endtask

  /*----------------------------------------------------------------------------*/
  /*  Test: cold boot -> work -> power-down -> power-up -> work -> 2nd cycle    */
  /*----------------------------------------------------------------------------*/
  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    repeat (2) @(negedge clk);
    rst_n = 1;
    $display("---- cold boot (chip reset) ----");
    wait (st == S_ON);                           // cold boot finished

    write_ctx(8'hA5);
    add_acc(8'h10); add_acc(8'h03);
    @(negedge clk);
    check("ctx before power-down", dut.ctx, 8'hA5);
    check("acc before power-down", dut.acc, 8'h13);

    power_down();
    check("dout_iso while OFF (clamp)", dout_iso, 8'h00);
    if (!$isunknown(dut.ctx)) begin
      fail_cnt++; $error("ctx should be corrupted (X) while off");
    end else begin
      pass_cnt++; $display("   PASS ctx is X while OFF (state lost)");
    end

    repeat (5) @(negedge clk);
    power_up();
    check("ctx after power-up (retained)", dut.ctx, 8'hA5);
    check("acc after power-up (reset)",    dut.acc, 8'h00);

    add_acc(8'h01);                              // the domain works again
    @(negedge clk);
    check("dout after resume", dout_iso, 8'hA5 ^ 8'h01);

    write_ctx(8'h3C);                            // second cycle, back to back
    power_down(); power_up();
    check("ctx after 2nd cycle", dut.ctx, 8'h3C);

    repeat (3) @(negedge clk);                   // let the assertions sample the last edges
    $display("==============================================");
    $display(" checks passed = %0d   failures = %0d", pass_cnt, fail_cnt);
    if (fail_cnt == 0) $display(" TEST PASSED");
    else               $display(" TEST FAILED");
    $display("==============================================");
    $finish;
  end

  initial begin #20000; $fatal(1, "timeout"); end
endmodule
```

</details>
