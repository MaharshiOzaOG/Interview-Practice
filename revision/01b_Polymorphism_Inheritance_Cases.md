# 01b · Polymorphism & Inheritance: 30 Cases with Memory Diagrams

> Cases 1–17 come from `OOPS_STUDY_Cache_UVMTB.pdf` §18. Cases 18–30 are new, harder ones.
> For each case, write down the exact output first, then open the answer. Each answer has a **step-by-step memory trace**.

[← Index](README.md) · [Concepts: 01](01_OOP_Inheritance_Polymorphism.md)

---

## How to read the memory diagrams

A class variable (`b`, `c`) is a **handle**: a small box holding an **address** (or `null`).
`new()` builds an **object** on the heap at some address. The addresses here (`@A0`, `@B0`…) are made up.

```
 HANDLES (stack)            HEAP (objects)
 ┌───────────┐              ┌──────────────── @A0 : child object ─────────────────┐
 │ b : base  │──── @A0 ───► │ [base part ] addr=10                                │
 ├───────────┤        ┌───► │ [child part] data=99                                │
 │ c : child │─ @A0 ──┘     │ vtable: display → child::display                    │
 └───────────┘              └─────────────────────────────────────────────────────┘
```

* A **child object = base part + child part**, in one block of memory.
* A **base handle** can only "see" the base part, like a window over the top rows.
* The **vtable** (virtual table) belongs to the **object**. It says which code runs for each *virtual* method. Non-virtual calls ignore it and use the handle's class.

Each trace is a table: **one row per code line**, showing what's in the handles and on the heap after that line, and whether anything was transferred.

| Symbol | Meaning |
|---|---|
| `──►` | handle points to the object |
| `✚ NEW` | a new object is created (memory allocated) |
| `⇄ COPY ADDR` | only the address is copied: no new object, two handles to the same object |
| `⧉ COPY OBJ` | the object's contents are copied into a new object |
| `✗` | nothing transferred (compile error / failed cast / handle stays null) |

## The rules that answer almost every case

| What you access | Decided by |
|---|---|
| **Variable** `h.addr` | the **handle** type (which window you look through) |
| **Non-virtual method** | the **handle** type |
| **Virtual method** | the **object** type (its vtable) |
| Code *inside* a class method | sees that class's own variables |

Unless a case says otherwise, the testbench is:
```systemverilog
module tb;
  initial begin
    base  b;            // L1
    child c = new();    // L2
    b = c;              // L3
    b.display();        // L4
    c.display();        // L5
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
<details><summary>Answer + memory</summary>

```
base : addr=10
child: addr=10
```
```
 LINE                     HANDLES                       HEAP                                         ACTION
 L1 base b;               b = null                      (empty)                                      ✗ handle only, no object
 L2 child c = new();      c ──► @A0                     @A0 child [base: addr=10] [child: –]         ✚ NEW child object
 L3 b = c;                b ──► @A0   c ──► @A0         @A0 (same object)                            ⇄ COPY ADDR only
 L4 b.display();          b is type base                non-virtual → no vtable lookup               runs base::display, reads addr=10
 L5 c.display();          c is type child               non-virtual → handle type                    runs child::display, reads addr=10
```
One object, one `addr`. Only the **handle type** decides which `display` runs.
</details>

### Case 2: same, but `virtual` on `base::display`
<details><summary>Answer + memory</summary>

```
child: addr=10
child: addr=10
```
```
 LINE            HANDLES                  HEAP @A0                                          ACTION
 L2 new()        c ──► @A0                [base: addr=10] vtable: display→child::display    ✚ NEW (vtable filled from the child class)
 L3 b = c        b ──► @A0, c ──► @A0     same object                                       ⇄ COPY ADDR
 L4 b.display    b (base)                 virtual → look in @A0's vtable → child::display   object decides
 L5 c.display    c (child)                vtable → child::display                           object decides
```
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
<details><summary>Answer + memory</summary>

```
base : addr=10
child: addr=20
```
```
 LINE            HANDLES                   HEAP @A0                                          ACTION
 L2 new()        c ──► @A0                 [base: addr=10] [child: addr=20]  ← TWO addr      ✚ NEW
 L3 b = c        b ──► @A0                 same object                                       ⇄ COPY ADDR
 L4 b.display    b (base), non-virtual     base::display reads the BASE slot  → 10           handle decides
 L5 c.display    c (child), non-virtual    child::display reads the CHILD slot → 20          handle decides
