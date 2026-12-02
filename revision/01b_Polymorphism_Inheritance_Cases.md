# 01b · Polymorphism & Inheritance: 30 Predict-the-Output Cases

> Cases 1–17 come from `OOPS_STUDY_Cache_UVMTB.pdf` §18. Cases 18–30 are new, harder ones.
> For each case, write down the exact output (or "compile error" / "run-time error") before opening the answer.
> Every snippet runs on EDA Playground, with no UVM needed.

[← Index](README.md) · [Concepts: 01](01_OOP_Inheritance_Polymorphism.md)

---

## The rules that answer almost every case

| What you access | Decided by |
|---|---|
| **Variable** (`h.addr`) | the **handle** type, always |
| **Non-virtual method** | the **handle** type |
| **Virtual method** | the **object** type |
| Code *inside* a class method | sees that class's own variables (`addr` inside `base` = `base::addr`) |

Unless a case says otherwise, the testbench is:
```systemverilog
module tb;
  initial begin
    base  b;
    child c = new();
    b = c;
    b.display();
    c.display();
  end
endmodule
```

---

## Part A: Cases 1–17

### Case 1: non-virtual method, no child variables
```systemverilog
class base;
  int addr = 10;
  function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  function void display(); $display("child: addr=%0d", addr); endfunction
endclass
```
<details><summary>Answer</summary>

```
base : addr=10
child: addr=10
```
Non-virtual, so the handle picks the method. There's only one `addr`.
</details>

### Case 2: same, but `virtual` on `base::display`
<details><summary>Answer</summary>

```
child: addr=10
child: addr=10
```
Virtual, so the object (a child) picks the method.
</details>

### Case 3: non-virtual method + variable hiding
```systemverilog
class base;
  int addr = 10;
  function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  int addr = 20;                                   // hides base::addr
  function void display(); $display("child: addr=%0d", addr); endfunction
endclass
```
<details><summary>Answer</summary>

```
base : addr=10
child: addr=20
```
</details>

### Case 4: Case 3 + `virtual` on `base::display`
<details><summary>Answer</summary>

```
child: addr=20
child: addr=20
```
child::display runs both times, and code inside child sees `child::addr`.
</details>

### Case 5: virtual method, child redeclares the variable but does NOT override the method ⭐
```systemverilog
class base;
  int addr = 10;
  virtual function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  int addr = 20;                                   // hides; no display() here
endclass
```
<details><summary>Answer</summary>

```
base : addr=10
base : addr=10
```
Only base's `display` exists, and code in base always sees `base::addr`. This is the "my config change has no effect" bug.
</details>

### Case 6: direct variable access (Case 4 classes)
```systemverilog
b = c;
$display("b.addr=%0d c.addr=%0d", b.addr, c.addr);
```
<details><summary>Answer</summary>

`b.addr=10 c.addr=20`. Variables follow the handle; `virtual` doesn't matter for variables.
</details>

### Case 7: modifying hidden variables
```systemverilog
class base;
  int addr = 10;
  virtual function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  int addr = 20;
  function void display();
    $display("child: addr=%0d super.addr=%0d", addr, super.addr);
  endfunction
endclass
// tb:
b = c;  b.addr = 1;  c.addr = 2;
$display("b.addr=%0d c.addr=%0d", b.addr, c.addr);
b.display();
```
<details><summary>Answer</summary>

```
b.addr=1 c.addr=2
child: addr=2 super.addr=1
```
One object holds **two** `addr` variables.
</details>

### Case 8: virtual method vs direct variable access (Case 4 classes)
```systemverilog
b = c;  $display("b.addr=%0d", b.addr);  b.display();
```
<details><summary>Answer</summary>

`b.addr=10`, then `child: addr=20`. The variable follows the handle; the virtual method follows the object.
</details>

### Case 9: same run with Case 3 classes (no virtual)
<details><summary>Answer</summary>

`b.addr=10`, then `base : addr=10`. Both follow the handle.
</details>

### Case 10: child-only variable through a base handle
```systemverilog
class base;  int addr = 10;  endclass
class child extends base;  int data = 99;  endclass
// tb:  b = c;  $display("%0d", b.data);
```
<details><summary>Answer</summary>

