# 02 · UVM TLM FIFO: put / get / peek, try_*, can_*, Analysis FIFO

> Sources: your pasted TLM notes, OneNote (AXI SB p.25 – `uvm_tlm_analysis_fifo`, subscriber note).
> Practice with full testbench code: [05b · Q067–Q076](05b_UVM_TB_Practice_067_076.md).

[← Index](README.md)

<br>

### How to read this page

> [!CAUTION]
> **Red box = bad code.** It compiles, but it hangs, races, or gives a false pass/fail.

> [!TIP]
> **Green box = good code.** The fix, with the reason it works.

> [!NOTE]
> **Blue box = the idea in one paragraph** — what you'd say in an interview.

Each problem follows the same order: **setup → what happens step by step → why it's a problem → ❌ bad → ✅ good → why the fix works.**

<br>

---

## 1. Mental model

```
                 put()  waits if FULL               get()  waits if EMPTY, removes
 Producer ───────────────────────►  [ A | B | C ]  ───────────────────────► Consumer
                                       ▲
                                       └── peek() waits if EMPTY, does NOT remove
```

<br>

| Method | Function or task? | Blocks? | Removes the item? | Returns |
|---|---|---|---|---|
| `put(t)` | task | yes, while **full** | – (adds) | – |
| `get(t)` | task | yes, while **empty** | **yes** | item in `t` |
| `peek(t)` | task | yes, while **empty** | no | copy of the handle |
| `try_put(t)` | function | never | – | `1` = added, `0` = full |
| `try_get(t)` | function | never | yes, if it got one | `1` = got one, `0` = empty |
| `try_peek(t)` | function | never | no | `1` / `0` |
| `can_put()` / `can_get()` / `can_peek()` | function | never | no | only **asks** |
| `used()` / `is_empty()` / `is_full()` / `size()` | function | never | no | status |
| `flush()` | function | never | removes **all** | – |

> **Memory trick:** `put/get/peek` = act and **WAIT** · `try_*` = act, **never wait** · `can_*` = only **ASK**.

<br>

### FIFO sizes — know these defaults ⭐

| Class | Constructor | Default depth | Can `put` block? |
|---|---|---|---|
| `uvm_tlm_fifo #(T)` | `new(name, parent, size = 1)` | **1** | yes |
| `uvm_tlm_fifo #(T)` with `size = 0` | `new("f", this, 0)` | **unbounded** | no |
| `uvm_tlm_analysis_fifo #(T)` | `new(name, parent)` | **unbounded** (always) | never |

> [!WARNING]
> A plain `uvm_tlm_fifo` with the default constructor holds **one** item. A second `put()` blocks until someone does `get()`. People forget this and think the producer is "stuck".

<br>

### `peek` vs `get` in one picture

```
 FIFO = [A B C]   peek(x) → x = A    FIFO = [A B C]   (unchanged)
 FIFO = [A B C]   get(x)  → x = A    FIFO = [B C]     (A removed)
```

> [!NOTE]
> `peek` gives you the **same handle** as the item still in the FIFO. If you modify `x.addr` after a peek, you also modify the object that the next `get` returns.

<br>

---

## 2. Problems, fully worked

<br>

### Q1 · Depth-2 FIFO, three puts

**Setup:** `uvm_tlm_fifo #(txn) fifo = new("fifo", this, 2);`

```systemverilog
fork
  begin fifo.put(A); fifo.put(B); fifo.put(C); $display("%0t Producer done", $time); end
  begin #10; fifo.get(x); $display("%0t Got %s", $time, x.name); end
join
```

**Step by step**

| Time | Producer | Consumer | FIFO |
|---|---|---|---|
| 0 | `put(A)` ✔ | waiting `#10` | `[A]` |
| 0 | `put(B)` ✔ | | `[A B]` ← full |
| 0 | `put(C)` **blocks** | | `[A B]` |
| 10 | | `get(x)` → A | `[B]` |
| 10 | `put(C)` completes → **"Producer done"** | prints "Got A" | `[B C]` |

**Answer:** both messages at time 10, final FIFO `[B C]`. No bug — this is **back-pressure working as designed**.

<br>

---

### Q2 · Peek twice, then get

