# 07 · SV Scheduling Regions, Races, fork/join

> Sources: OneNote *EAXI* pp.18, 23, 29, 35; *Factory reg … fork join* page (fork-join loop questions).

[← Index](README.md)

---

## 1. One time slot

```
Preponed → Active → Inactive → NBA → Observed → Reactive → Postponed
 sample    =, RHS     #0        <=     assertion   program/    $strobe
 (SVA)     of <=,               LHS    evaluate    TB code     $monitor
           $display            update
```

### 30-second revision ⭐
| Thing | Region |
|---|---|
| Blocking `=` | evaluate + update in **Active** |
| Nonblocking `<=` | RHS in **Active**, LHS update in **NBA** |
| Concurrent assertion | **sample in Preponed**, **evaluate in Observed** |
| `#0` | **Inactive** |
| `$display` | **Active** |
| `$strobe` / `$monitor` | **Postponed** (final values) |

---

## 2. Classic race

```systemverilog
always @(posedge clk) a = b;
always @(posedge clk) c = a;      // c gets OLD or NEW a? → depends on process order = RACE
```
Fix: use `<=` in sequential logic — both RHS read old values in Active, updates happen together in NBA.

---

## 3. fork / join variants

| Construct | Parent continues when… |
|---|---|
| `join` | **all** children finish |
| `join_any` | **first** child finishes (others keep running!) |
| `join_none` | immediately |
| `wait fork` | all children spawned by this process finish |
| `disable fork` | kills all children of this process |

### Trap: `join_any` leaves the loser alive
```systemverilog
fork
  wait_for_dispense();
  wait_for_refund();
join_any
disable fork;                        // ✅ kill the losing thread
```

### Timeout pattern
```systemverilog
fork
  begin  fifo.get(tr);  end
  begin  #100ns; `uvm_error("TIMEOUT", "no txn")  end
join_any
disable fork;
```
⚠ `disable fork` kills **all** child threads of the current process, not just this fork — wrap it in an extra `fork begin … end join` if other threads must survive.

---

## 4. fork inside a loop (from your notes) ⭐

### Q1 – loop variable captured by reference
```systemverilog
initial begin
  for (int i = 0; i < 5; i++)
    fork
      thread(i);
    join_none
  wait fork;
end
task automatic thread(int index);  $display("thread index: %0d", index);  endtask
```
**Output:** `5 5 5 5 5` — `join_none` threads only start when the parent blocks (`wait fork`), by which time the loop has finished and `i == 5`. All five threads see the same `i`.

### Q2 – add `#1` inside the loop
```systemverilog
for (int i = 0; i < 5; i++) begin
  fork  thread(i);  join_none
  #1;                               // parent blocks → the child runs NOW
end
```
**Output:** `0 1 2 3 4` — each thread executes before `i` changes.

### Q3 – the correct fix: `automatic` copy per iteration
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int sample = i;         // ⭐ new variable each iteration
  fork  thread(sample);  join_none
end
wait fork;
```
**Output:** `0 1 2 3 4` (order may vary).

> **20 variations with box diagrams:** [07b, fork in a loop](07b_Fork_In_Loop_Cases.md)
Your note: without `automatic`, a single `int sample;` declared in the loop is **one static variable** → all threads print `4` (last value assigned).

---

## 5. DV interview problem: vending machine (everything in one question)

**Spec:** coins 5/10/25 (`coin_valid`, `coin_value`), `select`, `cancel`, `reset`; price 30; DUT answers in 1–5 cycles with `dispense`, `change_valid`, `refund_valid`; coins arriving while busy belong to the **next** transaction.

| Topic | What to say |
|---|---|
| Environment | input monitor (coin/select/cancel), output monitor (dispense/change/refund), scoreboard with reference model, coverage, SVA |
| Reference model | keep `current_credit` and `next_credit` — inputs keep arriving while the output is pending |
| fork/join | monitor inputs and delayed outputs in **parallel** threads |
| Assertions | see [04 §2](04_SVA_Assertions.md#2-vending-machine-assertions-design-review-style) |
| Races | coin + select same cycle, cancel + select same cycle → **spec must define priority**; don't invent behaviour |
| Coverage | coin sequences, credit ≥ / < price, cancel while busy, reset at each state |

```systemverilog
// reference model sketch
always @(posedge clk) begin
  if (coin_valid) begin
    if (!busy) current_credit += coin_value;
    else       next_credit    += coin_value;    // belongs to the next purchase
  end
end
```
