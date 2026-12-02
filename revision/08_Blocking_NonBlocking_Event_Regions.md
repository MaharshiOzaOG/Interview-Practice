# 08 · Blocking vs Nonblocking Assignments & Event Regions

> Builds on the short table in [07](07_SV_Scheduling_ForkJoin.md). This doc goes deeper: how one time slot runs, and 20 predict-the-output problems.

[← Index](README.md)

---

## 1. One time slot, step by step

```
             ┌──────────────────────────────────────────────┐
 Preponed ──►│ ACTIVE  ◄──┐                                  │
 (sample     │   │        │ loop until Active, Inactive and   │
  for SVA)   │   ▼        │ NBA are all empty                 │
             │ INACTIVE ──┤                                  │
             │   │        │                                  │
             │   ▼        │                                  │
             │ NBA ───────┘                                  │
             └──────────────────────────────────────────────┘
                 ▼
             Observed  (evaluate concurrent assertions)
                 ▼
             Reactive  (program blocks, assertion action blocks)  ── may loop back to Active
                 ▼
             Postponed ($strobe, $monitor – read-only, final values)
```

| Region | What runs there |
|---|---|
| **Preponed** | values are **sampled** for concurrent assertions and clocking-block inputs |
| **Active** | `always`/`initial` code, blocking `=`, continuous `assign`, **RHS evaluation of `<=`**, `$display` |
| **Inactive** | code resumed after `#0` |
| **NBA** | **LHS update of every `<=`** scheduled this time step |
| **Observed** | concurrent assertions evaluated (with Preponed values) |
| **Reactive** | `program` block code, assertion pass/fail action blocks |
| **Postponed** | `$strobe`, `$monitor` — after everything has settled |

**Key rule:** when the NBA region updates a variable, every process sensitive to it wakes up → **back to Active**. A time step can loop Active → NBA → Active many times before time moves on.

---

## 2. Blocking vs nonblocking in one picture

```systemverilog
// Blocking
a = b;      // read b, write a, NOW. The next line already sees the new a.
c = a;

// Nonblocking
a <= b;     // read b now, write a LATER (NBA)
c <= a;     // reads the OLD a
```

| | `=` blocking | `<=` nonblocking |
|---|---|---|
| RHS evaluated | Active | Active |
| LHS updated | **immediately** (Active) | **NBA region** |
| Next statement sees new value? | yes | no |
| Use for | combinational logic, TB procedural code | **sequential (clocked) logic** |

### The two coding rules
1. **Sequential logic → `<=`**. **Combinational logic → `=`**.
2. **Never mix `=` and `<=` on the same variable**, and never assign the same variable from two `always` blocks.

---

## 3. Why `<=` removes the race

```systemverilog
always @(posedge clk) q1 = d;      // ❌ race
always @(posedge clk) q2 = q1;     //    q2 gets OLD or NEW q1, depending on which block runs first
```
```systemverilog
always @(posedge clk) q1 <= d;     // ✅ both RHS read OLD values in Active,
always @(posedge clk) q2 <= q1;    //    both LHS update together in NBA → a true 2-flop shift register
```

---

## 4. Practice problems

Write the output down first, then check the answer. Assume all variables start at 0 unless stated otherwise.

### P1 – swap
```systemverilog
initial begin
  a = 1; b = 2;
  a = b; b = a;
  $display("a=%0d b=%0d", a, b);
end
```
<details><summary>Answer</summary>

`a=2 b=2`. Blocking: `a` becomes 2 first, then `b` copies the new `a`.
</details>

### P2 – swap with `<=`
```systemverilog
initial begin
  a = 1; b = 2;
  a <= b; b <= a;
  #1 $display("a=%0d b=%0d", a, b);
end
```
<details><summary>Answer</summary>

`a=2 b=1`: a real swap. Both RHS are read before either LHS changes.
</details>

### P3 – `$display` right after `<=` ⭐
```systemverilog
initial begin
  a = 5;
  a <= 10;
  $display("display a=%0d", a);
  $strobe ("strobe  a=%0d", a);
end
```
<details><summary>Answer</summary>

`display a=5`, then `strobe  a=10`.
`$display` runs in Active, before NBA. `$strobe` runs in Postponed, after NBA.
</details>

### P4 – `#0` vs NBA
```systemverilog
initial begin
  a = 1;
  a <= 2;
  #0 $display("after #0: a=%0d", a);
  #1 $display("after #1: a=%0d", a);
end
```
<details><summary>Answer</summary>

`after #0: a=1`, then `after #1: a=2`.
`#0` resumes in **Inactive**, which comes **before** NBA in the same time slot.
</details>

### P5 – shift register written with `=`
```systemverilog
always @(posedge clk) begin
  q1 = d;
  q2 = q1;
  q3 = q2;
end
```
How many flops does synthesis produce?
<details><summary>Answer</summary>

**One flop.** `q1`, `q2` and `q3` all get `d` in the same cycle. With `<=`, you get 3 flops (a real shift register).
</details>

### P6 – same, reversed order with `=`
```systemverilog
always @(posedge clk) begin
  q3 = q2;
  q2 = q1;
  q1 = d;
end
```
<details><summary>Answer</summary>

**3 flops.** This works because each line reads the value before it is overwritten. It's fragile, so use `<=`.
</details>

### P7 – two `<=` to the same variable
```systemverilog
always @(posedge clk) begin
  a <= 1;
  a <= 2;
end
```
<details><summary>Answer</summary>

`a = 2`. NBA updates are applied **in the order they were scheduled** within one process, so the last one wins. (Used for "default then override" coding.)
</details>