```systemverilog
fifo.put(A);
fifo.peek(x);
fifo.peek(y);
fifo.get(z);
```

**Answer:** `x`, `y` and `z` are **all the same handle** (A). FIFO ends empty. `peek` never removes, so the item stays until `get`.

<br>

---

### Q3 · `can_get()` then `get()` — is it safe? ⭐

**Setup:** two consumer threads, the FIFO holds **one** item.

**Step by step**

| Step | Consumer 1 | Consumer 2 | FIFO |
|---|---|---|---|
| 1 | `can_get()` → 1 | | `[A]` |
| 2 | (time slice ends) | `can_get()` → 1 | `[A]` |
| 3 | | `get()` → A | `[]` |
| 4 | `get()` → **blocks forever** | | `[]` |

**Why it's a problem:** checking and taking are **two separate steps**. Anything can happen in between. Consumer 1 decided based on old information.

> [!CAUTION]
> **❌ Bad — check-then-act race**
> ```systemverilog
> if (fifo.can_get())
>   fifo.get(tr);          // may block: someone else took the item after the check
> ```

> [!TIP]
> **✅ Good — check and take in one call**
> ```systemverilog
> if (fifo.try_get(tr))     // atomic: either you got it, or you didn't
>   process(tr);
> else
>   // nothing there – do something else, don't wait
> ```
> **✅ Even better — only one thread consumes from a FIFO.** If several workers need the data, one dispatcher thread does `get()` and hands items out (see Q6).

**Why the fix works:** `try_get` is a single function call that runs in zero time, so no other thread can run between "is there an item?" and "take it".

<br>

---

### Q4 · Two consumers, one item

```systemverilog
// FIFO = [A]
fork
  fifo.get(t1);
  fifo.get(t2);
join
```

**What happens:** one thread gets A, the other **blocks**, and the `join` waits for it forever. **Which** thread wins is **not defined** by the language — it can change between simulators or even after a code change.

> [!CAUTION]
> **❌ Bad** — the test hangs and the winner is random.

> [!TIP]
> **✅ Good** — use `join_any` + `disable fork` if you only need one result, or make sure the producer puts one item per consumer.

<br>

---

### Q5 · Two consumers using `peek`

`fork fifo.peek(t1); fifo.peek(t2); join` with FIFO = `[A]` → **both** get A, FIFO still `[A]`, no hang.
Peek is safe to share because nobody removes anything. The danger comes when someone decides to `get` based on a peek (Q6).

<br>

---

### Q6 · Peek, then conditional get (two consumers, each wants its own ID) ⭐

**Setup:** consumer X wants `id == 5`, consumer Y wants `id == 7`. FIFO = `[id5, id7]`.

> [!CAUTION]
> **❌ Bad — each consumer peeks and only takes "its" item**
> ```systemverilog
> // consumer X
> forever begin
>   fifo.peek(t);
>   if (t.id == 5) fifo.get(t);     // otherwise: loop and peek again
> end
> // consumer Y – same, with id == 7
> ```

**Step by step — what goes wrong**

| Problem | Explanation |
|---|---|
| 1. **Busy loop** | Y peeks id5, it's not 7, loops, peeks id5 again **without time advancing** → the simulator hangs at that time step |
| 2. **Head-of-line blocking** | id7 sits behind id5. If X is slow (or never comes), Y can never reach id7 |
| 3. **Race** | X and Y may both peek id5; if two items have the same ID, X can take the wrong one (same issue as Q3) |

> [!TIP]
> **✅ Good — one dispatcher gets everything and routes by ID**
> ```systemverilog
> mailbox #(txn) per_id[int];             // one inbox per consumer ID
>
> task dispatcher();                       // the ONLY thread that touches the FIFO
>   txn t;
>   forever begin
>     fifo.get(t);                         // blocking – waits for real data, no busy loop
>     if (!per_id.exists(t.id)) per_id[t.id] = new();
>     void'(per_id[t.id].try_put(t));      // unbounded mailbox → never fails
>   end
> endtask
>
> task consumer(int my_id);
>   txn t;
>   wait (per_id.exists(my_id));
>   forever begin
>     per_id[my_id].get(t);                // waits for MY items only
>     process(t);
>   end
> endtask
>
> // start them:  fork dispatcher(); consumer(5); consumer(7); join
> ```