**Compile error:** `data` is not a member of `base`. The fix is a downcast (Case 11).
</details>

### Case 11: successful downcast
```systemverilog
child c2;
b = c;
if ($cast(c2, b)) $display("cast ok: data=%0d same_obj=%0d", c2.data, (c2 == c));
else              $display("cast failed");
```
<details><summary>Answer</summary>

`cast ok: data=99 same_obj=1`. `c2` is just another handle to the same object.
</details>

### Case 12: failed downcast
```systemverilog
base  b = new();
child c2;
if ($cast(c2, b)) $display("cast ok");
else              $display("cast failed, c2 is %s", (c2 == null) ? "null" : "set");
$cast(c2, b);                                    // task form
$display("after task form");
```
<details><summary>Answer</summary>

```
cast failed, c2 is null
<run-time ERROR: incompatible cast>
after task form          (if the tool continues)
```
</details>

### Case 13: `super.display()` inside an override
```systemverilog
class base;
  int addr = 10;
  virtual function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  function void display();
    super.display();
    $display("child: addr=%0d", addr);
  endfunction
endclass
// tb:  b = c;  b.addr = 7;  b.display();
```
<details><summary>Answer</summary>

```
base : addr=7
child: addr=7
```
</details>

### Case 14: handle assignment vs object copy
```systemverilog
class base;  int addr = 10;  endclass
class child extends base;  int data = 1;  endclass
// tb:
b = c;          b.addr  = 55;              // same object
c2 = new c;     c2.addr = 99;              // NEW object (shallow copy)
$display("c.addr=%0d b.addr=%0d c2.addr=%0d", c.addr, b.addr, c2.addr);
```
<details><summary>Answer</summary>

`c.addr=55 b.addr=55 c2.addr=99`
</details>

### Case 15: handle reassignment
```systemverilog
class base;
  int addr;
  virtual function void display(); $display("base : addr=%0d", addr); endfunction
endclass
class child extends base;
  function void display(); $display("child: addr=%0d", addr); endfunction
endclass
// tb:
base  b = new();
child c = new();
b.addr = 1;  c.addr = 2;
b.display();
b = c;
b.display();
b.addr = 3;
c.display();
```
<details><summary>Answer</summary>

```
base : addr=1
child: addr=2
child: addr=3
```
After `b = c`, the original base object is unreachable and gets garbage-collected.
</details>

### Case 16: inherited (not hidden) variable through a base handle (Case 15 classes)
```systemverilog
b = c;  b.addr = 5;
b.display();  c.display();
$display("c.addr=%0d", c.addr);
```
<details><summary>Answer</summary>

```
child: addr=5
child: addr=5
c.addr=5
```
There's only one `addr`. This is the correct pattern (your cfg classes).
</details>

### Case 17: signature mismatch on a virtual method
```systemverilog
class base;
  virtual function void display(int x); $display("base %0d", x); endfunction
endclass
class child_a extends base; function void display(int x, int y); endfunction endclass            // (a)
class child_b extends base; function int  display(int x); return x; endfunction endclass        // (b)
class child_c extends base; function void display(int val); endfunction endclass                // (c)
class child_d extends base; function void display(int x); $display("child %0d", x); endfunction endclass // (d)
// (e) base::display(int x) NOT virtual, child declares display(int x, int y)
```
<details><summary>Answer</summary>

| | Result |
|---|---|
| (a) extra argument | **Error**: an override must have the same arguments |
| (b) different return type | **Error** |
| (c) different argument name | **Error** per the LRM (some tools only warn) |
| (d) exact match | ✅ OK |
| (e) non-virtual | ✅ Legal: the child's method hides the parent's and is a new, unrelated method |
</details>

---

## Part B: Cases 18–30 (new, harder)

### Case 18: virtual method called from the base constructor ⭐⭐
```systemverilog
class base;
  function new();
    display();
  endfunction
  virtual function void display(); $display("base"); endfunction
endclass

class child extends base;
  int data = 5;
  function new();
    super.new();
    $display("child new: data=%0d", data);
  endfunction
  function void display(); $display("child display: data=%0d", data); endfunction
endclass

module tb; initial begin child c = new(); end endmodule
```
<details><summary>Answer</summary>

