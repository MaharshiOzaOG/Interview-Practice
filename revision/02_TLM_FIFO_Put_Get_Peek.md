# 02 · UVM TLM FIFO: put / get / peek, try_*, can_*, Analysis FIFO

> Sources: your pasted TLM notes, OneNote (AXI SB p.25 – `uvm_tlm_analysis_fifo`, subscriber note).

[← Index](README.md)

---

## 1. Mental model

```
Producer ──put()──► [ FIFO ] ──get()──► Consumer
```

| Method | Blocks? | Removes item? | Waits when… |
|---|---|---|---|
| `put(t)` | ✅ task | – (adds) | FIFO **full** |
| `get(t)` | ✅ task | ✅ yes | FIFO **empty** |
| `peek(t)` | ✅ task | ❌ no | FIFO **empty** |
| `try_put(t)` | ❌ function, returns bit | – | never |
| `try_get(t)` | ❌ function, returns bit | ✅ yes | never |
| `try_peek(t)` | ❌ function, returns bit | ❌ no | never |
| `can_put()` / `can_get()` / `can_peek()` | ❌ | ❌ | never – only *asks* |

> **Memory trick:** `put/get/peek` = act & WAIT · `try_*` = act, NEVER wait · `can_*` = only ASK.

```systemverilog
fifo.put(tr);                                   // waits if full
fifo.get(tr);                                   // waits if empty, removes
fifo.peek(tr);                                  // waits if empty, keeps it

if (fifo.try_get(tr))  $display("got one");     // returns at once
else                   $display("empty");
```

`peek` vs `get`:  FIFO = `A B C` → `peek()` → A, FIFO still `A B C` → `get()` → A, FIFO = `B C`.

---

## 2. Hard questions

### Q1 – depth 2, three puts
```systemverilog
fork
  begin  fifo.put(A); fifo.put(B); fifo.put(C); $display("Producer done");  end
  begin  #10; fifo.get(x); $display("Got %s", x.name);  end
join
```
`put(A)`, `put(B)` succeed → full → `put(C)` **blocks** → at #10 `get` removes A → `put(C)` completes → "Producer done". Final FIFO = `B C`.

### Q2 – peek twice then get
`put(A); peek(x); peek(y); get(z);` → **x = y = z = A**, FIFO ends empty.

### Q3 – `can_get()` then `get()` – safe? ⭐
**No**, not with multiple threads. Another thread can `get()` between your check and your get → your `get()` blocks.
```systemverilog
if (fifo.can_get()) fifo.get(tr);   // ❌ race: check and take are two steps
if (fifo.try_get(tr)) ...           // ✅ check + take in one call
```

### Q4 – two consumers, one item
`fork fifo.get(t1); fifo.get(t2); join` with FIFO = `A` → one gets A, the other **blocks**. Which one wins is **not predictable**.

### Q5 – two consumers using `peek`
Both see A; FIFO still holds A.

### Q6 – peek-then-conditional-get
```systemverilog
fifo.peek(t1);
if (t1.id == 5) fifo.get(t2);       // look first, consume only if it is mine
```
Same race as Q3 with several consumers → prefer `try_get`-style atomic logic.

### Q7 – depth 0
For `uvm_tlm_fifo`, **size 0 = unbounded** → `put()` never blocks on capacity. Handy for scoreboards.

### Q8 – blocking scoreboard
```systemverilog
forever begin
  expected_fifo.get(exp);
  actual_fifo.get(act);             // ⚠ hangs forever if the DUT drops a txn
  compare(exp, act);
end
```
Needs **drain/timeout** logic at end of test (see §3).

### Q9 – out-of-order DUT
Expected `1, 2`, actual `2, 1` → in-order FIFO pairing gives a **false mismatch**. Use `expected_by_id[id][$]` / associative arrays (see [05 AXI scoreboard](05_UVM_TB_Driver_Monitor_Scoreboard.md)).

### Q10 – `try_get` in a bare forever loop
```systemverilog
forever if (fifo.try_get(tr)) process(tr);   // ❌ zero-time busy loop – hangs the simulator
forever begin fifo.get(tr); process(tr); end // ✅ waits for data
```

### Q11 – get with timeout
```systemverilog
fork
  begin  fifo.get(tr); process(tr);  end
  begin  #100ns; `uvm_error("TIMEOUT", "No transaction")  end
