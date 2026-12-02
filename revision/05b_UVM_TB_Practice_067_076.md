# 05b · UVM TB practice: Q067 – Q076 (scoreboards, monitors, drivers, responses)

> Source: your solutions to practice set 067–076, reviewed and cleaned.
> Each question has: **the problem → key concepts → your code (cleaned) → review notes (⚠ Fix) → variations.**
> Companion: [05 · Driver / Monitor / Scoreboard](05_UVM_TB_Driver_Monitor_Scoreboard.md), [02 · TLM FIFO](02_TLM_FIFO_Put_Get_Peek.md), [07 · fork/join](07_SV_Scheduling_ForkJoin.md).

[← Index](README.md)

**Jump to:** [Part A · Concepts](#part-a) · [Part B · Questions](#part-b) · [Part C · AXI out-of-order](#part-c) · [Part D · Quick answers](#part-d)

<br>

| # | Question | Level | Main idea |
|---|---|---|---|
| [067](#q067) | [Out-of-order scoreboard](#q067) | Hard | associative array keyed by ID, two `write_*` functions |
| [068](#q068) | [OOO router scoreboard](#q068) | Hard | 2 in → 2 out, predict output port, extra / missing checks |
| [069](#q069) | [Framing monitor ABCD → CAFE](#q069) | Hard | HUNT / SYNC state machine on a byte stream |
| [070](#q070) | [Split-beat driver](#q070) | Med | one 64-bit item → two 32-bit beats, `item_done` after both |
| [071](#q071) | [Split-beat monitor reassembly](#q071) | Hard | address + N data beats → one burst item |
| [072](#q072) | [Functional coverage subscriber](#q072) | Med | `uvm_subscriber`, `write()`, covergroup `sample()` |
| [073](#q072) | [Coverage placement in env](#q072) | Med | `analysis_port.connect(subscriber.analysis_export)` |
| [074](#q074) | [Analysis FIFO scoreboard](#q074) | Hard | `uvm_tlm_analysis_fifo` + `run_phase` + blocking `get()` |
| [075](#q075) | [Driver response path](#q075) | Med | `set_id_info`, `item_done(rsp)`, `get_response` |
| [076](#q076) | [Protocol assertion monitor](#q076) | Hard | valid-hold / data-stable checks, tasks vs SVA |
| [⭐](#boss) | [Pipelined driver + sequence](#boss) | Boss | `put_response`, out-of-order responses, fork/join in both |

<br>

---

<a id="part-a"></a>

## Part A · Concepts you must explain before any of the questions

<br>

### A1. Who calls whom: port, export, imp

```
  MONITOR                                         SCOREBOARD / SUBSCRIBER
 ┌────────────────────┐                          ┌──────────────────────────────┐
 │ uvm_analysis_port  │ ── ap.write(t) ───────►  │ uvm_analysis_imp  → write(t) │  function, 0 time
 │      ap            │                          └──────────────────────────────┘
 └────────────────────┘
                         ─── OR ───
 ┌────────────────────┐                          ┌──────────────────────────────┐
 │ uvm_analysis_port  │ ── ap.write(t) ───────►  │ analysis_fifo (unbounded)    │
 └────────────────────┘                          │        │ get(t)  (task, blocks)│
                                                 │        ▼                      │
                                                 │  run_phase forever loop       │
                                                 └──────────────────────────────┘
```

<br>

| Term | Meaning | Who implements the code? |
|---|---|---|
| **port** | "I call this method" (the initiator) | nobody – it forwards |
| **export** | "pass-through" inside a hierarchy | nobody – it forwards |
| **imp** | the **end point** – the method actually runs here | **your class** (`write`, `put`, `get` …) |

> Rule: **every connection chain must end in an imp.** An analysis FIFO already contains an imp, so you don't write one.

<br>

### A2. Two ways to receive transactions in a scoreboard ⭐

<br>

#### Way 1 — `uvm_analysis_imp` + `write()` function (no FIFO)

```systemverilog
`uvm_analysis_imp_decl(_exp)            // creates class uvm_analysis_imp_exp
`uvm_analysis_imp_decl(_act)            // creates class uvm_analysis_imp_act

class sb extends uvm_scoreboard;
  uvm_analysis_imp_exp #(my_txn, sb) exp_imp;
  uvm_analysis_imp_act #(my_txn, sb) act_imp;

  function void write_exp(my_txn t);    // called by the monitor, ZERO time
    // store or compare – NO @, #, wait, get() allowed
  endfunction

  function void write_act(my_txn t);
    // compare here
  endfunction
endclass
```

<br>

#### Way 2 — `uvm_tlm_analysis_fifo` + `run_phase` task

```systemverilog
class sb extends uvm_scoreboard;
  uvm_tlm_analysis_fifo #(my_txn) exp_fifo, act_fifo;

  task run_phase(uvm_phase phase);
    forever begin
      exp_fifo.get(e);                   // blocks until an item exists
      act_fifo.get(a);
      compare(e, a);
    end
  endtask
endclass
// env:  mon.ap.connect(sb.exp_fifo.analysis_export);
```

<br>

| Question | `imp` + `write()` | analysis FIFO + `run_phase` |
|---|---|---|
| Need a `write` method? | **Yes** – one per input (`_decl` suffix if more than one) | **No** – FIFO has it built in |
| Need a `run_phase`? | No | **Yes** – a `forever` loop calling `get()` |
| Function or task? | `write` is a **function** → no waiting | `get` is a **task** → can wait |
| Good for | out-of-order matching, coverage, counting | in-order compare, **timing**, waiting for both sides |
| Can you add timeouts? | not inside `write` | yes – `fork … join_any` around `get` |
| Need `uvm_analysis_imp_decl`? | yes, for 2+ inputs | no |
| Danger | blocking code in `write` = compile error | FIFO grows forever if one side never comes |

> **Interview line:** *"`write` is a function because the monitor calls it in zero time and must not be blocked. If my checker needs to wait, I put an analysis FIFO in between and use `get()` in `run_phase`."*

<br>

### A3. Analysis FIFO method cheat sheet

| Method | Kind | Blocks? | Use |
|---|---|---|---|
| `get(t)` | task | yes, until not empty | normal consumer loop |
| `peek(t)` | task | yes, does **not** remove | look before deciding |
| `try_get(t)` | function | no, returns 0 if empty | polling, end-of-test drain |
| `try_peek(t)` | function | no | |
| `is_empty()` / `used()` | function | no | `check_phase`: leftover items = error |
| `flush()` | function | no | reset handling |

<br>

### A4. fork / join patterns used in TB components ⭐

<br>

```systemverilog
// 1. Parallel independent loops – the component lives forever
task run_phase(uvm_phase phase);
  fork
    drive_requests();        // forever loop inside
    collect_responses();     // forever loop inside
  join                       // never returns – that's fine in run_phase
endtask
```

<br>

```systemverilog
// 2. Race with a timeout
fork
  fifo.get(t);
  begin #1us; `uvm_error("TO", "no item") end
join_any
disable fork;                // kill the loser
```

<br>

```systemverilog
// 3. Reset-aware loop – kill everything on reset, restart
forever begin
  wait (vif.rst_n === 1'b1); // wait for reset release (active-low reset)
  fork
    main_loops();            // drive / monitor
    @(negedge vif.rst_n);    // reset asserted again
  join_any
  disable fork;
  cleanup();                 // flush queues, clear outstanding[]
end
```

<br>

```systemverilog
// 4. One thread per item (AXI-style: each burst runs on its own)
forever begin
  get_next_item(req);
  fork
    automatic my_txn r = req;   // ⭐ own copy – see 07b
    handle_one(r);              // runs in parallel with the next item
  join_none
  item_done();
end
```

<br>

| Pattern | Use when |
|---|---|
| `fork … join` of `forever` tasks | channels are independent (req / rsp, AW / W / B / AR / R) |
| `join_any` + `disable fork` | timeouts, reset, "first of N" |
| `join_none` in a loop | one thread per outstanding transaction |
| `wait fork` | wait for all spawned items before ending a sequence |

<br>

---

<a id="part-b"></a>

## Part B · The questions

<br>

<a id="q067"></a>

### Q067 · Out-of-Order Scoreboard

**Problem:** Expected and actual transactions arrive in any order. Match them by `id`. Report leftovers at the end.

**Idea:** two associative arrays. Whoever arrives first **waits** in its array; the second one **compares** and deletes.

```
 write_expected(id=7) ── actual_q has 7? ── no ──► expected_q[7] = t   (wait)
 write_actual  (id=7) ── expected_q has 7? ─ yes ─► compare, delete
```

<br>

```systemverilog
`uvm_analysis_imp_decl(_expected)               // ⚠ Fix: missing in your version
`uvm_analysis_imp_decl(_actual)

class ooo_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(ooo_scoreboard)

  uvm_analysis_imp_expected #(my_txn, ooo_scoreboard) expected_port;
  uvm_analysis_imp_actual   #(my_txn, ooo_scoreboard) actual_port;

  my_txn expected_q[int];                       // keyed by ID
  my_txn actual_q[int];
  int    match_count, mismatch_count;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    expected_port = new("expected_port", this);
    actual_port   = new("actual_port",   this);
  endfunction

  function void write_expected(my_txn t);
    if (actual_q.exists(t.id)) begin
      compare_txn(t, actual_q[t.id]);
      actual_q.delete(t.id);
    end
    else expected_q[t.id] = t;
  endfunction

  function void write_actual(my_txn t);
    if (expected_q.exists(t.id)) begin
      compare_txn(expected_q[t.id], t);
      expected_q.delete(t.id);
    end
    else actual_q[t.id] = t;
  endfunction

  function void compare_txn(my_txn exp, my_txn act);
    if (exp.compare(act)) begin
      match_count++;
      `uvm_info("SCB", $sformatf("MATCH id=%0d", exp.id), UVM_MEDIUM)
    end
    else begin
      mismatch_count++;
      `uvm_error("SCB", $sformatf("MISMATCH id=%0d\nexp=%s\nact=%s",
                                  exp.id, exp.sprint(), act.sprint()))
    end
  endfunction

  function void check_phase(uvm_phase phase);
    if (expected_q.size()) `uvm_error("SCB", $sformatf("%0d unmatched expected", expected_q.size()))
    if (actual_q.size())   `uvm_error("SCB", $sformatf("%0d unmatched actual",   actual_q.size()))
  endfunction
endclass
```

<br>

**Review notes**

| | Note |
|---|---|
| ⚠ Fix | `uvm_analysis_imp_expected` doesn't exist until you write `` `uvm_analysis_imp_decl(_expected) `` |
| ⚠ | Same ID used twice while the first is pending → **overwritten silently**. Use a queue per ID (below) |
| ⚠ | Store a **clone** if the monitor reuses its object (`$cast(c, t.clone())`) |
| ✅ | Good: symmetric – works whichever side comes first |

<br>

**Variation: the same ID can be in flight several times (AXI rule: same ID = in order)**

```systemverilog
my_txn expected_q[int][$];                       // ID → queue, in order within an ID

function void write_expected(my_txn t);
  expected_q[t.id].push_back(t);
endfunction

function void write_actual(my_txn t);
  if (!expected_q.exists(t.id) || expected_q[t.id].size() == 0)
    `uvm_error("SCB", $sformatf("unexpected id=%0d", t.id))
  else begin
    compare_txn(expected_q[t.id].pop_front(), t); // oldest with that ID
    if (expected_q[t.id].size() == 0) expected_q.delete(t.id);
  end
endfunction
```

<br>

---

<a id="q068"></a>

### Q068 · OOO Router Scoreboard (2 inputs → 2 outputs)

**Problem:** Packets enter on in0 / in1 and leave on out0 / out1 in any order. Check: right **port**, right **data**, no **extra** output, no **missing** output.

```
  in0 ──┐                               ┌──► write_out0 ─┐
        ├─► store_expected(t, port) ──► │ expected_q[id] │──► check_actual(t, out_port)
  in1 ──┘      (clone, dup-ID check)    └──► write_out1 ─┘     1. exists?        → else EXTRA
                                                               2. predicted port? → else ROUTE error
                                                               3. data equal?     → else DATA error
                                                               4. delete
                                         check_phase: anything left → MISSING
```

<br>

Your code is correct and complete. Main pieces, shortened:

```systemverilog
`uvm_analysis_imp_decl(_in0)
`uvm_analysis_imp_decl(_in1)
`uvm_analysis_imp_decl(_out0)
`uvm_analysis_imp_decl(_out1)

class router_scoreboard extends uvm_scoreboard;
  // 4 imps created in build_phase …
  router_txn expected_q[int unsigned];
  int        input_src_port[int unsigned];      // debug only

  function void write_in0 (router_txn t); store_expected(t, 0); endfunction
  function void write_in1 (router_txn t); store_expected(t, 1); endfunction
  function void write_out0(router_txn t); check_actual  (t, 0); endfunction
  function void write_out1(router_txn t); check_actual  (t, 1); endfunction

  function void store_expected(router_txn t, int in_port);
    router_txn c;
    if (expected_q.exists(t.transaction_id)) begin
      `uvm_error("SB_DUP_ID", "...") return;
    end
    $cast(c, t.clone());                         // ✅ clone
    expected_q[t.transaction_id]     = c;
    input_src_port[t.transaction_id] = in_port;
  endfunction

  function void check_actual(router_txn act, int out_port);
    int unsigned id = act.transaction_id;
    if (!expected_q.exists(id))                       begin extra_outputs++; `uvm_error(...) return; end
    if (predict_output_port(expected_q[id]) != out_port) begin mismatches++; `uvm_error(...) end
    else if (!compare_txn(expected_q[id], act))       begin mismatches++; `uvm_error(...) end
    else matches++;
    expected_q.delete(id);
    input_src_port.delete(id);
  endfunction

  function int predict_output_port(router_txn t);
    return t.addr[0];                            // the routing rule = the reference model
  endfunction

  // check_phase: foreach (expected_q[id]) → MISSING; report_phase: summary
endclass
```

<br>

**Review notes**

| | Note |
|---|---|
| ✅ | Creating the imps in `build_phase` instead of `new` is fine |
| ✅ | Clone on input, duplicate-ID check, delete after a route mismatch (prevents a second "missing" error) |
| 💡 | If the router can **drop** packets on purpose (full buffer), the predictor must say so, or check_phase gives false "missing" errors |
| 💡 | If IDs aren't unique, match by **content** per output port: `expected_q[out_port][$]` + search with `find_first_index` |

<br>

---

<a id="q069"></a>

### Q069 · Framing Monitor ABCD → CAFE

**Problem:** Byte stream. A frame starts after `AB CD` and ends with `CA FE`. Publish the payload between them.

```
 bytes:  11 AB CD 01 02 03 CA FE 22 ...
         └HUNT┘ └──── SYNC ─────┘ └HUNT
                 payload = 01 02 03
```

<br>

```systemverilog
class framing_monitor extends uvm_monitor;
  `uvm_component_utils(framing_monitor)

  uvm_analysis_port #(frame_txn) ap;
  virtual frame_if vif;

  typedef enum {HUNT, SYNC} state_e;
  state_e            state;
  byte unsigned      buffer[$];

  function void build_phase(uvm_phase phase);
    ap = new("ap", this);                                         // ⚠ Fix: was never created
    if (!uvm_config_db#(virtual frame_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "frame_if not set")
  endfunction

  task run_phase(uvm_phase phase);
    state = HUNT;
    forever begin
      @(posedge vif.clk);
      if (!vif.data_valid) continue;
      buffer.push_back(vif.data);

      case (state)
        HUNT: begin
          // ⚠ Fix: check the LAST TWO bytes, not [$-3]/[$-2]
          if (buffer.size() >= 2 && buffer[$-1] == 8'hAB && buffer[$] == 8'hCD) begin
            state  = SYNC;
            buffer = {};
          end
          else if (buffer.size() > 1)
            buffer.pop_front();                                   // keep only 1 byte of history
        end

        SYNC: begin
          if (buffer.size() >= 2 && buffer[$-1] == 8'hCA && buffer[$] == 8'hFE) begin
            frame_txn t = frame_txn::type_id::create("frame");
            t.payload = new[buffer.size() - 2];
            foreach (t.payload[i]) t.payload[i] = buffer[i];
            ap.write(t);
            buffer = {};
            state  = HUNT;
          end
        end
      endcase
    end
  endtask
endclass
```

<br>

**Review notes**

| | Note |
|---|---|
| ⚠ Fix | Your HUNT state tested `buffer[$-3]` and `buffer[$-2]` after 4 bytes. The marker is **2** bytes, so you checked the wrong positions and needed 2 extra bytes |
| ⚠ Fix | `ap` not created, `vif` not fetched |
| 💡 | Add a **max-length** guard in SYNC (no CAFE after N bytes → error, back to HUNT) |
| 💡 | Payload that itself contains `CA FE` → the spec needs byte stuffing / a length field. Ask the interviewer |

<br>

---

<a id="q070"></a>

### Q070 · Split-Beat Driver (64-bit item over a 32-bit bus)

```
 sequence item: data[63:0]
                  │
   drive_beat(data[31:0])  ── valid/ready ──►  beat 0
   [gap]
   drive_beat(data[63:32]) ── valid/ready ──►  beat 1
   item_done()                                 ◄── only now
```

<br>

```systemverilog
task run_phase(uvm_phase phase);
  txn64 tr;
  forever begin
    seq_item_port.get_next_item(tr);
    drive_beat(tr.data[31:0]);                 // low half first
    repeat (inter_beat_gap) @(posedge vif.clk);
    drive_beat(tr.data[63:32]);
    seq_item_port.item_done();                 // ✅ after BOTH beats
  end
endtask

task drive_beat(bit [31:0] d);
  vif.valid <= 1'b1;
  vif.data  <= d;
  do @(posedge vif.clk); while (!vif.ready);   // handshake on the edge where ready=1
  vif.valid <= 1'b0;
endtask
```

<br>

**Review notes**

| | Note |
|---|---|
| ✅ | `item_done` after both beats – the sequence sees one item |
| 💡 | Your version had an extra `@(posedge)` before driving → one idle cycle per beat. Fine if the spec allows bubbles; remove it for back-to-back |
| 💡 | Better: drive through a **clocking block** (`vif.cb.valid <= 1`) to avoid races |
| 💡 | Variation: `N` beats → `for (int i = 0; i < W/32; i++) drive_beat(tr.data[i*32 +: 32]);` |

<br>

---

<a id="q071"></a>

### Q071 · Split-Beat Monitor Reassembly

**Problem:** Address phase (`addr`, `len`), then `len+1` data beats. Build one `burst_txn`.

```systemverilog
task collect_burst(output burst_txn txn);
  txn = burst_txn::type_id::create("mon_txn");

  @(posedge vif.clk iff (vif.valid && vif.ready));      // address handshake
  txn.addr       = vif.addr;
  txn.beat_count = vif.len + 1;
  txn.data       = new[txn.beat_count];

  for (int i = 0; i < txn.beat_count; i++) begin
    @(posedge vif.clk iff (vif.wvalid && vif.wready));
    txn.data[i] = vif.wdata;
    if (vif.wlast != (i == txn.beat_count - 1))          // ⚠ check BOTH: early and missing wlast
      `uvm_error("MON", $sformatf("wlast wrong on beat %0d", i))
  end
endtask
```

<br>

**Review notes**

| | Note |
|---|---|
| ⚠ | If the **first data beat is on the same edge** as the address handshake, the loop waits for the **next** edge and misses it |
| ⚠ | In AXI, W data may come **before** AW. A serial monitor can't handle that |
| ✅ Fix | Run the address and data channels as **separate forever threads** and join them with queues (next box) |

<br>

```systemverilog
// Channel-independent version
mailbox #(addr_info) aw_q = new();
mailbox #(data_beats) w_q = new();

task run_phase(uvm_phase phase);
  fork
    collect_addr();     // forever: on AW handshake → aw_q.put(addr,len)
    collect_data();     // forever: gather beats until wlast → w_q.put(beats)
    assemble();         // forever: aw_q.get(a); w_q.get(d); build txn; ap.write(txn)
  join
endtask
```

<br>

---

<a id="q072"></a>

### Q072 + Q073 · Coverage Subscriber and where it goes in the env

```
  agent.monitor.ap ───────────►  subscriber.analysis_export ──► write(t) ──► cg.sample()
  (uvm_analysis_port)            (built into uvm_subscriber)
```

<br>

```systemverilog
class cov_sub extends uvm_subscriber #(transaction_c);
  `uvm_component_utils(cov_sub)
  transaction_c tr;

  covergroup cg;
    cp_addr : coverpoint tr.addr { bins low = {[0:'h7F]}; bins high = {['h80:'hFF]}; }
    cp_kind : coverpoint tr.kind;
    x       : cross cp_addr, cp_kind;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg = new();                                  // covergroup MUST be built in new()
  endfunction

  function void write(transaction_c t);          // pure virtual in uvm_subscriber → you must write it
    tr = t;
    cg.sample();
  endfunction
endclass
```

<br>

```systemverilog
// env (Q073)
function void build_phase(uvm_phase phase);
  super.build_phase(phase);
  agent = my_agent::type_id::create("agent", this);   // monitor lives inside the agent
  cov   = cov_sub ::type_id::create("cov",   this);
endfunction

function void connect_phase(uvm_phase phase);
  agent.monitor.analysis_port.connect(cov.analysis_export);
endfunction
```

<br>

| Receiver extends | Declare an imp yourself? | Connect to |
|---|---|---|
| `uvm_subscriber #(T)` | **No** – inherited (named `analysis_export`, but it is really an imp) | `sub.analysis_export` |
| `uvm_component` | **Yes** – `uvm_analysis_imp #(T, my_cls) analysis_imp;` + `write()` | `col.analysis_imp` |
| `uvm_scoreboard` with 2+ inputs | Yes, with `` `uvm_analysis_imp_decl(_x) `` | `sb.x_imp` |
| has an analysis FIFO | No | `sb.fifo.analysis_export` |

<br>

**Placement:** coverage goes in the **env** (or agent, if it's per-interface coverage), never in the driver. Coverage should record what was **observed**, not what was requested.

<br>

---

<a id="q074"></a>

### Q074 · Analysis FIFO Scoreboard ⭐

```
  exp monitor.ap ──► expected_export ──► expected_fifo.analysis_export ┐
                                                                        ├─► run_phase: get, get, compare
  act monitor.ap ──► actual_export   ──► actual_fifo.analysis_export   ┘
```

<br>

```systemverilog
class fifo_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(fifo_scoreboard)

  uvm_tlm_analysis_fifo #(my_txn) expected_fifo, actual_fifo;
  uvm_analysis_export   #(my_txn) expected_export, actual_export;   // optional: hide the FIFOs

  function new(string name, uvm_component parent);
    super.new(name, parent);
    expected_fifo   = new("expected_fifo",   this);
    actual_fifo     = new("actual_fifo",     this);
    expected_export = new("expected_export", this);
    actual_export   = new("actual_export",   this);
  endfunction

  function void connect_phase(uvm_phase phase);
    expected_export.connect(expected_fifo.analysis_export);
    actual_export  .connect(actual_fifo  .analysis_export);
  endfunction

  task run_phase(uvm_phase phase);
    my_txn e, a;
    forever begin
      expected_fifo.get(e);                 // waits
      actual_fifo.get(a);                   // waits
      if (!e.compare(a)) `uvm_error("SCB", $sformatf("exp=%s act=%s", e.sprint(), a.sprint()))
    end
  endtask

  function void check_phase(uvm_phase phase);  // 💡 add this
    if (!expected_fifo.is_empty()) `uvm_error("SCB", $sformatf("%0d exp left", expected_fifo.used()))
    if (!actual_fifo.is_empty())   `uvm_error("SCB", $sformatf("%0d act left", actual_fifo.used()))
  endfunction
endclass
```

<br>

**Review notes**

| | Note |
|---|---|
| 💡 | Class name is `uvm_tlm_analysis_fifo` (`uvm_analysis_fifo` is just an alias in some versions) |
| ✅ | Export → FIFO export is a correct export-to-export chain; the FIFO's internal imp ends it |
| ⚠ | **In-order only.** One wrong ID and every later compare fails. For OOO, go back to Q067 |
| 💡 | Test ends while `get` is blocked → no error by itself. Hence the `check_phase` + raising an objection while items are pending (see [02](02_TLM_FIFO_Put_Get_Peek.md)) |

<br>

**When the FIFO version is better than `write()`:** you need **time** — "actual must arrive within 100 cycles of expected", or you want to compare only after a DUT pipeline delay:

```systemverilog
task run_phase(uvm_phase phase);
  forever begin
    expected_fifo.get(e);
    fork
      actual_fifo.get(a);
      begin repeat (100) @(posedge vif.clk); `uvm_error("SCB", "latency > 100") end
    join_any
    disable fork;
    if (a != null) compare(e, a);
  end
endtask
```

<br>

---

<a id="q075"></a>

### Q075 · Driver response path (in-order, one at a time)

```
 SEQUENCE                      SEQUENCER                     DRIVER
 start_item(req)  ───────────►                ──────────────► get_next_item(req)
 finish_item(req) (blocks)                                     drive_data(req)
                                                               rsp = create; rsp.set_id_info(req)
                                                               capture_rsp(rsp)
 finish_item returns  ◄────────────────────── item_done(rsp)  (rsp goes into the response queue)
 get_response(rsp)    ◄─── response queue
```

<br>

```systemverilog
// DRIVER
task run_phase(uvm_phase phase);
  my_transaction req, rsp;
  forever begin
    seq_item_port.get_next_item(req);
    drive_data(req);
    rsp = my_transaction::type_id::create("rsp");   // ⚠ Fix: was my_txn::type_id
    rsp.set_id_info(req);                           // ⭐ copies sequence_id + transaction_id
    capture_rsp(rsp);
    seq_item_port.item_done(rsp);                   // response goes back with item_done
  end
endtask
```

<br>

```systemverilog
// SEQUENCE – reactive: request 2 depends on response 1
task body();
  req = my_transaction::type_id::create("req");
  start_item(req);
  if (!req.randomize()) `uvm_error("SEQ", "rand fail")
  finish_item(req);
  get_response(rsp);                               // ⭐ blocks until the driver returns it

  req = my_transaction::type_id::create("req2");
  start_item(req);
  if (!req.randomize() with { addr == local::rsp.data; }) `uvm_error("SEQ", "rand fail")
  finish_item(req);
  get_response(rsp);
endtask
```

<br>

| | Note |
|---|---|
| ⭐ | Without `set_id_info`, the sequencer **doesn't know which sequence** the response belongs to → it's dropped with a warning |
| 💡 | Use `local::rsp.data` inside `with {}` – otherwise the solver looks for `rsp` inside `req` first |
| 💡 | `item_done(rsp)` vs `item_done(); put_response(rsp);` — same result. Use the second form when the response comes **later** (next question) |
| ⚠ | If the sequence never calls `get_response`, the response queue fills (default depth 8) → overflow error. Fix: `use_response_handler(1)` or `set_response_queue_error_report_disabled(1)` |

<br>

---

<a id="boss"></a>

### ⭐ Boss question · Pipelined driver + sequence (responses come later and out of order)

**Problem:** The DUT accepts new requests before older ones finish. Responses come back **out of order**, tagged with an ID. The sequence must send 10 requests without waiting and collect all 10 responses.

```
 time ──────────────────────────────────────────────────────────────►
 REQ channel:  [id0][id1][id2][id3] ...            driver thread 1
 RSP channel:            [id2]   [id0]   [id3] [id1] ...   driver thread 2
                           │       │
                           ▼       ▼
              outstanding[id] lookup → set_id_info → put_response
```

<br>

**Driver — two parallel threads joined with fork/join**

```systemverilog
class pipelined_driver extends uvm_driver #(my_transaction);
  my_transaction outstanding[int];              // ID → request waiting for its response

  task run_phase(uvm_phase phase);
    fork
      drive_requests();                         // forever: get_next_item → drive → item_done
      collect_responses();                      // forever: wait rsp handshake → put_response
    join
  endtask

  task drive_requests();
    forever begin
      seq_item_port.get_next_item(req);
      // ⚠ Fix: record BEFORE driving – a fast DUT can answer before drive_request() returns
      $cast(outstanding[req.id], req.clone());
      drive_request(req);                       // valid/ready handshake
      seq_item_port.item_done();                // ⭐ no response here – the request is just "sent"
    end
  endtask

  task collect_responses();
    my_transaction rsp;
    forever begin
      @(posedge vif.clk iff (vif.rsp_valid && vif.rsp_ready));
      if (!outstanding.exists(vif.rsp_id)) begin
        `uvm_error("DRV", $sformatf("unknown rsp id %0d", vif.rsp_id)) continue;
      end
      rsp = my_transaction::type_id::create("rsp");
      rsp.set_id_info(outstanding[vif.rsp_id]); // routes it to the right sequence
      rsp.id     = vif.rsp_id;
      rsp.data   = vif.rsp_data;
      rsp.status = vif.rsp_status;
      outstanding.delete(vif.rsp_id);
      seq_item_port.put_response(rsp);          // ⭐ response sent later, separately
    end
  endtask
endclass
```

<br>

**Sequence — also two parallel threads**

```systemverilog
task body();
  set_response_queue_depth(NUM_REQUESTS);       // or -1 for unbounded
  fork
    send_requests();                            // loop: start_item / randomize with {id==i;} / finish_item
    collect_responses();                        // repeat(N) get_response(rsp);  – any order
  join
endtask
```

<br>

**Review notes**

| | Note |
|---|---|
| ⚠ Fix | Store in `outstanding` **before** `drive_request`, not after (race with a fast response) |
| ⚠ | `outstanding[int]` allows **one** request per ID. AXI allows several with the same ID (answered in order) → `my_transaction outstanding[int][$]` and `pop_front()` |
| 💡 | Who drives `rsp_ready`? If the driver does, add a third thread for back-pressure |
| ✅ | `item_done()` without a response + later `put_response()` = the correct pipelined pattern |

<br>

#### Advanced: matching **out-of-order** responses inside the sequence

`get_response(rsp)` with no ID returns **whichever response comes next**. Three options when the sequence must know which request it answers:

<br>

```systemverilog
// Option 1 – wait for a SPECIFIC request's response (blocks until that one arrives)
finish_item(req);
get_response(rsp, req.get_transaction_id());
```

<br>

```systemverilog
// Option 2 – one child thread per request (each waits for its own ID)
for (int i = 0; i < N; i++) begin
  req = my_transaction::type_id::create($sformatf("req_%0d", i));
  start_item(req); void'(req.randomize() with {id == local::i;}); finish_item(req);
  fork
    automatic int tid = req.get_transaction_id();     // ⭐ automatic copy (see 07b)
    begin my_transaction r; get_response(r, tid); check(r); end
  join_none
end
wait fork;
```

<br>

```systemverilog
// Option 3 – response handler: a callback, no blocking get at all
task body();
  use_response_handler(1);
  // send requests in a loop …
  wait (rsp_count == N);
endtask

function void response_handler(uvm_sequence_item response);
  my_transaction r;
  $cast(r, response);
  rsp_count++;
  // match by r.id against a local table of sent requests
endfunction
```

<br>

| Option | Good when | Watch out |
|---|---|---|
| `get_response(rsp, tid)` | you need one specific answer | serial; others pile up in the queue |
| fork per request | each response triggers its own follow-up | use `automatic`; `wait fork` at the end |
| `response_handler` | many responses, just counting / checking | function → can't start new items from it directly |

<br>

---

<a id="q076"></a>

### Q076 · Protocol Assertion Monitor

**Rules:** (1) once `valid` is high, it stays high until `ready`. (2) `data` is stable while `valid && !ready`.

<br>

#### The SVA way (preferred) — goes in the **interface**, not the class

```systemverilog
interface bus_if(input logic clk, rst_n);
  logic valid, ready;  logic [31:0] data;

  property p_valid_hold;
    @(posedge clk) disable iff (!rst_n)
      valid && !ready |=> valid;                  // checked again every cycle → holds until ready
  endproperty

  property p_data_stable;
    @(posedge clk) disable iff (!rst_n)
      valid && !ready |=> $stable(data);
  endproperty

  a_valid_hold : assert property (p_valid_hold)  else $error("valid dropped before ready");
  a_data_stable: assert property (p_data_stable) else $error("data changed while waiting");
endinterface
```

<br>

| | Note |
|---|---|
| ⚠ Fix | `property … endproperty` is **not allowed inside a class**. Put SVA in the interface (or a module `bind`ed to the DUT) |
| ⚠ Fix | Both properties were called `check_valid_hold`; the second is the data check |
| ⚠ Fix | `valid throughout (!ready)` is the wrong shape: `throughout` needs a sequence on the right |
| ✅ | `valid && !ready \|=> valid until_with ready` also works. The simple `\|=> valid` form does the same job because it re-triggers every cycle |
| 💡 | Why `$stable(data)` and not `data == $past(data)`: same meaning, shorter, reads like the spec |

<br>

#### The class / task way (what the question asked)

```systemverilog
task run_phase(uvm_phase phase);
  fork
    check_handshake();        // forever loop – one per rule is also fine
    collect_transactions();   // forever: @(posedge clk iff valid && ready) → ap.write
  join
endtask

task check_handshake();
  logic        prev_waiting;   // valid && !ready on the previous edge
  logic [31:0] prev_data;
  forever begin
    @(posedge vif.clk);
    if (prev_waiting) begin
      if (!vif.valid)            begin valid_hold_violations++;  `uvm_error("PROTO", "valid dropped") end
      else if (vif.data !== prev_data) begin data_stable_violations++; `uvm_error("PROTO", "data changed") end
    end
    prev_waiting = vif.valid && !vif.ready;
    prev_data    = vif.data;
  end
endtask
```

<br>

| | Note |
|---|---|
| ⚠ Fix | Your task version did `@(posedge)` twice per loop, then went back to the top and waited **another** edge → it checked only every other cycle. Comparing with the previous edge checks every cycle |
| 💡 | Monitors should read through a clocking block or sample on the edge, like SVA does (Preponed values) |

<br>

---

<a id="part-c"></a>

## Part C · AXI: out-of-order bursts with IDs ⭐

> Only the parts that change. No full code: functions with a comment show where a loop lives.

<br>

### C1. The rules that create the problem

| Rule | Consequence for the TB |
|---|---|
| 5 independent channels: AW, W, B, AR, R | one thread per channel |
| Different IDs may complete **out of order** | match responses by ID |
| Same ID completes **in order** | per ID: a **queue**, `pop_front()` |
| Read data comes in **beats** (`RLAST` ends it); beats of different IDs may **interleave** (AXI3) | collect beats per ID until `RLAST` |
| W has no ID (AXI4) → W beats follow AW **order** | W thread takes the next AW from a queue |

<br>

```
 AR:  [id1 len3] [id2 len1] [id1 len0]
 R :        id2.b0  id1.b0  id2.b1(last)  id1.b1  id1.b2  id1.b3(last)  id1.b0(last)
                          ▲ interleaving               ▲ same ID → second id1 burst only after first
 rd_pending[1] = { burstA(4 beats), burstC(1 beat) }   ← queue per ID
 rd_pending[2] = { burstB(2 beats) }
```

<br>

### C2. Out-of-order **driver** (master side)

```systemverilog
// Driver: stores per ID, drives per channel, answers per ID
axi_txn wr_pending[int][$];        // AWID → queue (in issue order)
axi_txn rd_pending[int][$];        // ARID → queue
axi_txn w_order[$];                // order in which W data must be sent (AXI4)

task run_phase(uvm_phase phase);
  fork
    get_and_dispatch();            // forever: get_next_item → push to queues → item_done
    drive_aw();                    // forever: pop next write → AW handshake
    drive_w();                     // forever: w_order.pop_front → send len+1 beats, WLAST on last
    drive_ar();                    // forever: pop next read → AR handshake
    collect_b();                   // forever: on B handshake → wr_pending[BID].pop_front → put_response
    collect_r();                   // forever: on R beat → append to rd_pending[RID][0]; on RLAST → pop_front → put_response
  join
endtask

task get_and_dispatch();
  // forever loop:
  //   get_next_item(req);  clone it
  //   if write: wr_pending[req.id].push_back(c); aw_q.put(c); w_order.push_back(c);
  //   else    : rd_pending[req.id].push_back(c); ar_q.put(c);
  //   item_done();          ← don't wait for B / R (pipelined)
endtask

task collect_r();
  // forever loop:
  //   @(posedge clk iff rvalid && rready);
  //   t = rd_pending[RID][0];          ← OLDEST burst with this ID (same-ID ordering)
  //   t.rdata.push_back(RDATA);  check RRESP
  //   if (RLAST) begin  void'(rd_pending[RID].pop_front());  rsp.set_id_info(t);  put_response(rsp);  end
endtask
```

<br>

| What changed vs the simple pipelined driver | Why |
|---|---|
| `outstanding[int]` → `pending[int][$]` | several bursts can share an ID |
| one rsp thread → **B** thread and **R** thread | separate channels, separate handshakes |
| R thread appends beats until `RLAST` | a response is a burst, not one beat |
| mailboxes `aw_q` / `ar_q` between dispatch and channel threads | channel threads block on handshakes on their own |

<br>

### C3. Out-of-order **monitor**

```systemverilog
task run_phase(uvm_phase phase);
  fork
    mon_aw();     // forever: AW handshake → aw_q.push_back(addr,len,id)   (W follows AW order)
    mon_w();      // forever: collect beats until WLAST → match with aw_q.pop_front → wr_pending[id].push_back
    mon_b();      // forever: B handshake → wr_pending[BID].pop_front → complete txn → ap.write
    mon_ar();     // forever: AR handshake → rd_pending[ARID].push_back
    mon_r();      // forever: beat → rd_pending[RID][0].data.push_back; RLAST → pop_front → ap.write
  join
endtask
```

> ⚠ Edge case: W beats can arrive **before** AW. Then `mon_w` keeps the finished data in a `w_done_q[$]`, and whichever of AW / W is second does the pairing.

<br>

### C4. Out-of-order **scoreboard** (read / write, bursts, IDs)

```systemverilog
`uvm_analysis_imp_decl(_wr)
`uvm_analysis_imp_decl(_rd)

class axi_sb extends uvm_scoreboard;
  bit [7:0] ref_mem[bit [31:0]];      // reference memory, byte addressed

  function void write_wr(axi_txn t);
    // Completed write (monitor publishes it at B):
    //   for each beat i, for each byte lane b with WSTRB[b] == 1:
    //       ref_mem[beat_addr(t, i) + b] = WDATA[i][8*b +: 8];
    //   check BRESP == OKAY
  endfunction

  function void write_rd(axi_txn t);
    // Completed read (monitor publishes it at RLAST):
    //   for each beat i: build expected word from ref_mem; compare with RDATA[i]
    //   missing addresses → unknown / default; decide with the spec
  endfunction
endclass
```

<br>

| Design choice | Reason |
|---|---|
| **Reference memory**, not an `expected_q` | reads/writes arrive OOO, so a memory gives the right answer regardless of order |
| Update `ref_mem` at **B** (write response), compare reads at **RLAST** | that's when the DUT commits / returns |
| ⚠ Read and write to the **same address** in flight at the same time | the result is legitimately either old or new data → keep both candidates, or make the sequence avoid this overlap |
| Per-ID ordering checks | optional extra: in `mon_b` / `mon_r`, if the ID's queue head isn't the oldest → protocol error |
| `check_phase` | all `wr_pending` / `rd_pending` queues must be empty |

<br>

### C5. Where fork / join appears in an AXI TB — summary

| Component | fork shape | Threads |
|---|---|---|
| Driver | `fork … join` of `forever` tasks | dispatch, AW, W, AR, B, R |
| Monitor | `fork … join` of `forever` tasks | AW, W, B, AR, R |
| Sequence (pipelined) | `fork send; collect; join` | requests + `get_response` loop |
| Sequence (per-request follow-up) | `join_none` in loop + `wait fork` | one waiter per transaction ID |
| Scoreboard with FIFOs | `fork get; timeout; join_any` + `disable fork` | latency checks |
| Any component with reset | `fork main; @reset; join_any` + `disable fork` + clear queues | restart on reset |

<br>

---

<a id="part-d"></a>

## Part D · Quick interview answers

| Question | Answer |
|---|---|
| Why is `write()` a function? | The monitor calls it in zero time; a function cannot block the monitor |
| I need to wait inside the scoreboard. What do I do? | Put a `uvm_tlm_analysis_fifo` in between and `get()` in `run_phase` |
| `analysis_export` on `uvm_subscriber` – port or imp? | It's an imp that calls your `write()`; the name is historical |
| How does a response find its sequence? | `rsp.set_id_info(req)` copies sequence ID + transaction ID |
| Response arrives much later? | `item_done()` now, `put_response(rsp)` later from a separate thread |
| Responses out of order? | `get_response(rsp, tid)`, or a fork per request, or `use_response_handler(1)` |
| Same AXI ID twice in flight? | Queue per ID, `pop_front()`, because same-ID responses stay in order |
| Why a reference memory for AXI? | Order-independent: the correct value doesn't depend on arrival order |
| Why `fork … join` in the driver's `run_phase`? | Request and response channels must run at the same time; `join` never returns, which is fine |