**Why the fix works:** only one thread removes items from the FIFO, so there's no race; each consumer waits on its **own** queue, so nobody is stuck behind someone else's item; `get` blocks, so there's no zero-time loop.

<br>

---

### Q7 · Depth 0

```systemverilog
uvm_tlm_fifo #(txn) f = new("f", this, 0);   // 0 = UNBOUNDED
```

`put()` **never** blocks. Good for a scoreboard input, where you must never stall the monitor.

> [!WARNING]
> Unbounded means **memory can grow without limit**. If one side stops consuming (scoreboard bug, DUT hang), the FIFO grows silently. Always check `used()` at the end of the test (Q8) and optionally warn when it passes a threshold:
> ```systemverilog
> if (f.used() > 1000) `uvm_warning("SB", "FIFO > 1000 items – consumer stuck?")
> ```

<br>

---

### Q8 · Blocking scoreboard: hangs or false pass ⭐⭐

> [!CAUTION]
> **❌ Bad — the usual first version**
> ```systemverilog
> task run_phase(uvm_phase phase);
>   forever begin
>     expected_fifo.get(exp);
>     actual_fifo.get(act);      // waits here if the DUT drops a transaction
>     compare(exp, act);
>   end
> endtask
> ```

**Two ways this fails**

| Scenario | What happens | Result |
|---|---|---|
| DUT drops transaction #10. The test sequence finishes and drops its objection | `run_phase` ends; the scoreboard is still blocked in `actual_fifo.get()` and is simply killed | **False PASS** ❌ — no error printed anywhere |
| You "fix" it by raising an objection in the scoreboard until `actual` arrives | `actual` never arrives | **Simulation hangs** until the global timeout |

**What a correct scoreboard needs — three pieces**

| Piece | Purpose |
|---|---|
| 1. **Count what is outstanding** | know if something is still missing |
| 2. **Don't let the test end too early, but not forever either** | keep `run_phase` alive while items are pending, with a **timeout** |
| 3. **Check leftovers in `check_phase`** | anything still in the FIFOs or queues = error |

> [!TIP]
> **✅ Good — FIFO scoreboard with drain + timeout + leftover check**
> ```systemverilog
> class sb extends uvm_scoreboard;
>   `uvm_component_utils(sb)
>   uvm_tlm_analysis_fifo #(txn) expected_fifo, actual_fifo;
>   int unsigned compared;
>   time         drain_timeout = 1us;
>
>   function new(string name, uvm_component parent);
>     super.new(name, parent);
>     expected_fifo = new("expected_fifo", this);
>     actual_fifo   = new("actual_fifo",   this);
>   endfunction
>
>   // 1. normal compare loop
>   task run_phase(uvm_phase phase);
>     txn exp, act;
>     forever begin
>       expected_fifo.get(exp);
>       actual_fifo.get(act);
>       if (!exp.compare(act)) `uvm_error("SB", $sformatf("exp=%s act=%s", exp.sprint(), act.sprint()))
>       compared++;
>     end
>   endtask
>
>   // 2. when everyone else wants to end run_phase, hold it open until the FIFOs drain (or time out)
>   bit drain_started;
>   function void phase_ready_to_end(uvm_phase phase);
>     if (phase.get_imp() != uvm_run_phase::get()) return;
>     if (drain_started) return;                       // this callback can be called more than once
>     if (expected_fifo.is_empty() && actual_fifo.is_empty()) return;
>     drain_started = 1;
>     phase.raise_objection(this, "SB draining");
>     fork begin
>       fork
>         wait (expected_fifo.is_empty() && actual_fifo.is_empty());
>         #(drain_timeout);
>       join_any
>       disable fork;                                  // safe: inside its own fork begin…end
>       phase.drop_objection(this, "SB drained / timed out");
>     end join_none
>   endfunction
>
>   // 3. anything left = missing or extra transactions
>   function void check_phase(uvm_phase phase);
>     if (expected_fifo.used())
>       `uvm_error("SB", $sformatf("%0d expected never got an actual (DUT dropped them)", expected_fifo.used()))
>     if (actual_fifo.used())
>       `uvm_error("SB", $sformatf("%0d actual had no expected (DUT made extra)", actual_fifo.used()))
>   endfunction
> endclass
> ```

**Why the fix works**

```
 test drops objection ─► UVM asks: "ready to end?" ─► phase_ready_to_end()
                                                         │
                         FIFOs empty? ── yes ──► end now │
                                         no                ▼
                          raise objection, wait for   EMPTY  or  TIMEOUT
                                                         │
                                                  drop objection → run ends
                                                         │
                                       check_phase: leftovers → uvm_error  (no false pass)
