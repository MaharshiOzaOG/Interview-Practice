# Coding Style — SystemVerilog / UVM

> **For any AI model or collaborator: follow this file when writing SystemVerilog testbench or UVM code for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| `LC3-Decode-UVM-TB` | env / agent / predictor / scoreboard / coverage / BFM |
| my Q067–Q076 solutions | pipelined driver, OOO scoreboards, fork/join |
| `sv/refmodel/` (written together) | practice-problem layout |

✅ **DO** = my style, always follow. ⛔ **DON'T** = appears in my old code but must not be repeated.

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

## Checklist before handing me code

- [ ] Names follow the SV/UVM naming table (spec signal names unchanged).
- [ ] Declarations aligned in columns; banners and an ASCII path above every `connect`.
- [ ] Scoreboard: counters, `report_phase` summary, leftover check in `check_phase`, drain with timeout (can't hang).
- [ ] Trace `uvm_info` at a verbosity that can be turned off.
- [ ] Comments say *why*; no commented-out dead code.

