# 06 · Sequences, Virtual Sequencer, `p_sequencer` vs `m_sequencer`, Factory

> Sources: your virtual-sequence diagram (OneNote), *Factory reg* page, `OOPS_STUDY_Cache_UVMTB.pdf` §16–17,
> and your real code in [`cache-ctrl-uvm-tb`](https://github.com/MaharshiOzaOG/cache-ctrl-uvm-tb) (`uvm_tb_split/tb/`).

[← Index](README.md)

---

## 1. What your diagram is teaching

```
                      ┌──────────── TEST ─────────────┐
                      │  cache_smoke_test (override)   │
                      │    v.start(env.vseqr)          │
                      └───────────────┬────────────────┘
                                      │ start
  vseq (uvm_sequence)                 ▼
  `uvm_declare_p_sequencer ──► cache_vseqr  (virtual sequencer: NO pins, NO items, only HANDLES)
                                 ├─ cpu_sqr   ──handle──► cpu_agt.seqr   ─► cpu_drv   ─► DUT
                                 ├─ flush_sqr ──handle──► flush_agt.seqr ─► flush_drv ─► DUT
                                 ├─ mem_sqr   ──handle──► mem_agt.seqr   ─► mem_drv   ─► DUT
                                 ├─ cfg
                                 └─ sb
```

| Piece | Extends | Job |
|---|---|---|
| **Virtual sequencer** | `uvm_sequencer` | a *box of handles* to the real sequencers (plus cfg/sb) |
| **Virtual sequence** | `uvm_sequence` | the *scenario*: starts sub-sequences on the right real sequencer |
| **`p_sequencer`** | — | typed handle to the sequencer the vseq runs on → lets you write `p_sequencer.cpu_sqr` |
| **Test** | `uvm_test` | picks which vseq to run (`cache_smoke_vseq extends cache_base_vseq`) |

---

## 2. Your doubt — answered

> *"Generally we initialize sequencers in the agent. If we have multiple sequencers, how is the virtual sequence handled?"*

1. Each **agent still creates its own real sequencer** – nothing changes there.
2. The **env creates one virtual sequencer** – it creates *no* new sequencers, only empty handles.
3. In **`connect_phase`** the env points those handles at the agents' sequencers (plain handle assignment).
4. The **test** starts the vseq on the virtual sequencer.
5. Inside the vseq, `p_sequencer.cpu_sqr` **is** `cpu_agt.seqr` → `s.start(p_sequencer.cpu_sqr, this)` runs a real sequence on the real agent.

More agents = more handle fields + more lines in `connect_phase`. That's it.

---

## 3. `m_sequencer` vs `p_sequencer` (it's just `$cast`)

| | Type | Set by | Use |
|---|---|---|---|
| `m_sequencer` | `uvm_sequencer_base` (generic parent) | `start()` automatically | `start_item/finish_item` use it silently |
| `p_sequencer` | **your** sequencer type | `` `uvm_declare_p_sequencer(T) `` | access fields only your sequencer has |

`m_sequencer.cpu_sqr` → **compile error** (base type has no such field). The macro expands to roughly:

```systemverilog
cache_vseqr p_sequencer;                                   // child-type handle

virtual function void m_set_p_sequencer();
  super.m_set_p_sequencer();
  if (!$cast(p_sequencer, m_sequencer))                    // DOWNCAST: child ← parent
    `uvm_fatal("DCLPSQ", "sequence started on the wrong sequencer type")
endfunction
```

**Trap:** start `cache_rand_vseq` on `env.cpu_agt.seqr` by mistake → the cast fails → `UVM_FATAL [DCLPSQ]` at `start()`.

---

## 4. Minimal coding setup (generic A/B/C – matches your diagram)

```systemverilog
// ---------------- virtual sequencer ----------------
class my_vseqr extends uvm_sequencer;
  `uvm_component_utils(my_vseqr)
  A_sequencer A_sqr;                     // handles only
  B_sequencer B_sqr;
  C_sequencer C_sqr;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
endclass

// ---------------- env ----------------
class my_env extends uvm_env;
  `uvm_component_utils(my_env)
  A_agent a_agt;  B_agent b_agt;  C_agent c_agt;
  my_vseqr vseqr;

  function void build_phase(uvm_phase phase);
    a_agt = A_agent::type_id::create("a_agt", this);
    b_agt = B_agent::type_id::create("b_agt", this);
    c_agt = C_agent::type_id::create("c_agt", this);
    vseqr = my_vseqr::type_id::create("vseqr", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    vseqr.A_sqr = a_agt.seqr;            // ⭐ just handle assignments
    vseqr.B_sqr = b_agt.seqr;
    vseqr.C_sqr = c_agt.seqr;
  endfunction
endclass

// ---------------- virtual sequence ----------------
class base_vseq extends uvm_sequence;
  `uvm_object_utils(base_vseq)
  `uvm_declare_p_sequencer(my_vseqr)
  function new(string name = "base_vseq"); super.new(name); endfunction
endclass

class smoke_vseq extends base_vseq;
  `uvm_object_utils(smoke_vseq)
  function new(string name = "smoke_vseq"); super.new(name); endfunction

  task body();
    A_seq a = A_seq::type_id::create("a");
    B_seq b = B_seq::type_id::create("b");
    C_seq c = C_seq::type_id::create("c");
    a.start(p_sequencer.A_sqr, this);    // serial
    fork                                 // or parallel
      b.start(p_sequencer.B_sqr, this);
      c.start(p_sequencer.C_sqr, this);
    join
  endtask
endclass

// ---------------- test ----------------
class smoke_test extends base_test;
  `uvm_component_utils(smoke_test)
  task run_phase(uvm_phase phase);
    smoke_vseq v = smoke_vseq::type_id::create("v");
    phase.raise_objection(this);
    v.start(env.vseqr);                  // ⭐ start the vseq on the VIRTUAL sequencer
    phase.drop_objection(this);
  endtask
endclass
```

---

## 5. The same thing in your cache controller TB

### `env/cache_vseqr.sv`
```systemverilog
class cache_vseqr extends uvm_sequencer;
  `uvm_component_utils(cache_vseqr)
  cpu_seqr          cpu_sqr;             // start CPU sequences
  flush_seqr        flush_sqr;           // start flushes
  mem_seqr          mem_sqr;             // responder runs alone – not used by scenarios
  cache_cfg         cfg;                 // change knobs between scenarios
  cache_scoreboard  sb;                  // read scoreboard counters in directed checks
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
endclass
```

### `env/cache_env.sv` (connect_phase)
```systemverilog
vseqr.cpu_sqr   = cpu_agt.seqr;
vseqr.flush_sqr = flush_agt.seqr;
vseqr.mem_sqr   = mem_agt.seqr;
vseqr.cfg       = cfg;
vseqr.sb        = sb;
```

### `seq/vseq_lib.sv` (base vseq helpers)
```systemverilog
class cache_base_vseq extends uvm_sequence;
  `uvm_object_utils(cache_base_vseq)
  `uvm_declare_p_sequencer(cache_vseqr)

  task ld(addr_t a, output cpu_item r);              // one load
    cpu_op_seq s = cpu_op_seq::type_id::create("ld");
    s.op_we   = 1'b0;
    s.op_addr = a;
    s.start(p_sequencer.cpu_sqr, this);              // ⭐ real CPU sequencer
    r = s.rsp_item;
  endtask

  task do_flush(bit inv, output bit err);
    flush_seq s = flush_seq::type_id::create("flush");
    s.inv = inv;
    s.start(p_sequencer.flush_sqr, this);            // ⭐ real flush sequencer
    err = s.err;
  endtask

  task wait_cycles(int unsigned n);
    repeat (n) @(p_sequencer.cfg.cpu_vif.mon_cb);    // cfg reached through p_sequencer
  endtask
endclass

class cache_smoke_vseq extends cache_base_vseq;      // "called from the overridden test"
  `uvm_object_utils(cache_smoke_vseq)
  task body();  rand_ops(30);  endtask
endclass
```

### Directed check using the scoreboard through `p_sequencer`
```systemverilog
wr0 = p_sequencer.sb.n_mem_wr;
do_flush(0, err);
if (p_sequencer.sb.n_mem_wr == wr0) `uvm_error("DIRECTED", "flush wrote back nothing")
```

### `p_sequencer` on a *real* (non-virtual) sequencer: memory responder
```systemverilog
class mem_resp_seq extends uvm_sequence #(mem_item);
  `uvm_declare_p_sequencer(mem_seqr)
  task body();
    forever begin
      p_sequencer.dut_req_fifo.get(dut_req);         // WAIT until the DUT asks
      // build response item, start_item / finish_item
    end
  endtask
endclass
```
> From your `mem_seqr.sv`: don't name that FIFO `req_fifo` — `uvm_sequencer` already has a child with that name.

### Tests choose the scenario
```systemverilog
cache_directed_vseq v = cache_directed_vseq::type_id::create("v");
v.start(env.vseqr);
```

**When to / not to**
- ✅ `p_sequencer` when the sequence needs something only your sequencer has (other sequencers, cfg, sb, a FIFO).
- ✅ Virtual sequencer when one scenario coordinates several agents (CPU + flush + reset).
- ❌ Plain `start_item/finish_item` sequences don't need `p_sequencer`.
- ❌ No logic in the virtual sequencer — logic lives in the vseq.
- Alternative: skip the vseqr and give the vseq handles directly from the test (`v.cpu_sqr = env.cpu_agt.seqr;`).

---

<a id="factory"></a>
## 6. Factory: `create()` vs `new()`, overrides

Your note: **if you use `new()`, you cannot use the factory.** `type_id::create()` asks the factory, so an override can swap the class.

```systemverilog
env = my_env::type_id::create("env", this);     // ✅ overridable
env = new("env", this);                         // ❌ factory bypassed – overrides ignored
```

| Requested type | Returned type (no override) | With `set_type_override_by_type(test_base, my_test)` |
|---|---|---|
| `test_base` | `test_base` | `my_test` |
| `environment` | `environment` | `environment` |

### Example from your notes (LC-3 regression)
```systemverilog
// regress.sh:  TESTNAME = alu_seq_test
class alu_seq_test extends lc3_base_test;
  function void build_phase(uvm_phase phase);
    set_type_override_by_type(imem_responder_seq::get_type(),
                              alu_instructions::get_type());   // swap the stimulus
    super.build_phase(phase);                                  // children created AFTER the override
  endfunction
endclass
```

| Override | API | Scope |
|---|---|---|
| Type | `set_type_override_by_type(A::get_type(), B::get_type())` | every `A` created anywhere |
| Instance | `set_inst_override_by_type("env.agt.*", A::get_type(), B::get_type())` | only matching paths |

Rules: `B` must extend `A`; override must be set **before** the object is created (in the test's `build_phase`, before `super.build_phase` creates the env).

---

## 7. Sequence ↔ driver handshake (quick recall)

```
sequence                         driver
start_item(req)  ───────────►    get_next_item(req)   (blocks until an item is ready)
randomize / fill                 drive pins
finish_item(req) ◄───────────    item_done()          (finish_item returns)
get_response(rsp) ◄──────────    put_response(rsp)    (optional; needs rsp.set_id_info(req))
```
