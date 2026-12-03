# Maharshi's Coding Style Guide

> **For any AI model or collaborator writing code for me: read this file first and follow it.**
> Don't bring in another style (Google, LLVM, lowRISC, UVM-cookbook-strict, Allman/K&R wars, etc.) unless a rule here doesn't cover the case or a tool/spec requires it. If something isn't covered, follow the closest example in this file.

This guide was built by reading my own projects:

| Area | Source repo | What it showed |
|---|---|---|
| SV / UVM testbench | [`LC3-Decode-UVM-TB`](https://github.com/MaharshiOzaOG/LC3-Decode-UVM-TB) | env / agent / predictor / scoreboard / coverage / BFM style |
| SV / UVM (practice) | my Q067–Q076 solutions (`Interview-Practice`, `revision/05b`) | pipelined driver, OOO scoreboards, fork/join, comments |
| Verilog RTL | [`Floating-Point-Matrix-Multiplier`](https://github.com/MaharshiOzaOG/Floating-Point-Matrix-Multiplier) | FSM + datapath split, `_sel` controlled registers |
| Verilog RTL | [`High-Performance-Transformer…Self-Attention`](https://github.com/MaharshiOzaOG/High-Performance-Transformer-Neural-Network-with-Pipelined-Self-Attention-Computation) | same style at scale (Q/K/V/S/Z phases, scratchpad) |
| C++ | [`Cache-Design-and-Memory-Hierarchy-Simulator`](https://github.com/MaharshiOzaOG/Cache-Design-and-Memory-Hierarchy-Simulator) | class design, enums, LRU, stream-buffer prefetch |
| C++ | [`smp-cache-coherence-sim`](https://github.com/MaharshiOzaOG/smp-cache-coherence-sim) | protocol state machines, CLI, stats |
| C++ | ECE 563 Project 3 OOO superscalar simulator (team project) | per-stage functions, ROB/IQ structures |
| Interview-practice files | `Interview-Practice` → `cpp/`, `sv/refmodel/` (written together) | self-contained problem format |
| Concepts | `Interview-Practice` → `revision/` 01 → 08 | topics I know; how I like things explained |

Each rule is tagged:
- ✅ **DO** — my style; always follow it.
- ⛔ **DON'T** — something that shows up in my old code but I don't want repeated.


<br>

---

## 0. How I think about code (the mental model)

Read this before the language sections. These habits apply everywhere.

1. **Show the data flow in comments.** I draw the path in ASCII (`monitor ----> agent ----> predictor`) right above the line that makes the connection.
2. **Model first, then compare.** Testbench = reference model (pure function, separate package) + scoreboard that compares. Simulators = a structure per hardware block.
3. **Control and data are separate.** In RTL: one FSM decides *what* happens (`*_sel` signals), and each datapath register decides *how* it changes based on its own `_sel`. In C++: one function per pipeline stage or per protocol action.
4. **Count everything, report at the end.** Matches, mismatches, hits, misses, writebacks, flushes: counters in the class, printed in a summary block at the end.
5. **Make it traceable.** A `uvm_info` / `cout` after each build/connect step and for every predicted/observed transaction, at a verbosity that can be turned off.
6. **Explain the WHY in the comment, not the what.** E.g. "`analysis_export` is already implemented in `uvm_subscriber`", "function is 0-time, so fork…join_none here".
7. **Name things after the hardware/spec terms.** `ROB`, `IQ`, `RMT`, `ARF`, `E_control`, `W_control`, `BusRdX`, `HEAD_sb`, `tag/index/blockOffset`. Don't rename spec signals into "nicer" words.
8. **Line things up in columns.** Declarations, assignments, port lists and `case` arms are aligned so the reader scans down a column.


<br>

---

## 1. SystemVerilog / UVM

### 1.1 Files and packages

| ✅ DO | Example |
|---|---|
| One class per file, file named after the class | `decode_in_driver.sv`, `decode_scoreboard.svh` |
| Interface package per agent, env package per environment, separate **prediction package** for reference models | `decode_in_pkg`, `decode_env_pkg`, `lc3_prediction_pkg` |
| Reference models are **package functions**, not classes | `lc3_prediction_pkg::decode_model(...)` |
| Driver/monitor talk to the pins through a **BFM interface** (`*_driver_bfm`, `*_monitor_bfm`) | the class calls `configuration.monitor_out_bfm.monitor(...)` |
| `hdl_top` (DUT + interfaces + `config_db::set`) and `hvl_top` (`run_test()`) are separate | |

### 1.2 Naming

| Thing | ✅ Style | Examples |
|---|---|---|
| Classes | `snake_case`, `<block>_<role>` | `decode_in_agent`, `decode_predictor`, `decode_out_coverage` |
| Component handles in env | **short prefix** of the block + role | `de_in_agnt`, `de_out_agnt`, `de_predictor`, `de_scoreboard` |
| Analysis ports | say **where it goes** | `pred_2_sb_ap`, `decodeIn_to_pred_ap`, `decodeOut_to_SB_ap` |
| Analysis imps | say **where it comes from** | `expected_frm_pred`, `actual_frm_dut` |
| imp suffix macro | `_<role>_ae` | `` `uvm_analysis_imp_decl(_expected_ae) `` → `write_expected_ae()` |
| Spec/DUT signals | keep the **DUT's exact names and case** | `Instr_dout`, `npc_in`, `E_control`, `W_control`, `Mem_control` |
| BFM local copies | `<signal>_bfm` | `Instr_dout_bfm`, `clock_bfm` |
| Counters | `<what>_count` | `match_count`, `miss_match_count`, `trans_count`, `compare_count` |
| Queues | `<what>_Queue` / `_q` | `expected_frm_pred_Queue`, `expected_q` |
| Per-ID tables | `outstanding[id]`, `expected_q[id]` | associative array keyed by ID |
| Constraints | `UPPER_CASE_C` or `c_<meaning>` | `VALID_INST_C`, `c_legal_not`, `c_weighted_instructions` |
| Enums | `<thing>_t` with spec mnemonics | `instruction_t { ADD = 4'b0001, … }` |
| Report IDs | `UPPER_CASE` with `_` | `"SB_DUP_ID"`, `"SB_ROUTE_MISMATCH"`, `"PRED_OUT"`, `"MONITOR_OUT"` |
| Object names in `create` | include the index | `$sformatf("req_%0d", i)`, `$sformatf("rsp_%0d", rsp_id)` |

### 1.3 Section comments

✅ Use banner blocks to split a class into sections, and an ASCII path above every connection:

```systemverilog
/*----------------------------------------------------------------------------*/
/*  Expected from Predictor                                                   */
/*----------------------------------------------------------------------------*/
virtual function void write_expected_ae(decode_out_transaction trans);
```

```systemverilog
/*----------------------------------------------------------------------------*/
/*  decode_in_monitor---->decode_in_agent------>decode_predictor              */
/*----------------------------------------------------------------------------*/
de_in_agnt.monitor.decodeIn_to_pred_ap.connect(de_predictor.analysis_export);   // analysis_export is already implemented in uvm_subscriber
`uvm_info(get_name(), "decode_in_monitor---->decode_in_agent------>decode_predictor", UVM_LOW)
```

✅ For longer tasks (drivers, pipelined code), use `//====` for the class title and `//----` with a one-line purpose comment above each task:

```systemverilog
//============================================================
// PIPELINED DRIVER
//============================================================
class pipelined_driver extends uvm_driver #(my_transaction);

  //----------------------------------------------------------
  // Receive requests from sequence and drive them to DUT
  //----------------------------------------------------------
  task drive_requests();
```

### 1.4 Components — how I build each one

**Environment**
- ✅ `create` with **named arguments**: `decode_in_agent::type_id::create(.name("de_in_agnt"), .parent(this));`
- ✅ `uvm_info(get_name(), "<class>::new()", UVM_LOW)` after each create.
- ✅ Always call `super.build_phase(phase)` / `super.connect_phase(phase)` first.

**Predictor** — a `uvm_subscriber #(in_txn)` that calls the package model and writes to the scoreboard:

```systemverilog
class decode_predictor extends uvm_subscriber #(decode_in_transaction);
    `uvm_component_utils(decode_predictor)

    uvm_analysis_port #(decode_out_transaction) pred_2_sb_ap;
    decode_out_transaction                      decode_out_trans;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        pred_2_sb_ap = new("pred_2_sb_ap", this);
    endfunction

    virtual function void write(decode_in_transaction t);   // argument name must match the base class (UVM-1.1d)
        decode_out_trans = new("decode_out_trans");
        void'(lc3_prediction_pkg::decode_model(t.Instr_dout, t.npc_in,
                                               decode_out_trans.IR,
                                               decode_out_trans.npc_out,
                                               decode_out_trans.E_control,
                                               decode_out_trans.W_control,
                                               decode_out_trans.Mem_control));
        `uvm_info("PRED_OUT", decode_out_trans.convert2string(), UVM_LOW)
        pred_2_sb_ap.write(decode_out_trans);
    endfunction
endclass
```

**Scoreboard** — my standard shape:

| Part | ✅ What I always include |
|---|---|
| Inputs | `` `uvm_analysis_imp_decl(_expected_ae) `` / `(_actual_ae)` declared **right above** the imp, with a comment saying what the macro creates |
| Storage | in-order: queue of expected. Out-of-order: `expected_q[id]` (or `[id][$]` when an ID can repeat) |
| Compare | in `write_actual_*`: empty queue → `uvm_warning`; `trans.compare(exp)` → `match_count++` / `uvm_error` + `miss_match_count++` |
| End of test | `phase_ready_to_end` raises an objection and forks a drain task (`fork … join_none`, because the callback is a 0-time function) |
| Leftovers | `check_phase`: queue not empty → `uvm_error`; nothing received → `uvm_error("ACTIVITY_CHECK", …)` |
| Summary | `report_phase` prints every counter at `UVM_NONE` |
| Extras for OOO / routers | `uvm_error` for **duplicate ID**, **extra output**, **missing output**, **route mismatch**, each with its own ID; clone the input before storing |

**Monitor**
- ✅ Create the transaction **inside** the `forever` loop (new object each time).
- ✅ Separate ports for coverage and scoreboard; create the coverage port only when `configuration.is_coverage == 1`.
- ✅ Set `start_time` / `end_time` and call `add_to_wave()` so transactions show in the waveform.

**Coverage** — `uvm_subscriber`, covergroup built in `new()`, `write()` stores the transaction and calls `sample()`. **Named bins per spec value** + `ignore_bins` (or `illegal_bins` when it must fail):

```systemverilog
opcode_cp : coverpoint current_trans.IR[15:12] {
    bins BR  = {4'b0000};
    bins ADD = {4'b0001};
    // ...
    ignore_bins unused_ops = {4'b0100, 4'b1000, 4'b1101, 4'b1111};
}
```

**Transaction**
- ✅ `rand` fields in aligned columns; an enum for opcodes using the spec mnemonics.
- ✅ Tie the opcode field to the enum with a constraint: `Instr_dout[15:12] == instr;`.
- ✅ `dist` with one value per line and a comment naming it.
- ✅ `convert2string()` in `name: 0x%x` format, enum printed with `.name()`.

**Driver**
- ✅ Simple: `get_next_item` → drive through BFM/`vif` → `item_done`.
- ✅ Response path: `rsp.set_id_info(req)` then `item_done(rsp)` (or `put_response` later).
- ✅ Pipelined: `run_phase` = `fork drive_requests(); collect_responses(); join`, with `outstanding[id]` holding a **copy** of each request until its response arrives.

**Test**
- ✅ Build the env config, call `initialize(...)`, create the env, get the `vif` with a `uvm_fatal` if missing.
- ✅ `run_phase`: raise objection → `wait(vif.reset == 1'b0)` → start the sequence → drop objection.

### 1.5 Formatting

| ✅ DO | ⛔ DON'T |
|---|---|
| Align types, names and `;` in declaration blocks | ragged declarations |
| Align `<=` and `=` in BFM/RTL assignment groups | |
| `virtual function` / `virtual task` for all phase methods and overridables | |
| `endfunction: name`, `endclass: name` labels on longer classes | |
| A short "why" comment at the end of a non-obvious line | long commented-out blocks of old code (delete them; git has history) |
| `// TODO:` for known follow-ups | `//TODO:: use this` with no detail |


### 1.6 Interview-practice SV/UVM problems (the `sv/` folder in this repo — written together)

Use this layout for **new practice problems / small reference-model exercises**. Use §1.1–1.5 for full UVMF-style project benches.

| ✅ DO | Example |
|---|---|
| One folder per problem: `problem.md` + `solution/` (+ `answers.md` for the theory part) | `sv/refmodel/A_coding_to_expect/A1_polymorphic_predictor/` |
| Every file and class starts with a short **problem prefix** | `pe_pkg.sv`, `pe_pkt.sv`, `pe_ref_models.sv`, `pe_scoreboard.sv` |
| First line of every file: `// <file> : <one-line role>` | `// pe_scoreboard.sv : knows only the BASE handle; the factory decides the real model` |
| A package file that only `include`s the rest in dependency order | `pe_pkg.sv` |
| 2-space indent, `function` / `endfunction` without labels in short files | |
| Imps `in_imp` / `out_imp` from `` `uvm_analysis_imp_decl(_in) `` / `(_out)`, created in `build_phase` | |
| Storage and counters: `exp_q[$]`, `pass_cnt`, `fail_cnt` | |
| Mismatch message on separate lines: `"MISMATCH\n exp: %s\n act: %s"` | |
| `check_phase` reports leftovers; `report_phase` prints `PASS=… FAIL=…` at `UVM_NONE` | |
| Reference model behind a **base-class handle** created by the factory, so a test can override it | `ref_m = pe_ref_pass::type_id::create("ref_m");` |

```systemverilog
// pe_scoreboard.sv : knows only the BASE handle; the factory decides the real model
`uvm_analysis_imp_decl(_in)
`uvm_analysis_imp_decl(_out)

class pe_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(pe_scoreboard)

  uvm_analysis_imp_in  #(pe_pkt, pe_scoreboard) in_imp;
  uvm_analysis_imp_out #(pe_pkt, pe_scoreboard) out_imp;

  pe_ref_base ref_m;      // base handle -> polymorphic predict()
  pe_pkt      exp_q[$];
  int         pass_cnt;
  int         fail_cnt;

  function void write_in(pe_pkt t);
    ref_m.predict(t, exp_q);          // may push 1..N items
  endfunction

  function void write_out(pe_pkt t);
    pe_pkt exp;
    if (exp_q.size() == 0) begin
      `uvm_error("SB", $sformatf("Unexpected output %s", t.convert2string()))
      return;
    end
    exp = exp_q.pop_front();
    if (exp.compare(t)) pass_cnt++;
    else begin
      fail_cnt++;
      `uvm_error("SB", $sformatf("MISMATCH\n exp: %s\n act: %s", exp.convert2string(), t.convert2string()))
    end
  endfunction
endclass
```

<br>

---

## 2. Verilog / SystemVerilog RTL

### 2.1 Module header
✅ Group ports by interface with a `//----` divider and a title comment; `input wire` / `output wire`, widths from `` `define `` ranges in `common.vh`, trailing commas aligned in one column:

```verilog
module MyDesign(
//---------------------------------------------------------------------------
//System signals
  input wire reset_n                      ,
  input wire clk                          ,

//---------------------------------------------------------------------------
//Control signals
  input  wire dut_valid                   ,
  output wire dut_ready                   ,

//input SRAM interface
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_input_read_address  ,
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_input_read_data
);
```

| ✅ Naming rule | Example |
|---|---|
| Interface signals: `<source>__<dest>__<block>_<signal>` (double underscore between ends) | `dut__tb__sram_result_write_address` |
| Register behind an output: same name + `_R`, then `assign out = out_R;` | `dut__tb__sram_result_write_address_R` |
| Control selects: `<target>_sel` | `read_A_addr_sel`, `write_C_data_sel`, `A_row_count_sel` |
| Counters: `<matrix>_<row/col>_count` | `A_row_count`, `B_col_count` |
| Sizes read from SRAM: `SRAM_<M>_<ROW/COL>_size` | `SRAM_A_COL_size` |
| FSM: `current_state`, `next_state`; states `IDLE`, `S0…Sn`, `S<n>_str` for the steady/loop version, `_<phase>` suffix per phase | `S8_str_K`, `S10_V` |

### 2.2 Control path (FSM)

✅ Two always blocks:

```verilog
// -------------------- Control path ------------------------
always @(posedge clk) begin
  if(!reset_n) begin // Synchronous reset
    current_state <= IDLE;
  end else begin
    current_state <= next_state;
  end
end

always @(*) begin
  case (current_state)
    S8 : begin
            A_row_count_sel     =   2'b10;
            read_A_addr_sel     =   2'b01;
            write_C_enable_sel  =   2'b00;
            set_dut_ready       =   1'b0;
            next_state          =   S9;
         end
    // ...
  endcase
end
```

| ✅ DO | Why |
|---|---|
| **Every state assigns every `_sel` signal**, aligned in a column | no latches; each state reads like a row of a control table |
| A comment on each state parameter saying what happens there (e.g. "sending addr_0 to SRAM, data arrives next cycle") | SRAM latency is the hard part; write it down |
| Synchronous, active-low reset `if(!reset_n)` | course/tool standard I use everywhere |
| Big designs: phase banners `//-----Q-START-----` … `//-----Q-OVER-----` | 3,800-line FSMs stay navigable |

### 2.3 Datapath

✅ **One `always @(posedge clk)` per register**, titled with a comment, driven by its own `_sel` code. My select encoding:

| `_sel` | Meaning |
|---|---|
| `00` | clear / load start value |
| `01` | load new value / increment |
| `10` | hold |
| `11` | special (rewind address, load from another source) |

```verilog
//C_Write_Address_Logic
always @(posedge clk) begin
  if(!reset_n)
    dut__tb__sram_result_write_address_R <= 0;
  else begin
         if(write_C_addr_sel == 2'b00)   dut__tb__sram_result_write_address_R <= 0;
    else if(write_C_addr_sel == 2'b01)   dut__tb__sram_result_write_address_R <= dut__tb__sram_result_write_address_R + `SRAM_ADDR_WIDTH'b1;
    else                                 dut__tb__sram_result_write_address_R <= dut__tb__sram_result_write_address_R;   // 10: hold
  end
end
assign dut__tb__sram_result_write_address = dut__tb__sram_result_write_address_R;
```

| ✅ DO | ⛔ DON'T |
|---|---|
| `if / else if` chain with the conditions aligned, **ending in `else` (hold)** | chains with no final `else` |
| `<=` in clocked blocks, `=` in `always @(*)` | mixing them |
| Wrap DesignWare IP in a small `*_inst` module at the bottom of the file | instantiating DW parts directly all over |
| Debug-only helpers between `// synopsys translate_off` / `translate_on` (e.g. `$bitstoshortreal` to see a float) | debug code that reaches synthesis |
| `case` with a `default` for the FSM | `casex` on the state (no `x` in a state) |
| Reset values `0` | resetting to `'bx` (my old "can I put unknown here" question: no, use 0) |


<br>

---

## 3. C++ (architecture simulators)

### 3.1 Structure

| ✅ DO | Example |
|---|---|
| A params struct filled from `argv`, typedef'd with `_t` | `cache_params_t`, `proc_params` |
| One class per hardware block | `Cache_c`, `Cache`, `cacheLine`, `issueQueue`, `reorderBuffer` |
| Nested `struct`s for entries, with a **default constructor that initialises every field** (initializer list) | `CacheBlock(): dirty_s(CLEAN), LRU(0), Valid_s(NOT_VALID), TAG(0) {}` |
| `enum` for every state, plus a `*ToString()` helper for printing | `CacheBlockDirty {CLEAN, DIRTY}`, `cacheBlockDirtyToString()`; `INVALID, Shared, Modified, Exclusive, Owner` |
| `-1` means "empty / not present" in table fields, with a comment saying so | `dst = -1;  // -1: no destination` |
| 2-D storage indexed `[set][way]` | `cacheMatrix[L1_index][i]` |
| One function per pipeline stage, called **in reverse order** each cycle inside `do { … } while (Advance_cycle());` | `Retire(); Writeback(); Execute(); Issue(); Dispatch(); RegRead(); Rename(); Decode(); Fetch();` |
| One function per protocol action | `MESI_Processor_Access()`, `MESI_Bus_Snoop()`, `MOESI_…` |
| Flags whose name states the encoding | `bool read1_write0` |
| Latency / config constants as named members or `#define`s | `memory_latency = 100`, `flush_transfer = 15`, `Latency_type_2 5` |

### 3.2 Naming

| Thing | ✅ Style |
|---|---|
| Classes | `PascalCase` + `_c` for my own (`Cache_c`), or the course skeleton's name when extending one |
| Hardware structures | the textbook acronym in CAPS: `ROB`, `IQ`, `RMT`, `ARF`, `LRU`, `TAG` |
| Functions | verb first: `checkCacheSet`, `PerformMissLogic`, `updateStreamBuffer`, `LRU_update_C` |
| Counters | `<Level>_<Event>` : `L1_Read_HITT`, `readMisses`, `writeBacks`, `mem_trans`, `c_to_c_trans` |
| Stream-buffer / prefetch fields | `_sb` suffix: `HEAD_sb`, `LRU_sb`, `Valid_s_sb` |

### 3.3 Algorithms I reuse

- **LRU by counters:** 0 = most recent. On access to way `i`: every way with a smaller counter is incremented, then way `i` is set to 0. Victim = largest counter.
- **Address split:** `blockOffset = log2(BLOCKSIZE)`, `index = log2(sets)`, tag = the rest; compute once in a `parsingCacheParams()` function and store in members.
- **Coherence:** the requester first checks if any *other* cache has the line (`copy`), updates its own state, then calls `*_Bus_Snoop` on every other cache.

### 3.4 CLI and output

✅ `--flag value` parsing with a full **usage message** when something's missing. Print a configuration banner first, then results:

```cpp
cout << "===== 506 SMP Simulator configuration =====" << endl;
cout << "L1_SIZE:           " << size << endl;
```
```cpp
cout << "# === Simulation Results ========" << endl;
cout << "# Instructions Per Cycle (IPC) = " << fixed << setprecision(2) << ipc << endl;
```

| ✅ DO | ⛔ DON'T |
|---|---|
| Specific headers (`<vector>`, `<cmath>`, `<iostream>`, `<iomanip>`) | `#include <bits/stdc++.h>` in new code |
| Fixed-width types for addresses (`uint32_t`) | mixing `int32_t` / `ulong` for the same address |
| Debug prints behind a `DEBUG` flag | piles of commented-out `printf` / `cout` |
| Delete dead code | `#if 0` blocks and commented-out old functions left in the file |
| Matching `new[]` / `delete[]`, or use `std::vector` | `delete` on an array |


### 3.5 Interview-practice C++ files (the `cpp/` folder in this repo — written together)

Use this format for any **new standalone / interview / model** C++ file. Use §3.1–3.4 when extending an existing simulator.

| ✅ DO | Example |
|---|---|
| One self-contained problem per file, in a numbered topic folder | `cpp/06_verification_modeling/04_ooo_scoreboard_axi_id.cpp` |
| Header block: `folder / Qnn : Title   Difficulty: X`, a `---` rule, the problem, the API, error classes, and a **`HW link:`** line | see below |
| Only the std headers you use; always `std::` (no `using namespace std`) | `<cstdint>`, `<deque>`, `<unordered_map>` |
| A tiny test harness: `static int fails` + `CHECK(c)` macro | prints `FAIL line N: <expr>` |
| `// ===== SOLUTION =====` and `// ===== TESTS =====` banners | |
| `main()` runs the tests and prints `All tests passed` | |
| C++17; private members end in `_`; public counters; `report()` returns `bool` | `q_`, `matched`, `order_err`, `report()` |
| Short end-of-line comments that say why | `// did it jump the queue?` |
| Must build with `g++ -std=c++17 file.cpp` | |

```cpp
/*
 * 06_verification_modeling / Q04 : Out-of-order scoreboard by AXI ID   Difficulty: Hard
 * ---------------------------------------------------------------------------
 * AXI rule: responses with the SAME ID return in order; DIFFERENT IDs may not.
 *   add_expected(Resp)  -> queued per ID (unordered_map<int, deque<Resp>>)
 *   add_actual(Resp)    -> compare with the head of THAT ID's queue
 * Errors: UNEXPECTED / ORDER / DATA / MISSING
 *
 * HW link: the scoreboard for an AXI interconnect with multiple outstanding IDs.
 */
#include <cstdio>
#include <deque>
#include <unordered_map>

static int fails = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL line %d: %s\n", __LINE__, #c); fails++; } } while (0)

// ======================= SOLUTION =======================
class OooScoreboard {
    std::unordered_map<int, std::deque<Resp>> q_;
public:
    int matched = 0, unexpected = 0, order_err = 0, data_err = 0, missing = 0;
    void add_expected(const Resp& r) { q_[r.id].push_back(r); }
    // ...
    bool report();
};

// ======================= TESTS ==========================
int main() {
    // ...
    if (fails == 0) std::printf("All tests passed\n");
    return fails;
}
```

<br>

---

## 4. Python helper scripts

Input generators, sweeps, plots (`scripts/input_gen*.py`, `comp_arch/ppa/sweep.py`):
- ✅ Paths and the simulator command as constants at the top (`D = r"M:\…"`, `SIM = …`).
- ✅ Write results to CSV first, then a separate script reads the CSV and plots.


<br>

---

## 5. Explanations, notes and docs

When writing notes or explaining code to me (this is how the `revision/` notes are built):

- ✅ Markdown, short sections, **tables** for comparisons, **ASCII box diagrams** for flows, timelines and memory.
- ✅ Every code block tagged (` ```systemverilog `, ` ```verilog `, ` ```cpp `).
- ✅ ❌ bad / ✅ good code side by side (red/green alert boxes on GitHub), and say **why** the fix works.
- ✅ Practice questions with the answer hidden in `<details>`.
- ✅ Clickable table of contents at the top.
- ✅ Blank lines and `---` between blocks; never cram code together.

**Topics already covered in `revision/`** (assume I know them; link back instead of re-explaining):
01 OOP / inheritance / polymorphism / `$cast` · 01b 30 polymorphism cases with memory diagrams · 02 TLM FIFO put/get/peek · 03 constraint randomization · 04 SVA · 05 driver / monitor / scoreboard (AXI) · 05b Q067–Q076 · 06 sequences, virtual sequencer, `p_sequencer`, factory · 07 scheduling and fork/join · 07b fork-in-loop cases · 08 blocking vs nonblocking and event regions.


<br>

---

## 6. Checklist before handing me code

- [ ] Names follow §1.2 / §2.1 / §3.2 (spec signal names unchanged).
- [ ] Declarations and assignments aligned in columns.
- [ ] Section banners and an ASCII path above every connection.
- [ ] Every FSM state assigns every control signal; every datapath chain ends in a hold `else`.
- [ ] Counters + an end-of-run summary (`report_phase` / results banner).
- [ ] Scoreboards check leftovers at the end and can't hang (drain with timeout).
- [ ] Trace messages at a verbosity that can be turned off.
- [ ] Comments say *why*; no commented-out dead code, no `#if 0`, no `'bx` resets.
- [ ] Nothing from another style guide that this file doesn't ask for.