```
</details>

### Case 4: Case 3 + `virtual` on `base::display`
<details><summary>Answer + memory</summary>

```
child: addr=20
child: addr=20
```
```
 LINE            HEAP @A0                                                            ACTION
 L2 new()        [base: addr=10] [child: addr=20]  vtable: display→child::display    ✚ NEW
 L3 b = c        same object                                                         ⇄ COPY ADDR
 L4 b.display    vtable → child::display → reads CHILD slot → 20                     object decides the method
 L5 c.display    same → 20
```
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
<details><summary>Answer + memory</summary>

```
base : addr=10
base : addr=10
```
```
 LINE            HEAP @A0                                                            ACTION
 L2 new()        [base: addr=10] [child: addr=20]  vtable: display→base::display     ✚ NEW (child didn't override, so the vtable keeps base's)
 L4 b.display    vtable → base::display → code in base reads the BASE slot → 10
 L5 c.display    vtable → base::display → BASE slot → 10       ✗ child slot (20) never read
```
This is the "my config change has no effect" bug: you set the child's `addr`, but the code reads the base's.
</details>

### Case 6: direct variable access (Case 4 classes)
```systemverilog
b = c;
$display("b.addr=%0d c.addr=%0d", b.addr, c.addr);
```
<details><summary>Answer + memory</summary>

`b.addr=10 c.addr=20`
```
 HANDLE        WINDOW ONTO @A0                      READS
 b (base)  ──► [base: addr=10]                      base slot  → 10
 c (child) ──► [base: addr=10][child: addr=20]      child slot hides the base one → 20
```
Variables never go through the vtable. The handle type picks the slot.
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
b = c;          // L3
b.addr = 1;     // L4
c.addr = 2;     // L5
$display("b.addr=%0d c.addr=%0d", b.addr, c.addr);   // L6
b.display();    // L7
```
<details><summary>Answer + memory</summary>

```
b.addr=1 c.addr=2
child: addr=2 super.addr=1
```
```
 LINE              HEAP @A0 [base.addr | child.addr]     ACTION
 L2 new()          [ 10 | 20 ]                           ✚ NEW
 L3 b = c          [ 10 | 20 ]                           ⇄ COPY ADDR
 L4 b.addr = 1     [  1 | 20 ]                           write through base window → base slot
 L5 c.addr = 2     [  1 |  2 ]                           write through child window → child slot
 L7 b.display      vtable → child::display: addr → child slot (2), super.addr → base slot (1)
```
</details>

### Case 8: virtual method vs direct variable access (Case 4 classes)
```systemverilog
b = c;  $display("b.addr=%0d", b.addr);  b.display();
```
<details><summary>Answer + memory</summary>

`b.addr=10`, then `child: addr=20`.
```
 b.addr      → handle type base  → base slot                 → 10
 b.display() → @A0 vtable → child::display → child slot      → 20
```
Same handle, two answers: the variable follows the handle, the virtual method follows the object.
</details>

### Case 9: same run with Case 3 classes (no virtual)
<details><summary>Answer + memory</summary>

`b.addr=10`, then `base : addr=10`.
```
 b.addr      → base slot → 10
 b.display() → no vtable (non-virtual) → base::display → base slot → 10
```
</details>

### Case 10: child-only variable through a base handle
```systemverilog
class base;  int addr = 10;  endclass
class child extends base;  int data = 99;  endclass
// tb:  b = c;  $display("%0d", b.data);
```
<details><summary>Answer + memory</summary>

**Compile error:** `data` is not a member of `base`.
```
 b (base) window ──► [base: addr=10]          ← all the compiler knows b can see
                     [child: data=99]          ← exists in memory, but outside b's window
```
The compiler checks the **handle type**, not what's in memory. The fix is a downcast (Case 11).
</details>

### Case 11: successful downcast
```systemverilog
child c2;                                                                          // L1
b = c;                                                                             // L2
if ($cast(c2, b)) $display("cast ok: data=%0d same_obj=%0d", c2.data, (c2 == c));  // L3
else              $display("cast failed");
```
<details><summary>Answer + memory</summary>

`cast ok: data=99 same_obj=1`
```
 LINE              HANDLES                              HEAP                         ACTION
 L1 child c2;      c2 = null                                                         ✗ handle only
 L2 b = c          b ──► @A0, c ──► @A0                 @A0 child [addr=10][data=99] ⇄ COPY ADDR
 L3 $cast(c2,b)    run-time check: is @A0 a child?  YES                              ⇄ COPY ADDR @A0 into c2
                   c2 ──► @A0                           still ONE object             no new object; c2 == c
```
</details>