```
child display: data=0
child new: data=5
```
The object is already a `child`, so the virtual call reaches `child::display`. But child member initialisers (`data = 5`) only run **after `super.new()` returns**, so `data` is still 0. This is why UVM does real work in `build_phase`, not in `new`.
</details>

### Case 19: three-level `super` chain
```systemverilog
class A;           virtual function void f(); $display("A"); endfunction endclass
class B extends A; function void f(); super.f(); $display("B"); endfunction endclass
class C extends B; function void f(); super.f(); $display("C"); endfunction endclass
module tb; initial begin A h; C c = new(); h = c; h.f(); end endmodule
```
<details><summary>Answer</summary>

`A`, `B`, `C` on separate lines. `C::f` calls `B::f`, which calls `A::f`, and each prints after its `super` call returns.
</details>

### Case 20: `virtual` only from the middle class
```systemverilog
class A;           function void f(); $display("A"); endfunction endclass          // NOT virtual
class B extends A; virtual function void f(); $display("B"); endfunction endclass
class C extends B; function void f(); $display("C"); endfunction endclass
module tb;
  initial begin
    A a;  B b;  C c = new();
    a = c;  a.f();
    b = c;  b.f();
  end
endmodule
```
<details><summary>Answer</summary>

```
A
C
```
Through an `A` handle the method is non-virtual, so `A::f` runs. From `B` downwards it's virtual ("once virtual, always virtual"), so through a `B` handle `C::f` runs.
</details>

### Case 21: `local` vs `protected`
```systemverilog
class base;
  local     int secret = 1;
  protected int shared = 2;
endclass
class child extends base;
  function void show();
    $display("%0d", shared);     // (1)
    $display("%0d", secret);     // (2)
  endfunction
endclass
module tb; initial begin child c = new(); $display("%0d", c.shared); end endmodule   // (3)
```
<details><summary>Answer</summary>

(1) ✅ OK, because `protected` is visible to subclasses.
(2) ❌ **Compile error**, because `local` is visible only inside `base`.
(3) ❌ **Compile error**, because `protected` is not visible from outside the class hierarchy.
</details>

### Case 22: static counter accessed through a null handle ⭐
```systemverilog
class pkt;
  static int count;
  int id;
  function new(); count++; id = count; endfunction
endclass
module tb;
  initial begin
    pkt p1 = new(), p2 = new(), p3;
    $display("count=%0d p2.id=%0d", pkt::count, p2.id);
    $display("via null handle: %0d", p3.count);
  end
endmodule
```
<details><summary>Answer</summary>

```
count=2 p2.id=2
via null handle: 2
```
`p3` is null, but `count` is static (one copy per class), so reading it through a null handle is **legal**. Reading `p3.id` would be a null-handle run-time error.
</details>

### Case 23: static method touching an instance member
```systemverilog
class cfg;
  int depth = 4;
  static function int get_depth(); return depth; endfunction
endclass
```
<details><summary>Answer</summary>

❌ **Compile error.** A static method has no `this`, so it can't access the non-static `depth`.
</details>

### Case 24: statics in a parameterized class
```systemverilog
class pkt #(int W = 8);
  static int count;
  function new(); count++; endfunction
endclass
module tb;
  initial begin
    pkt #(8)  a = new(), b = new();
    pkt #(16) c = new();
    pkt       d = new();             // default W = 8
    $display("%0d %0d", pkt#(8)::count, pkt#(16)::count);
  end
endmodule
```
<details><summary>Answer</summary>

`3 1`. Each **specialisation** is a different class with its own static. `pkt` with the default parameter is the same class as `pkt#(8)`.
</details>

