# 07b · fork inside a `for` loop: 20 cases with box diagrams

> Extends [07 §4](07_SV_Scheduling_ForkJoin.md#4-fork-inside-a-loop-from-your-notes-). Every case changes **one** thing: delay, where the variable is declared, where it is assigned, `automatic` vs `static`, or the task type.

[← Index](README.md)

---

## 0. Three rules that explain every case

| # | Rule | Consequence |
|---|---|---|
| R1 | A `join_none` child **does not run** until the parent **blocks** (`#`, `@`, `wait`, `wait fork`, or the parent ends). | A loop with no delay finishes **all 5 iterations** before any child runs. |
| R2 | The task **argument is evaluated when the child runs**, not when `fork` is executed. | `thread(i)` reads `i` at the moment the child starts. |
| R3 | There is **one** loop variable `i`. After the loop exits, `i == 5` (the value that failed `i < 5`). A **`static`** variable in the loop body is also **one box** shared by all iterations. An **`automatic`** variable gets a **new box every iteration**. | Children reading `i` or a static copy see the **last** value; children reading an automatic copy see **their own** value. |

Exception to R2: a variable declared **inside the `fork … join_none` block** with an initializer is initialized **by the parent, before the child is spawned** (IEEE 1800 §9.3.2).

Common helper used in all cases:
```systemverilog
task automatic thread(int index);
  $display("%0t thread index: %0d", $time, index);
endtask
```
All code sits in a `module` `initial` block (static context) unless stated otherwise.

### Diagram legend
```
┌───────┐
│ i = 2 │   a storage box (one variable in memory)
└───────┘
 C0 C1 …    child processes created by iteration 0, 1, …
 ▶          the moment children actually run
 ──►        "child reads this box"
```

---

## 1. Master timeline for the baseline (Case 1)

```
 time 0, parent process                                         children
 ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐  ┌──────────┐
 │ iter 0 │→ │ iter 1 │→ │ iter 2 │→ │ iter 3 │→ │ iter 4 │→ │ i++ → 5  │
 │ spawn  │  │ spawn  │  │ spawn  │  │ spawn  │  │ spawn  │  │ 5<5 fails│
 │  C0    │  │  C1    │  │  C2    │  │  C3    │  │  C4    │  │ loop END │
 └────────┘  └────────┘  └────────┘  └────────┘  └────────┘  └────┬─────┘
   i=0         i=1         i=2         i=3         i=4             │
   (C0 waits)  (C0,C1 wait) ...                                    ▼
                                                         ┌───────────────────┐
                                                         │ wait fork → parent│
                                                         │ BLOCKS  ▶ children│
                                                         │ run now           │
                                                         └─────────┬─────────┘
                                                                   ▼
                                                  ┌─────────┐
                    C0 ──┐                        │         │
                    C1 ──┤                        │  i = 5  │  one box
                    C2 ──┼──── all read ─────────►│         │
                    C3 ──┤                        └─────────┘
                    C4 ──┘
 Output: 5 5 5 5 5
```

---

## 2. The cases

### Group A — passing the loop variable `i` directly

#### Case 1 ⭐ baseline (no delay, `wait fork`)
```systemverilog
for (int i = 0; i < 5; i++)
  fork
    thread(i);
  join_none
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `5 5 5 5 5`** (all at time 0). See the master timeline above.
R1: no child runs until `wait fork`. R2: each child reads `i` then. R3: `i` is 5.
</details>

#### Case 2 — no `wait fork` at all
```systemverilog
for (int i = 0; i < 5; i++)
  fork thread(i); join_none
$display("parent done");
```
<details><summary>Answer</summary>

**Output: `parent done`, then `5 5 5 5 5`.** The children are **not killed** when the parent stops; they run as soon as the parent finishes its `initial` block (the parent "blocks" by ending). `parent done` prints first because the parent hasn't blocked yet.
```
 parent: iter0..iter4 → "parent done" → END ▶ C0..C4 read i=5
```
</details>

#### Case 3 ⭐ `#1` **after** `join_none` (inside the loop)
```systemverilog
for (int i = 0; i < 5; i++) begin
  fork thread(i); join_none
  #1;
end
```
<details><summary>Answer + diagram</summary>

**Output: `0:0 1:1 2:2 3:3 4:4`** (time:value). The parent blocks **inside each iteration, before `i++`**, so each child reads `i` while it still has its own value.
```
 t=0                 t=1                 t=2           ...
 ┌──────────────┐    ┌──────────────┐    ┌──────────────┐
 │ spawn C0     │    │ spawn C1     │    │ spawn C2     │
 │ #1 → BLOCK   │    │ #1 → BLOCK   │    │ #1 → BLOCK   │
 │ ▶ C0 reads   │    │ ▶ C1 reads   │    │ ▶ C2 reads   │
 │   ┌───────┐  │    │   ┌───────┐  │    │   ┌───────┐  │
 │   │ i = 0 │  │    │   │ i = 1 │  │    │   │ i = 2 │  │
 │   └───────┘  │    │   └───────┘  │    │   └───────┘  │
 │ then i++     │    │ then i++     │    │ then i++     │
 └──────────────┘    └──────────────┘    └──────────────┘
```
</details>

#### Case 4 — `#0` after `join_none`
```systemverilog
for (int i = 0; i < 5; i++) begin
  fork thread(i); join_none
  #0;
end
```
<details><summary>Answer</summary>

**Output: `0 1 2 3 4`, all at time 0.** `#0` suspends the parent into the **Inactive** region; the child is already in **Active**, so it runs first and reads the current `i`. Works, but relies on scheduling; don't use it in real code.
</details>

#### Case 5 ⭐ `#1` **before** the fork (trap)
```systemverilog
for (int i = 0; i < 5; i++) begin
  #1;
  fork thread(i); join_none
end
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `1 2 3 4 5`** (at times 1, 2, 3, 4, 5). Each child is spawned, then the parent does `i++` **before** blocking on the next `#1`, so the child sees the **next** value.
```
 t=1: spawn C0 → i++ (i=1) → loop → #1 BLOCK ▶ C0 reads ┌─────┐
                                                      │ i=1 │
                                                      └─────┘
 t=2: spawn C1 → i++ (i=2) → #1 BLOCK ▶ C1 reads i=2
 ...
 t=5: spawn C4 → i++ (i=5) → loop ends → wait fork ▶ C4 reads i=5
```
</details>

#### Case 6 — `join` instead of `join_none`
```systemverilog
for (int i = 0; i < 5; i++)
  fork thread(i); join
```
<details><summary>Answer</summary>

**Output: `0 1 2 3 4`.** `join` makes the parent wait until the child finishes, so there's no parallelism. Same with `join_any` when the fork has one child.
</details>

#### Case 7 — child reads `i` **directly** after a delay
```systemverilog
for (int i = 0; i < 5; i++) begin
  fork
    begin #1 $display("i=%0d", i); end
  join_none
  #0;                        // even with #0, the child only reads i at t=1
end
```
<details><summary>Answer</summary>

**Output: `5 5 5 5 5` at time 1.** The child starts at time 0 but reads `i` only after `#1`, when the loop has finished. Lesson: R2 is about **when the read happens**, not when the child starts.
</details>

---

### Group B — a copy declared **in the loop body** (before the fork)

#### Case 8 ⭐ `static` copy, declared and assigned on separate lines
```systemverilog
for (int i = 0; i < 5; i++) begin
  int k;                     // implicitly static in a module initial block
  k = i;
  fork thread(k); join_none
end
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `4 4 4 4 4`.** `k` is **one box**, overwritten every iteration. After the loop it holds 4 (the last assignment). It isn't 5, because `k = i` never ran with `i = 5`.
```
 iter0  iter1  iter2  iter3  iter4         ▶ children run
 k=0 →  k=1 →  k=2 →  k=3 →  k=4                │
 (same box overwritten each time)               ▼
                         C0..C4 ────────► ┌───────┐
                                          │ k = 4 │  ONE box
                                          └───────┘     ┌───────┐
                                                        │ i = 5 │ (not used)
                                                        └───────┘
```
</details>

#### Case 9 — `static int k = i;` (declaration **with** initializer)
```systemverilog
for (int i = 0; i < 5; i++) begin
  static int k = i;          // must write 'static' explicitly, or it's a compile error
  fork thread(k); join_none
end
wait fork;
```
<details><summary>Answer</summary>

**Output: `0 0 0 0 0`.** A static variable's initializer runs **once, at time 0, before any procedural code** — not every iteration. So `k` never follows `i`; it keeps the initial value. Without the `static` keyword, IEEE requires an error (or warning on some tools) because this is so confusing.
</details>

#### Case 10 ⭐ `automatic int k = i;` (declared + initialized together)
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int k = i;
  fork thread(k); join_none
end
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `0 1 2 3 4`.** Entering the `begin` block creates a **new** `k` box every iteration. Each child keeps a reference to its own box, and the box stays alive until the child finishes.
```
 iter0      iter1      iter2      iter3      iter4
 ┌─────┐    ┌─────┐    ┌─────┐    ┌─────┐    ┌─────┐
 │k0=0 │    │k1=1 │    │k2=2 │    │k3=3 │    │k4=4 │   five boxes
 └──▲──┘    └──▲──┘    └──▲──┘    └──▲──┘    └──▲──┘
    C0         C1         C2         C3         C4      ▶ after wait fork
```
</details>

#### Case 11 — `automatic int k;` then `k = i;` on a separate line
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int k;
  k = i;
  fork thread(k); join_none
end
wait fork;
```
<details><summary>Answer</summary>

**Output: `0 1 2 3 4`.** Same diagram as Case 10. For **automatic** variables, splitting declaration and assignment doesn't matter: there are still five boxes. (For **static** it matters: compare Case 8 with Case 9.)
</details>

---

### Group C — assigning the copy **after** the fork

#### Case 12 ⭐ automatic `k`, assigned **after** `join_none`
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int k;
  fork thread(k); join_none
  k = i;                     // parent writes AFTER spawning
end
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `0 1 2 3 4`.** Surprising, but follows from R2: the child doesn't evaluate `k` until it runs (after `wait fork`), and by then the parent has written `k = i` into **that iteration's** box.
```
 iter0: create box k0 ─ spawn C0 ─ k0 = 0
 iter1: create box k1 ─ spawn C1 ─ k1 = 1
 ...
 ▶ C0 reads k0 = 0, C1 reads k1 = 1, ...
```
Interview point: "after the fork" is still **before the child runs**.
</details>

#### Case 13 — static `k`, assigned after `join_none`
```systemverilog
int k;
for (int i = 0; i < 5; i++) begin
  fork thread(k); join_none
  k = i;
end
wait fork;
```
<details><summary>Answer</summary>

**Output: `4 4 4 4 4`.** One box, last written 4. Same diagram as Case 8.
</details>

#### Case 14 — automatic `k` assigned after fork, **with `#1` in between**
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int k;
  fork thread(k); join_none
  #1;
  k = i;
end
```
<details><summary>Answer</summary>

**Output: `0 0 0 0 0`.** The `#1` lets the child run **before** `k = i`, so each child reads its fresh box, which is still at the default value 0. (With `k` initialized to `-1`, you'd see `-1` five times.)
```
 iter n: create kn (=0) ─ spawn Cn ─ #1 BLOCK ▶ Cn reads kn = 0 ─ kn = n (too late)
```
</details>

---

### Group D — the copy **inside** the fork block

#### Case 15 ⭐ `fork automatic int k = i; …` (the textbook fix)
```systemverilog
for (int i = 0; i < 5; i++)
  fork
    automatic int k = i;     // initialized by the PARENT before spawning
    thread(k);
  join_none
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `0 1 2 3 4`.** This is the IEEE §9.3.2 exception: declarations in a fork block are initialized **when the parent enters the fork**, before any child exists.
```
 parent enters fork (iter n)
   ├─ create box kn, kn = i  (= n)   ← parent does this, NOW
   └─ spawn Cn  ──────────────────►  ▶ later reads kn = n
```
</details>

#### Case 16 — assignment as a **statement** inside the fork, with a static `k`
```systemverilog
int k;
for (int i = 0; i < 5; i++)
  fork
    begin
      k = i;                 // run by the CHILD, later
      thread(k);
    end
  join_none
wait fork;
```
<details><summary>Answer</summary>

**Output: `5 5 5 5 5`.** The `begin … end` is the child. It runs after the loop, so `k = i` copies `i = 5`.
Compare with Case 15: **initializer of a fork declaration = parent**; **statement inside a fork = child**.
</details>

#### Case 17 — automatic `k` declared in the loop body, assigned **inside** the child
```systemverilog
for (int i = 0; i < 5; i++) begin
  automatic int k;
  fork
    begin k = i; thread(k); end
  join_none
end
wait fork;
```
<details><summary>Answer</summary>

**Output: `5 5 5 5 5`.** Five separate boxes exist, but each child copies `i` into its box **when it runs**, after the loop. Having five boxes doesn't help if each is filled late.
```
 boxes:  k0  k1  k2  k3  k4            ▶ each Cn: kn = i (5) → prints 5
                                          ┌───────┐
 all children read ──────────────────────►│ i = 5 │
                                          └───────┘
```
</details>

---

### Group E — `static` vs `automatic` tasks and scopes

#### Case 18 ⭐ **static** task with a delay inside
```systemverilog
task thread_s(int index);     // no 'automatic' → ONE 'index' box for all calls
  #1 $display("index: %0d", index);
endtask

for (int i = 0; i < 5; i++) begin
  automatic int k = i;
  fork thread_s(k); join_none
end
wait fork;
```
<details><summary>Answer + diagram</summary>

**Output: `4 4 4 4 4`.** Each child correctly passes 0…4, but they all write the **same** `index` box (static task), then wait `#1`. The last write wins.
```
 ▶ C0: index=0 ─┐
 ▶ C1: index=1  │ all write  ┌────────────┐
 ▶ C2: index=2  ├──────────► │ index = 4  │ ONE box (static task)
 ▶ C3: index=3  │            └────────────┘
 ▶ C4: index=4 ─┘     at t=1 all five print 4
```
Without the `#1` inside the task, each child prints before the next writes, so you'd get `0 1 2 3 4` (correct by luck).
Fix: make the task `automatic` (the helper at the top already is).
</details>

#### Case 19 — `module automatic` / `program automatic`
```systemverilog
module automatic tb;
  initial begin
    for (int i = 0; i < 5; i++) begin
      int k = i;             // automatic by default here
      fork thread(k); join_none
    end
    wait fork;
  end
endmodule
```
<details><summary>Answer</summary>

**Output: `0 1 2 3 4`.** In an `automatic` module or program, block variables are automatic by default, so Case 8's code behaves like Case 10. Task calls and loop variables are unchanged.
</details>

#### Case 20 — `foreach` / `repeat` with a counter
```systemverilog
int cnt = 0;
repeat (5) begin
  fork thread(cnt); join_none
  cnt++;
end
wait fork;
```
<details><summary>Answer</summary>

**Output: `5 5 5 5 5`.** Same idea as Case 1: a single static counter, read after the loop. The loop type doesn't matter; what matters is **one box vs a box per iteration** and **when the read happens**.
</details>

---

## 3. Summary table ⭐

| # | Where the value lives | Who copies / when | Delay | Output |
|---|---|---|---|---|
| 1 | `i` | child, after loop | none | **5 5 5 5 5** |
| 2 | `i`, no `wait fork` | child, after parent ends | none | `parent done`, 5×5 |
| 3 | `i` | child, during iteration | `#1` **after** fork | **0 1 2 3 4** |
| 4 | `i` | child, during iteration | `#0` after fork | 0 1 2 3 4 |
| 5 | `i` | child, after `i++` | `#1` **before** fork | **1 2 3 4 5** |
| 6 | `i` | child, before `i++` | `join` | 0 1 2 3 4 (serial) |
| 7 | `i` read after `#1` in child | child at t=1 | `#1` in child | 5 5 5 5 5 |
| 8 | static `k`, `k = i` | parent each iteration, one box | none | **4 4 4 4 4** |
| 9 | `static int k = i` | once at time 0 | none | 0 0 0 0 0 |
| 10 | `automatic int k = i` | parent, new box | none | **0 1 2 3 4** |
| 11 | `automatic int k; k = i;` | parent, new box | none | 0 1 2 3 4 |
| 12 | automatic `k`, `k = i` after fork | parent, before child runs | none | **0 1 2 3 4** |
| 13 | static `k`, `k = i` after fork | parent, one box | none | 4 4 4 4 4 |
| 14 | automatic `k`, `#1` then `k = i` | too late | `#1` | 0 0 0 0 0 |
| 15 | `fork automatic int k = i;` | **parent at fork entry** | none | **0 1 2 3 4** ✅ |
| 16 | static `k`, `k = i` inside child | child, after loop | none | 5 5 5 5 5 |
| 17 | automatic `k`, `k = i` inside child | child, after loop | none | 5 5 5 5 5 |
| 18 | static task arg + `#1` | shared `index` | `#1` in task | **4 4 4 4 4** |
| 19 | `module automatic`, `int k = i` | parent, new box | none | 0 1 2 3 4 |
| 20 | static counter, `repeat` | child, after loop | none | 5 5 5 5 5 |

### Two questions decide every case
```
 ┌──────────────────────────────┐      ┌───────────────────────────────┐
 │ 1. HOW MANY BOXES?           │      │ 2. WHEN IS THE BOX READ?      │
 │  i / static k  → ONE box     │  ×   │  child runs after loop → last │
 │  automatic k   → one per iter│      │  child runs in iteration → own│
 └──────────────────────────────┘      └───────────────────────────────┘
      ONE box + late read   → 5 (i) or 4 (static copy)
      own box + filled by parent before child runs → 0 1 2 3 4
      own box + filled by child late              → 5 5 5 5 5
```

### Interview one-liner
> *"`join_none` children start only when the parent blocks, and they read their arguments then. So I give each iteration its own `automatic` copy, set by the parent (best: `fork automatic int k = i; …`), and I make the task `automatic` so arguments aren't shared."*