### Case 12: failed downcast
```systemverilog
base  b = new();                                                                   // L1
child c2;                                                                          // L2
if ($cast(c2, b)) $display("cast ok");                                             // L3
else              $display("cast failed, c2 is %s", (c2 == null) ? "null" : "set");
$cast(c2, b);                                                                      // L4 task form
$display("after task form");
```
<details><summary>Answer + memory</summary>

```
cast failed, c2 is null
<run-time ERROR: incompatible cast>
after task form          (if the tool continues)
```
```
 LINE              HANDLES          HEAP                          ACTION
 L1 new()          b ──► @B0        @B0 base [addr=10]  (no child part)   ✚ NEW base object
 L3 $cast(c2,b)    check: is @B0 a child?  NO                     ✗ nothing copied, c2 stays null, returns 0
 L4 $cast task     same check fails                               ✗ simulator reports an error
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
<details><summary>Answer + memory</summary>

```
base : addr=7
child: addr=7
```
```
 LINE            HEAP @A0 [addr]     ACTION
 b.addr = 7      [ 7 ]               one slot (no hiding)
 b.display       vtable → child::display → super.display() jumps straight to base::display (no vtable) → 7
                 → back in child::display → 7
```
</details>

### Case 14: handle assignment vs object copy
```systemverilog
class base;  int addr = 10;  endclass
class child extends base;  int data = 1;  endclass
// tb:
b = c;          // L3
b.addr = 55;    // L4
c2 = new c;     // L5  shallow copy
c2.addr = 99;   // L6
$display("c.addr=%0d b.addr=%0d c2.addr=%0d", c.addr, b.addr, c2.addr);
```
<details><summary>Answer + memory</summary>

`c.addr=55 b.addr=55 c2.addr=99`
```
 LINE            HANDLES                           HEAP                                       ACTION
 L2 new()        c ──► @A0                         @A0 [addr=10][data=1]                      ✚ NEW
 L3 b = c        b ──► @A0                         @A0                                        ⇄ COPY ADDR
 L4 b.addr=55    —                                 @A0 [addr=55][data=1]                      write to shared object
 L5 c2 = new c   c2 ──► @C0                        @A0 [55][1]   @C0 [55][1]                  ⧉ COPY OBJ (field by field)
 L6 c2.addr=99   —                                 @A0 [55][1]   @C0 [99][1]                  only @C0 changes
```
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
base  b = new();   // L1
child c = new();   // L2
b.addr = 1;        // L3
c.addr = 2;        // L4
b.display();       // L5
b = c;             // L6
b.display();       // L7
b.addr = 3;        // L8
c.display();       // L9
```
<details><summary>Answer + memory</summary>

```
base : addr=1
child: addr=2
child: addr=3
```
```
 LINE           HANDLES                     HEAP                                          ACTION
 L1             b ──► @B0                   @B0 base [0]                                  ✚ NEW base
 L2             c ──► @A0                   @A0 child [0]                                 ✚ NEW child
 L3-L4          —                           @B0 [1]    @A0 [2]
 L5 b.display   b ──► @B0                   @B0 vtable → base::display → 1
 L6 b = c       b ──► @A0, c ──► @A0        @B0 [1]  ← nothing points here now            ⇄ COPY ADDR; @B0 is garbage
 L7 b.display   @A0 vtable → child::display → 2
 L8 b.addr=3    —                           @A0 [3]
 L9 c.display   child::display → 3
```
</details>

### Case 16: inherited (not hidden) variable through a base handle (Case 15 classes)
```systemverilog
b = c;  b.addr = 5;
b.display();  c.display();
$display("c.addr=%0d", c.addr);
```
<details><summary>Answer + memory</summary>

```
child: addr=5
child: addr=5
c.addr=5
```
```
 b ──┐
 c ──┴──► @A0 child [addr=5]   ← one slot, both windows see it
```
This is the correct pattern (your cfg classes): don't redeclare, just inherit.
</details>

### Case 17: signature mismatch on a virtual method
```systemverilog
class base;
  virtual function void display(int x); $display("base %0d", x); endfunction
endclass
class child_a extends base; function void display(int x, int y); endfunction endclass             // (a)
class child_b extends base; function int  display(int x); return x; endfunction endclass         // (b)
class child_c extends base; function void display(int val); endfunction endclass                 // (c)
class child_d extends base; function void display(int x); $display("child %0d", x); endfunction endclass // (d)
// (e) base::display(int x) NOT virtual, child declares display(int x, int y)
```
<details><summary>Answer + memory</summary>