```

- The dropped transaction no longer causes a false pass: `check_phase` sees `expected_fifo.used() == 1` and reports it.
- It can't hang: the timeout ends the wait.

> [!NOTE]
> **Simpler alternative:** `phase.phase_done.set_drain_time(this, 1us);` in the test. After the last objection drops, UVM waits a fixed 1 µs. Easy, but it always waits the full time and isn't tied to the scoreboard's actual state. Still needs the `check_phase` leftover check.

<br>

---

### Q9 · Out-of-order DUT with an in-order FIFO scoreboard ⭐

**Setup:** sent `id1, id2`. DUT returns `id2, id1` (legal for this DUT).

| expected_fifo | actual_fifo | In-order compare |
|---|---|---|
| id1 | id2 | ❌ mismatch (false) |
| id2 | id1 | ❌ mismatch (false) |

**Why it's a problem:** a FIFO pairs by **position**. The DUT is allowed to reorder, so position means nothing. Both errors are false.

> [!CAUTION]
> **❌ Bad** — paired `get()` from two FIFOs (Q8 code) for an out-of-order DUT.

> [!TIP]
> **✅ Good — match by ID, not by position. No FIFO needed; `write()` callbacks are enough.**
> ```systemverilog
> `uvm_analysis_imp_decl(_exp)
> `uvm_analysis_imp_decl(_act)
>
> txn exp_by_id[int][$];                 // ID → queue (same ID stays in order, e.g. AXI)
> txn act_by_id[int][$];                 // actual that arrived before its expected
>
> function void write_exp(txn t);
>   if (act_by_id.exists(t.id)) begin    // actual already waiting
>     check(t, act_by_id[t.id].pop_front());
>     if (!act_by_id[t.id].size()) act_by_id.delete(t.id);
>   end
>   else exp_by_id[t.id].push_back(t);
> endfunction
>
> function void write_act(txn t);
>   if (exp_by_id.exists(t.id)) begin
>     check(exp_by_id[t.id].pop_front(), t);
>     if (!exp_by_id[t.id].size()) exp_by_id.delete(t.id);
>   end
>   else act_by_id[t.id].push_back(t);  // arrived first – wait for expected
> endfunction
>
> function void check_phase(uvm_phase phase);
>   if (exp_by_id.size()) `uvm_error("SB", $sformatf("%0d IDs never answered", exp_by_id.size()))
>   if (act_by_id.size()) `uvm_error("SB", $sformatf("%0d IDs answered but never expected", act_by_id.size()))
> endfunction
> ```

**Why the fix works:** each actual looks up **its own ID**, so arrival order doesn't matter. The second dimension (`[$]`) keeps same-ID items in order. Full router and AXI versions: [05b Q067/Q068 and Part C](05b_UVM_TB_Practice_067_076.md).

<br>

---

### Q10 · `try_get` in a bare `forever` loop

> [!CAUTION]
> **❌ Bad — zero-time busy loop**
> ```systemverilog
> forever
>   if (fifo.try_get(tr)) process(tr);
> ```

**Why it's a problem:** when the FIFO is empty, `try_get` returns 0 immediately and the loop runs again **in the same time step**. Time never advances, so the producer never gets to run → the simulator **hangs** (100% CPU, time stuck).

> [!TIP]
> **✅ Good — option A: just block**
> ```systemverilog
> forever begin
>   fifo.get(tr);          // sleeps until data arrives
>   process(tr);
> end
> ```
> **✅ Good — option B: poll, but advance time every iteration** (when you watch several FIFOs)
> ```systemverilog
> forever begin
>   @(posedge vif.clk);                        // ⭐ time moves
>   while (fifo_a.try_get(a)) process_a(a);    // drain everything available this cycle
>   while (fifo_b.try_get(b)) process_b(b);
> end
> ```

**Rule:** every `forever` loop must contain something that **waits** (`get`, `@`, `#`, `wait`) on every path.

