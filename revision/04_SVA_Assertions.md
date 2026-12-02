# 04 · SystemVerilog Assertions (SVA)

> Sources: OneNote Leet Silicon SVA Q38–Q49 (EAXI p.13, p.19), vending-machine problem (EAXI pp.30–41).
> Handwriting on these pages was small; properties are rewritten cleanly — check against your intent.

[← Index](README.md)

---

## 0. Cheat sheet

| Syntax | Meaning |
|---|---|
| `a \|-> b` | overlapping: if `a` this cycle, `b` **same** cycle |
| `a \|=> b` | non-overlapping: `b` **next** cycle (= `a \|-> ##1 b`) |
| `##N` / `##[m:n]` | delay N / between m and n cycles |
| `##[1:$]` | eventually (unbounded) |
| `b[*N]` | `b` true N consecutive cycles |
| `$rose(x)` `$fell(x)` `$stable(x)` | edge / no-change vs previous sample |
| `$past(x, N)` | value N cycles ago |
| `disable iff (rst)` | abort while reset |
| `throughout`, `until`, `s_until` | condition holds across a sequence |

Concurrent assertions **sample in Preponed**, **evaluate in Observed** (see [07](07_SV_Scheduling_ForkJoin.md)).

---

## 1. Questions from your notes

### Q38 – when `valid` is high, `data` must be known
```systemverilog
property p_valid_data;
  @(posedge clk) disable iff (reset)
    valid |-> !$isunknown(data);
endproperty
a_valid_data: assert property (p_valid_data);
```

### Q – while enabled, data must stay stable
```systemverilog
assert property (@(posedge clk) enable |-> $stable(data));
```

### Q – capture-and-compare using a local variable
```systemverilog
property p_hold;
  int temp;
  @(posedge clk) (enable, temp = data) |=> (data == temp);
endproperty
// equivalent without local var:
assert property (@(posedge clk) enable |=> data == $past(data, 1));
```

### Q39 – after reset, counter must be 0
```systemverilog
assert property (@(posedge clk) $fell(reset) |-> count == 0);
```
Note from your page: `disable iff (reset)` turns the check **off** during reset — so a "value during/after reset" check must **not** use `disable iff` on the same signal.

### Q41 – output of a mux / function of past inputs
```systemverilog
assert property (@(posedge clk) disable iff (rst)
  out == ($past(a, 1) + $past(b, 1)));                  // registered adder
```

### Q42 – E1 must be followed by E2 within 0–5 cycles
```systemverilog
assert property (@(posedge clk) E1 |-> ##[0:5] E2);
```

### Q44 – after `enable`, signal must go high within … / stay high
```systemverilog
assert property (@(posedge clk) $rose(enable) |-> ##[1:3] ack);
assert property (@(posedge clk) enable |-> sig[*4]);     // high 4 consecutive cycles
```

### Q45 – reset clears the counter within 2 cycles
```systemverilog
assert property (@(posedge clk) $rose(reset) |-> ##[0:2] (count == 0));
```

### Q48 – "Event 1 precedes Event 2" ⭐
```systemverilog
// event2 must never happen unless event1 has happened before it
assert property (@(posedge clk) event2 |-> event1_seen);     // with a flag set by event1

// pure SVA form: event2 is not allowed until event1
assert property (@(posedge clk) $rose(start) |-> !event2 until event1);
```
Your note: `event1 |-> ##[0:$] event2` and `event2 |-> $past(event1)` are **both incomplete** — the first says "1 is followed by 2", not "2 never comes before 1"; the second only looks one cycle back.

### Q49 – pulse width / `$past` window
```systemverilog
assert property (@(posedge clk) $rose(req) |-> req[*2:4] ##1 !req);   // high 2–4 cycles
```

---

## 2. Vending-machine assertions (design-review style)

```systemverilog
// 1. never dispense without enough credit (often easier as a procedural check)
// 2. select with credit >= 30 eventually dispenses (1–5 cycle latency)
a_disp:   assert property (@(posedge clk) disable iff (rst)
            (select && credit >= 30) |-> ##[1:5] dispense);
// 3. select with insufficient credit never dispenses
a_nodisp: assert property (@(posedge clk) disable iff (rst)
            (select && credit < 30) |-> ##[1:5] !dispense);
// 4. cancel eventually refunds
a_refund: assert property (@(posedge clk) disable iff (rst) cancel |-> ##[1:5] refund_valid);
// 5. dispense and refund never together
a_mutex:  assert property (@(posedge clk) !(dispense && refund_valid));
// 6. change only with a purchase
a_change: assert property (@(posedge clk) change_valid |-> dispense);
// 7. reset clears outputs
a_rst:    assert property (@(posedge clk) rst |=> !dispense && !refund_valid && !change_valid);
```

**Race question:** `coin_valid` and `select` in the same cycle — does the coin count? **The spec must decide** (coin-first or select-first); the scoreboard and assertions must use the same rule as the RTL. Same for `cancel` + `select` in one cycle.

---

## 3. Immediate vs concurrent

```systemverilog
always @(posedge clk) assert (fifo_cnt <= DEPTH) else $error("overflow");  // immediate
assert property (@(posedge clk) push && full |-> 0);                          // concurrent
```
Immediate = procedural, checks *now*. Concurrent = clocked, temporal, sampled in Preponed.