| | Result | Why, in vtable terms |
|---|---|---|
| (a) extra argument | **Error** | the vtable slot `display(int)` must be replaced by the same shape |
| (b) different return type | **Error** | same reason |
| (c) different argument name | **Error** per the LRM (some tools only warn) | |
| (d) exact match | ✅ OK | the child's code goes into the vtable slot |
| (e) non-virtual | ✅ Legal | no vtable slot; the child just adds a new, unrelated method |
</details>

---

## Part B: Cases 18–30 (new, harder)

### Case 18: virtual method called from the base constructor ⭐⭐
```systemverilog
class base;
  function new();
    display();                                                  // B1
  endfunction
  virtual function void display(); $display("base"); endfunction
endclass

class child extends base;
  int data = 5;
  function new();
    super.new();                                                // C1
    $display("child new: data=%0d", data);                      // C2
  endfunction
  function void display(); $display("child display: data=%0d", data); endfunction
endclass

module tb; initial begin child c = new(); end endmodule
```
<details><summary>Answer + memory</summary>

```
child display: data=0
child new: data=5
```
```
 STEP                          HEAP @A0 (child)                         ACTION
 1 memory allocated            [data=0]  vtable → child::display        ✚ object exists, all fields at default 0
 2 C1 super.new() → B1         display() is virtual → vtable → child::display → prints data=0
 3 super.new returns           child initialisers run now: data=5
 4 C2                          prints data=5
```
The object is a `child` from the first moment, but its fields are filled in only **after** `super.new()`. That's why UVM does real work in `build_phase`, not in `new()`.
</details>

### Case 19: three-level `super` chain
```systemverilog
class A;           virtual function void f(); $display("A"); endfunction endclass
class B extends A; function void f(); super.f(); $display("B"); endfunction endclass
class C extends B; function void f(); super.f(); $display("C"); endfunction endclass
module tb; initial begin A h; C c = new(); h = c; h.f(); end endmodule
```
<details><summary>Answer + memory</summary>

`A`, `B`, `C`
```
 h (A) ──► @A0 C object   vtable: f → C::f
 CALL STACK:  C::f ──super──► B::f ──super──► A::f prints "A"
                                     ◄── B prints "B"
              ◄── C prints "C"
```
</details>

### Case 20: `virtual` only from the middle class
```systemverilog
class A;           function void f(); $display("A"); endfunction endclass          // NOT virtual
class B extends A; virtual function void f(); $display("B"); endfunction endclass
class C extends B; function void f(); $display("C"); endfunction endclass
module tb;
  initial begin
    A a;  B b;  C c = new();
    a = c;  a.f();          // L1
    b = c;  b.f();          // L2
  end
endmodule
```
<details><summary>Answer + memory</summary>

```
A
C
```
```
 HEAP @A0 C object   vtable: f (from B down) → C::f      A::f has no vtable slot
 L1 a (A) ──► @A0   A::f is non-virtual → handle type A → A::f
 L2 b (B) ──► @A0   B::f is virtual → vtable → C::f
```
"Once virtual, always virtual," but only for handles of that class or below.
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
<details><summary>Answer + memory</summary>

(1) ✅ OK. (2) ❌ compile error. (3) ❌ compile error.
```
 @A0 child  [base: secret=1 (local) | shared=2 (protected)] [child: –]
   (1) code in child → shared    ✓ protected: subclasses may read
   (2) code in child → secret    ✗ local: only base's own code
   (3) code in tb    → shared    ✗ outside the class family
```
Both fields **exist in memory**. Access rules are compile-time permissions, not memory layout.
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
    pkt p1 = new(), p2 = new(), p3;                                // L1
    $display("count=%0d p2.id=%0d", pkt::count, p2.id);           // L2
    $display("via null handle: %0d", p3.count);                   // L3
  end
endmodule
```
<details><summary>Answer + memory</summary>

```
count=2 p2.id=2
via null handle: 2
```
```
 CLASS STORAGE (one copy, not in any object)    pkt::count
 HEAP
 L1  p1 ──► @P1 [id=1]                           count = 1        ✚ NEW
     p2 ──► @P2 [id=2]                           count = 2        ✚ NEW
     p3 = null                                                    ✗ no object
 L3  p3.count → goes to the CLASS storage, not the object → 2 (legal even with null)
     p3.id    → would need an object → null-handle run-time error
```
</details>

### Case 23: static method touching an instance member
```systemverilog
class cfg;
  int depth = 4;
  static function int get_depth(); return depth; endfunction
endclass
```
<details><summary>Answer + memory</summary>

❌ **Compile error.**
```
 cfg::get_depth()  runs with NO object  → there is no `this`
 depth lives inside each object        → which object's depth? none exists → illegal