<br>

---

### Q11 · `get` with a timeout

> [!CAUTION]
> **❌ Bad — the plain version from the notes**
> ```systemverilog
> fork
>   begin fifo.get(tr); process(tr); end
>   begin #100ns; `uvm_error("TIMEOUT", "No transaction") end
> join_any
> disable fork;
> ```

**Two hidden problems**

| Problem | Explanation |
|---|---|
| 1. `disable fork` kills **too much** | It kills **all** child threads of the current process, including ones started earlier (e.g. a monitor loop forked before this code) |
| 2. Can't tell who won | After `join_any`, the code doesn't know if it got data or timed out |

> [!TIP]
> **✅ Good — isolated fork + a flag**
> ```systemverilog
> task automatic get_with_timeout(output txn tr, output bit ok, input time t_out);
>   ok = 0;
>   fork begin                              // ⭐ wrapper: disable fork only kills what's inside
>     fork
>       begin fifo.get(tr); ok = 1; end
>       #(t_out);
>     join_any
>     disable fork;
>   end join
> endtask
>
> // use
> get_with_timeout(tr, ok, 100ns);
> if (ok) process(tr);
> else    `uvm_error("TIMEOUT", "no transaction in 100ns")
> ```

**Why the fix works:** the outer `fork begin … end join` creates a new parent, so `disable fork` only kills the two inner threads. The `ok` flag tells the caller which branch finished.

<br>

---

### Q12 · Peek loop that never advances ⭐

> [!CAUTION]
> **❌ Bad — only consume the kind you want**
> ```systemverilog
> forever begin
>   fifo.peek(tr);
>   if (tr.kind == WRITE) begin
>     fifo.get(tr);
>     process_write(tr);
>   end
> end
> ```

**Step by step:** FIFO = `[READ, WRITE]`. `peek` → READ → not WRITE → loop → `peek` → **the same READ** (it was never removed) → loop … forever, in zero time. The WRITE behind it is never reached.

> [!TIP]
> **✅ Good — every path removes the item**
> ```systemverilog
> forever begin
>   fifo.get(tr);                          // always take it
>   case (tr.kind)
>     WRITE: process_write(tr);
>     READ : process_read(tr);             // or ignore it – but it's out of the FIFO
>   endcase
> end
> ```
> **Use `peek` only when the next action depends on the item AND that action will `get` it**, e.g. "peek, wait until the DUT is ready for this kind, then get".

<br>

---

### Q13 · Producer faster than consumer

**Setup:** `uvm_tlm_fifo` depth 4, producer `put`s every cycle, consumer `get`s every 3 cycles.

| Cycle | 0 | 1 | 2 | 3 | 4 | 5 | 6 | … |
|---|---|---|---|---|---|---|---|---|
| FIFO after | 1 | 2 | 3 | 3* | 4 | 4 (put blocks) | 4 | … |

\* consumer took one at cycle 3.

**Answer:** after a few cycles the FIFO is full and `put()` blocks → the producer slows to the consumer's rate (1 per 3 cycles). That's **back-pressure** — good in a driver path, **bad** in a monitor path (a monitor must never stall → use an analysis FIFO, Q15).

<br>

---

### Q14 · When `peek`, when `get`?

> [!NOTE]
> I use `get()` when the item moves to me and must leave the FIFO — that's almost always. I use `peek()` when I must look at the next item **before** I'm allowed to take it, for example waiting until the DUT can accept that type, and then I `get()` it. With more than one consumer I never use peek-then-get; I use one dispatcher thread (Q6).

<br>

---

### Q15 · Analysis FIFO — why it exists ⭐

**The problem it solves:**

```
 monitor ── ap.write(t) ──►  scoreboard.write(t)    ← FUNCTION: must return in zero time
                                                       cannot call get(), cannot @, cannot #
```

If the checker needs to **wait** (for the other side, a delay, a timeout), it can't do that inside `write()`.

> [!CAUTION]
> **❌ Bad — blocking call inside `write()`**
> ```systemverilog
> function void write(txn t);
>   actual_fifo.get(a);           // ❌ compile error: task called from a function
>   @(posedge vif.clk);           // ❌ compile error: timing control in a function
> endfunction
> ```