join_any
disable fork;                                 // kill the loser
```

### Q12 – peek deadlock
```systemverilog
forever begin
  fifo.peek(tr);
  if (tr.kind == WRITE) begin
    fifo.get(tr);                             // ✅ must remove it, else same item forever
    process_write(tr);
  end
end
```

### Q13 – producer faster than consumer
Depth 4, producer 1/cycle, consumer 1/3 cycles → FIFO fills → `put()` blocks → **natural back-pressure**.

### Q14 – when `peek` over `get`?
> I use `peek()` to inspect the next item before deciding to consume it; `get()` when ownership transfers and the item must leave the FIFO.

### Q15 – Analysis FIFO ⭐
```systemverilog
uvm_tlm_analysis_fifo #(txn) fifo;
monitor.ap.connect(fifo.analysis_export);     // monitor: ap.write(tr) – non-blocking
fifo.get(tr);                                 // scoreboard: blocking
```
The FIFO **decouples** monitor timing from scoreboard timing; the monitor never waits.

---

## 3. Scoreboard: blocking `get()` vs `try_get()` and end-of-test

**Blocking `get()`** — simple, fine when every expected must have an actual *and* you have drain protection.
**`try_get()`** — when polling several FIFOs / must not block on one stream:

```systemverilog
forever begin
  if (expected_fifo.try_get(exp)) expected_q.push_back(exp);
  if (actual_fifo.try_get(act))   actual_q.push_back(act);
  compare_if_possible();
  @(posedge vif.clk);                          // advance time – no busy loop
end
```

### The end-of-test trap
| Case | Result |
|---|---|
| Objection dropped while SB still waits on `actual_fifo.get()` | test **falsely passes** with a missing txn |
| SB holds objection waiting for a txn that never comes | simulation **hangs** |

### Fix: drain + timeout
```systemverilog
int pending_count;                              // ++ on expected, -- on compare

task wait_for_scoreboard_drain();
  fork
    wait (pending_count == 0);
    begin
      #1000ns;
      `uvm_error("SB", $sformatf("%0d transactions still outstanding", pending_count))
    end
  join_any
  disable fork;
endtask

virtual function void phase_ready_to_end(uvm_phase phase);
  if (phase.get_name() == "run") begin
    phase.raise_objection(this);
    fork begin
      wait_for_scoreboard_drain();
      phase.drop_objection(this);
    end join_none
  end
endfunction
```

### Better architecture: callbacks, not paired blocking gets
```systemverilog
function void write_expected(txn exp);  expected_q.push_back(exp);  compare();  endfunction
function void write_actual  (txn act);  actual_q.push_back(act);    compare();  endfunction

function void compare();
  while (expected_q.size() > 0 && actual_q.size() > 0) begin
    txn exp = expected_q.pop_front();
    txn act = actual_q.pop_front();
    if (!exp.compare(act)) `uvm_error("SB", "mismatch")
  end
endfunction
```
Pass condition at `check_phase`: **expected outstanding == 0 AND unexpected actual == 0**.

> **Interview answer:** I use blocking `get()` for a straightforward producer-consumer scoreboard, `try_get()` when polling several independent streams. A blocking get can wait forever if a stream stops, so I track outstanding transactions, add a drain timeout, and check leftovers in `check_phase` before declaring pass.

---

## 4. Subscriber & analysis connections (from OneNote p.25)

```systemverilog
class cov_sub extends uvm_subscriber #(txn);
  `uvm_component_utils(cov_sub)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function void write(txn t);           // the ONLY thing you implement
    // sample coverage
  endfunction
endclass

// env connect_phase
mon.ap.connect(sub.analysis_export);            // ✅ analysis_export – NOT analysis_imp
```
**Why `analysis_export`?** `uvm_subscriber` already has an implementation (`analysis_imp`) built in and exposes it as `analysis_export`.

**Note from your page:** a `write()` **function cannot block** → you cannot call `fifo.get()` (a task) inside it. Blocking consumers belong in `run_phase`.

| Port type | Who has it | Connect as |
|---|---|---|
| `uvm_analysis_port` | monitor (producer, 1→N broadcast) | `ap.connect(x)` |
| `uvm_analysis_imp` | scoreboard implementing `write()` | target |
| `uvm_analysis_export` | subscriber / analysis FIFO | target |
| `uvm_tlm_analysis_fifo` | buffer between monitor & blocking consumer | `ap.connect(f.analysis_export)` / `f.get()` |