```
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
<details><summary>Answer + memory</summary>

`3 1`
```
 CLASS STORAGE                 objects that increment it
 pkt#(8)::count  = 3    ◄──   a, b, d     (d uses the default W=8 → same class)
 pkt#(16)::count = 1    ◄──   c
```
Each parameter value creates a separate class, and each has its own static.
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
    pkt p1 = new();          // L1
    pkt p2 = new p1;         // L2  shallow copy
    p2.addr  = 20;           // L3
    p2.h.len = 99;           // L4
    $display("p1.addr=%0d p1.h.len=%0d", p1.addr, p1.h.len);
  end
endmodule
```
<details><summary>Answer + memory</summary>

`p1.addr=10 p1.h.len=99`
```
 LINE          HANDLES        HEAP                                              ACTION
 L1            p1 ──► @P1     @P1 [addr=10 | h ──► @H1]   @H1 [len=1]          ✚ NEW pkt, ✚ NEW hdr
 L2 new p1     p2 ──► @P2     @P2 [addr=10 | h ──► @H1]   ← same @H1!          ⧉ COPY OBJ (top level)
                                                                                ⇄ COPY ADDR for h (no new hdr)
 L3            —              @P1 addr=10   @P2 addr=20                         separate ints
 L4            —              @H1 [len=99]  ← shared by p1.h and p2.h           change seen by both
```
A deep copy needs `h = new rhs.h;` in a custom `copy()` so that `@P2.h` points to a new `@H2`.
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
<details><summary>Answer + memory</summary>

❌ **Compile error.**
```
 square's vtable:  area → (empty)    ← no code to put in the slot
 → the class is still abstract → new() can't build an object with a hole in its vtable
```
</details>

### Case 27: casting between siblings
```systemverilog
class base;                 endclass
class rd_txn extends base;  endclass
class wr_txn extends base;  endclass
module tb;
  initial begin
    base b;  rd_txn r = new();  wr_txn w;     // L1
    b = r;                                    // L2
    if ($cast(w, b)) $display("ok"); else $display("fail");   // L3
  end
endmodule
```
<details><summary>Answer + memory</summary>

`fail`
```
 L1  r ──► @R0 rd_txn [base part][rd part]          ✚ NEW
 L2  b ──► @R0                                      ⇄ COPY ADDR
 L3  $cast(w, b): is @R0 a wr_txn?  It's an rd_txn  ✗ w stays null
           base
          /    \
     rd_txn    wr_txn      ← siblings, no path between them
```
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
<details><summary>Answer + memory</summary>

`0`
```
 inside new():   argument addr = 5        (stack)
                 this.addr     = 0        (@P0 on heap)
 addr = addr;    both names → the argument (nearest scope) → 5 = 5   ✗ heap never written
 fix:            this.addr = addr;  → @P0 [addr=5]
```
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
<details><summary>Answer + memory</summary>

`rd wr base rd | rd count=2`
```
 q[0] ──► @R1 rd    vtable name→rd::name     $cast to rd ✓
 q[1] ──► @W1 wr    vtable name→wr::name     $cast to rd ✗
 q[2] ──► @B1 base  vtable name→base::name   $cast to rd ✗
 q[3] ──► @R2 rd    vtable name→rd::name     $cast to rd ✓
```
The queue only stores **addresses** (⇄); the four objects stay where they are.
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
<details><summary>Answer + memory</summary>

`child step`
```
 b (base) ──► @A0 child   vtable: step → child::step   (run has no slot)
 b.run()   non-virtual → handle type base → base::run
   └─ step()  virtual → @A0 vtable → child::step → "child step"
```
This is the **template-method pattern**: UVM's base-class code (`run_test`, the phase loop) calls your overridden phase methods this way.
</details>

---

## One-page summary

| Situation | What happens in memory | Result |
|---|---|---|
| `b = c;` | ⇄ address copied, still one object | both see the same data |
| `c2 = new c;` | ⧉ new object, fields copied; nested handles shared | shallow copy |
| `$cast(c2, b)` ok | ⇄ address copied after a type check | same object |
| `$cast` fails | ✗ nothing copied | handle stays null |
| Variable through a handle | slot chosen by handle type | hidden slots stay hidden |
| Virtual method | object's vtable | child's override |
| Non-virtual method | handle's class | no vtable |
| Virtual call from base `new()` | vtable already the child's, but fields still 0 | surprising 0 |
| Static member | one copy in class storage (per specialisation) | readable through a null handle |
| `local` / `protected` | fields exist; access is a compile-time rule | class only / class + subclasses |