> [!TIP]
> **✅ Good — analysis FIFO in between, waiting happens in `run_phase`**
> ```systemverilog
> uvm_tlm_analysis_fifo #(txn) fifo;            // unbounded, never blocks the monitor
>
> // connect_phase (env)
> monitor.ap.connect(sb.fifo.analysis_export);  // the FIFO already contains write()
>
> // scoreboard
> task run_phase(uvm_phase phase);
>   forever begin
>     fifo.get(t);                              // allowed: run_phase is a task
>     // wait, delay, timeout – all allowed here
>   end
> endtask
> ```

**Why it works:** `fifo.analysis_export` has a built-in `write()` that just stores the item (zero time, never full), so the monitor is never blocked. The scoreboard reads at its own pace with blocking `get()`.

<br>

---

## 3. Choosing the scoreboard style

| Situation | Use | Why |
|---|---|---|
| In-order DUT, simple compare | analysis FIFO + `get` + `get` (Q8, with drain) | shortest code |
| Out-of-order DUT, match by ID | `imp` + `write_*` + associative array (Q9) | no position assumption |
| Need latency / timeout checks | analysis FIFO + `run_phase` + timeout (Q11) | waiting needs a task |
| Several independent streams | `try_get` + `@(posedge clk)` polling (Q10 B), or one `write_*` per stream | no stream blocks another |
| Coverage only | `uvm_subscriber`, `write()` → `cg.sample()` | no waiting needed |

<br>

### Callback scoreboard (no FIFO, no `run_phase`) — in-order version

```systemverilog
function void write_expected(txn exp);  expected_q.push_back(exp);  try_compare();  endfunction
function void write_actual  (txn act);  actual_q.push_back(act);    try_compare();  endfunction

function void try_compare();
  while (expected_q.size() && actual_q.size()) begin
    txn exp = expected_q.pop_front();
    txn act = actual_q.pop_front();
    if (!exp.compare(act)) `uvm_error("SB", "mismatch")
  end
endfunction
```

> [!WARNING]
> This is still **in order** (pairs by position). It doesn't hang (no blocking), but you still need a `check_phase` check: `expected_q.size() == 0 && actual_q.size() == 0`, otherwise a dropped transaction gives a false pass. And if items sit in the queues when the test ends, use the same drain idea as Q8 (wait until both queues are empty, with a timeout).

> [!NOTE]
> **Interview answer:** For a simple in-order scoreboard I use an analysis FIFO with blocking `get()` in `run_phase`. If the DUT can reorder, I match by ID in `write()` callbacks with associative arrays. Either way, I hold the run phase until the scoreboard is drained, with a timeout so it can't hang, and in `check_phase` I report anything left over, so a dropped transaction can't pass silently.

<br>

---

## 4. Subscriber and analysis connections (OneNote p.25)

```systemverilog
class cov_sub extends uvm_subscriber #(txn);
  `uvm_component_utils(cov_sub)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function void write(txn t);           // the ONLY thing you implement
    // sample coverage
  endfunction
endclass

// env connect_phase
mon.ap.connect(sub.analysis_export);
```

> [!CAUTION]
> **❌ Bad** — `mon.ap.connect(sub.analysis_imp);` — there's no member called `analysis_imp` in `uvm_subscriber`. Compile error.

> [!TIP]
> **✅ Good** — `mon.ap.connect(sub.analysis_export);` — `uvm_subscriber` declares its built-in imp under the name `analysis_export`; it calls your `write()`.

**Your note from the page:** `write()` is a function → it **can't block** → no `fifo.get()` inside it. Blocking consumers belong in `run_phase` (Q15).

<br>

| Port type | Who has it | Connect as |
|---|---|---|
| `uvm_analysis_port` | monitor (producer, 1 → N broadcast) | `ap.connect(target)` |
| `uvm_analysis_imp` | your class that implements `write()` | target |
| `uvm_analysis_export` | pass-through; also the name of the subscriber's built-in imp | target |
| `uvm_tlm_analysis_fifo` | buffer between monitor and a blocking consumer | `ap.connect(f.analysis_export)`, then `f.get()` |