### Case 25: shallow copy with a nested object ⭐
```systemverilog
class hdr;  int len = 1;  endclass
class pkt;
  int addr = 10;
  hdr h = new();
endclass
module tb;
  initial begin
    pkt p1 = new();
    pkt p2 = new p1;                 // shallow copy
    p2.addr  = 20;
    p2.h.len = 99;
    $display("p1.addr=%0d p1.h.len=%0d", p1.addr, p1.h.len);
  end
endmodule
```
<details><summary>Answer</summary>

`p1.addr=10 p1.h.len=99`. `new p1` copies `addr` but only the **handle** `h`, so both packets share one `hdr`. A deep copy needs a custom `copy()` that does `h = new rhs.h;`.
</details>

### Case 26: pure virtual not implemented
```systemverilog
virtual class shape;
  pure virtual function real area();
endclass
class square extends shape;
  real s = 2;
endclass
module tb; initial begin square q = new(); end endmodule
```
<details><summary>Answer</summary>

❌ **Compile error.** `square` doesn't implement `area()`, so it's still abstract. Either implement `area()` or declare `virtual class square` (and then you can't `new` it).
</details>

### Case 27: casting between siblings
```systemverilog
class base;                 endclass
class rd_txn extends base;  endclass
class wr_txn extends base;  endclass
module tb;
  initial begin
    base b;  rd_txn r = new();  wr_txn w;
    b = r;
    if ($cast(w, b)) $display("ok"); else $display("fail");
  end
endmodule
```
<details><summary>Answer</summary>

`fail`. The object is an `rd_txn`; siblings are not related by inheritance.
</details>

### Case 28: argument shadows the member (missing `this`)
```systemverilog
class pkt;
  int addr;
  function new(int addr);
    addr = addr;                     // which addr?
  endfunction
endclass
module tb; initial begin pkt p = new(5); $display("%0d", p.addr); end endmodule
```
<details><summary>Answer</summary>

`0`. Both names resolve to the **argument** (the nearest scope), so the member is never written. The fix is `this.addr = addr;`.
</details>

### Case 29: polymorphic queue + filtering by type
```systemverilog
class base;            virtual function string name(); return "base"; endfunction endclass
class rd extends base; function string name(); return "rd"; endfunction endclass
class wr extends base; function string name(); return "wr"; endfunction endclass
module tb;
  initial begin
    base q[$];
    rd r1 = new(), r2 = new();  wr w1 = new();  base b1 = new();
    int n_rd;
    q = '{r1, w1, b1, r2};
    foreach (q[i]) begin
      rd tmp;
      $write("%s ", q[i].name());
      if ($cast(tmp, q[i])) n_rd++;
    end
    $display("| rd count=%0d", n_rd);
  end
endmodule
```
<details><summary>Answer</summary>

`rd wr base rd | rd count=2`. Virtual `name()` reports each real type, and `$cast` works as a run-time type check.
</details>

### Case 30: non-virtual base method that calls a virtual one ⭐
```systemverilog
class base;
  function void run();  step();  endfunction            // non-virtual
  virtual function void step(); $display("base step"); endfunction
endclass
class child extends base;
  function void run();  $display("child run");  endfunction
  function void step(); $display("child step"); endfunction
endclass
module tb;
  initial begin
    base b;  child c = new();
    b = c;
    b.run();
  end
endmodule
```
<details><summary>Answer</summary>

`child step`. `run()` is non-virtual, so `base::run` executes, not `child run`. Inside it, `step()` is virtual, so the call reaches `child::step`. This is the **template-method pattern**, and it's how UVM calls your overridden phase methods from its own base-class code.
</details>

---

## One-page summary

| Situation | Result |
|---|---|
| Variable through a handle | handle type |
| Non-virtual method | handle type |
| Virtual method | object type, from the first class where it's `virtual` downwards |
| Code inside class X | sees X's variables (hidden ones stay hidden) |
| Child-only member through a base handle | compile error, so `$cast` first |
| `$cast` to the wrong or a sibling type | function form returns 0; task form gives a run-time error |
| `new h` | shallow copy: nested objects are shared |
| Virtual call from base `new()` | reaches the child override, but child fields aren't initialised yet |
| Static member | one per class (per parameter specialisation), reachable even through a null handle |
| `local` / `protected` | class only / class + subclasses |