### P8 – two always blocks, same variable
```systemverilog
always @(posedge clk) a <= 1;
always @(posedge clk) a <= 2;
```
<details><summary>Answer</summary>

**Unpredictable (race).** The order between processes is not defined. Synthesis reports multiple drivers.
</details>

### P9 – blocking counter seen by another block
```systemverilog
always @(posedge clk) cnt = cnt + 1;
always @(posedge clk) $display("cnt=%0d", cnt);
```
<details><summary>Answer</summary>

**Race.** The output may show the old or new `cnt`. With `cnt <= cnt + 1`, the display always shows the **old** value.
</details>

### P10 – NBA wakes up combinational logic ⭐
```systemverilog
always @(posedge clk) a <= b;
assign y = a & c;
always @(y) $display("%0t y=%0d", $time, y);
```
In which region does `y` change, and how many times does Active run in that time step?
<details><summary>Answer</summary>

`a` updates in NBA. That wakes the `assign` → **back to Active** → `y` updates → the `always @(y)` block runs. Active runs **twice** (at least) in that time step.
</details>

### P11 – mixing in combinational logic
```systemverilog
always @(*) begin
  tmp <= a & b;
  y   =  tmp | c;
end
```
What's wrong?
<details><summary>Answer</summary>

`y` uses the **old** `tmp`, because `tmp` only updates in NBA. The block re-triggers when `tmp` changes, so it settles eventually, but simulation and synthesis can mismatch. Use `=` for both lines.
</details>

### P12 – `$monitor`
```systemverilog
initial $monitor("%0t a=%0d", $time, a);
initial begin
  a = 1; a = 2; a = 3;
  #5 a <= 4;
end
```
<details><summary>Answer</summary>

It prints `0 a=3` and `5 a=4`. `$monitor` prints once per time step in Postponed, showing the final value only.
</details>

### P13 – intra-assignment delay
```systemverilog
initial begin
  a = 1;
  b = #5 a;        // blocking
  a = 2;
end
```
<details><summary>Answer</summary>

`b = 1` at time 5. The RHS is sampled at time 0, the process **waits** 5, then assigns. `a = 2` also happens at time 5.
</details>

### P14 – intra-assignment delay with `<=` ⭐
```systemverilog
initial begin
  a = 1;
  b <= #5 a;       // nonblocking
  a = 2;
end
```
<details><summary>Answer</summary>

`b = 1` at time 5, but `a = 2` happens at **time 0**: the process does **not** wait. This is how you model transport delay.
</details>

### P15 – clock generated with `=` and a flop
```systemverilog
initial begin clk = 0; forever #5 clk = ~clk; end
always @(posedge clk) q <= d;
initial begin d = 0; #10 d = 1; end      // changes exactly on the clock edge
```
What does `q` get at time 10?
<details><summary>Answer</summary>

**Race:** at time 10 both the clock edge and `d = 1` happen in Active. Depending on order, `q` gets 0 or 1. This is why TB stimulus should be driven with `<=`, away from the edge, or through a **clocking block**.
</details>

### P16 – clocking block fix
```systemverilog
clocking cb @(posedge clk);
  default input #1step output #2;
  output d;
  input  q;
endclocking
```
Why does this remove the P15 race?
<details><summary>Answer</summary>

Inputs are sampled at `#1step`, the Preponed value just before the edge. Outputs are driven 2 time units **after** the edge. So TB and DUT never touch the same edge in the same region.
</details>

### P17 – concurrent assertion vs NBA
```systemverilog
always @(posedge clk) req <= 1;
assert property (@(posedge clk) req);
```
Does the assertion pass on the first edge where `req` is set?
<details><summary>Answer</summary>

**No, it fails on that edge.** The assertion uses the **Preponed** value of `req` (0). It sees `req = 1` on the **next** edge.
</details>

### P18 – event ordering inside one block
```systemverilog
initial begin
  a <= 1;
  $display("1: a=%0d", a);
  #0;
  $display("2: a=%0d", a);
  #0;
  $display("3: a=%0d", a);
end
```
<details><summary>Answer</summary>

`1: a=0`, `2: a=0`, `3: a=0`, then `a` becomes 1. Each `#0` lands in the Inactive region, and the simulator moves to NBA only when Active and Inactive are **both empty**. Every `#0` here adds new Inactive work, so NBA keeps getting postponed until the block stops issuing `#0`. A `#1` would show 1.
</details>

### P19 – `program` block vs module
```systemverilog
module dut;   always @(posedge clk) q <= d;  endmodule
program test; initial @(posedge clk) $display("q=%0d", dut.q); endprogram
```
Which value of `q` does the program see?
<details><summary>Answer</summary>

The **new** value. Program code runs in the **Reactive** region, after NBA has updated `q`. (This is why `program` blocks were introduced: to avoid TB/DUT races.)
</details>

### P20 – interview explain-it question ⭐
*"Why do we use `<=` in sequential logic and `=` in combinational logic?"*
<details><summary>Model answer</summary>

With `<=`, every flop reads its inputs in the Active region and all of them update together in NBA, just like real flops sampling on the same edge, so the order between `always` blocks doesn't matter. In combinational logic I want each line to see the result of the previous line immediately, so I use `=`. Mixing them causes simulation/synthesis mismatches or races.
</details>

---

## 5. One-line summary to memorise

> **RHS in Active, LHS in NBA. `$display` sees old, `$strobe` sees new. `#0` comes before NBA. Assertions sample in Preponed. Programs and clocking blocks keep the TB out of the DUT's way.**
