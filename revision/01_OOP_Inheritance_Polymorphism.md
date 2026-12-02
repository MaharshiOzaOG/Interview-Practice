# 01 · OOP: Inheritance, Polymorphism, `$cast`

> Sources: OneNote *EAXI OOO | Polymorphism* (pp. 5, 11, 17–18), `OOPS_STUDY_Cache_UVMTB.pdf` (§0–§12, §18).
> Deep version with 17 predict-the-output cases: `M:\Projects\CACHE_CTRL\cache_ctrl_uvm_tb_v2.1\OOPS_STUDY_Cache_UVMTB.pdf`.

[← Index](README.md) · **Practice: [01b, 30 predict-the-output cases](01b_Polymorphism_Inheritance_Cases.md)**

---

## 1. The one rule

```systemverilog
base_h  = child_h;           // ✅ UPCAST   – always legal, every child IS-A base
child_h = base_h;            // ❌ compile error
$cast(child_h, base_h);      // ✅ DOWNCAST – checked at run time
```

**Memory trick:** `$cast(TO, FROM)` – destination on the **left**, exactly like `=`.

| Direction | Example | Cast needed? | Why |
|---|---|---|---|
| Child → Base (upcast) | `b = c;` | No | child contains the full base interface |
| Base → Child (downcast) | `$cast(c, b);` | **Yes** | `b` may point to a plain base object |
| Data types | `addr_t'(tag)` | static `'( )` | width/sign change at compile time |

---

## 2. What you can reach through a base handle

```systemverilog
class base;
  int a;
  virtual function void show();  $display("base  a=%0d", a);  endfunction
endclass

class child extends base;
  int b;
  function void show();          $display("child b=%0d", b);  endfunction   // overrides
endclass

base  bh;
child ch = new();
bh = ch;
bh.a = 1;      // ✅ declared in base
bh.b = 2;      // ❌ compile error – base handle only "sees" base members
bh.show();     // ✅ prints "child b=..."  – virtual → runs the OBJECT's version
```

> **Key line for interviews:** *Members are resolved by the handle type; virtual methods are resolved by the object type.*
> Remove `virtual` from `base::show()` and `bh.show()` prints the **base** version.

---

## 3. Abstract class + array of base handles (your calculator example)

```systemverilog
virtual class calculator;                       // cannot be new()'d
  int x, y;
  pure virtual function int compute();          // every child MUST implement
endclass

class addition extends calculator;
  function int compute();  return x + y;  endfunction
endclass

class multiplication extends calculator;
  function int compute();  return x * y;  endfunction
endclass

module tb;
  calculator calc_q[$];                         // queue of ABSTRACT handles
  initial begin
    addition       a = new();  a.x = 5; a.y = 10;
    multiplication m = new();  m.x = 5; m.y = 10;
    calc_q.push_back(a);
    calc_q.push_back(m);
    foreach (calc_q[i])
      $display("Result = %0d", calc_q[i].compute());   // 15, then 50
  end
endmodule
```

This is exactly the UVM pattern: a list of `uvm_object` / `uvm_component` handles, each pointing at a different derived class.

---

## 4. `$cast` – function form vs task form

```systemverilog
if (!$cast(c, b))                                   // FUNCTION: returns 0 on fail, no error
  `uvm_error("CAST", "b does not hold a child")

$cast(c, b);                                        // TASK: fail = simulator run-time error
```

Use the **function form** whenever failure is possible and you want to handle it.

### When `$cast` fails

```systemverilog
base  b = new();      // object is a plain BASE
child c;
if (!$cast(c, b)) $display("cast failed");   // ← prints: the object is not a child
```

---

## 5. Connection to UVM

```systemverilog
my_transaction  trans = my_transaction::type_id::create("trans");
uvm_object      obj   = trans;               // upcast – legal
//  my_transaction → uvm_sequence_item → uvm_transaction → uvm_object

function void do_copy(uvm_object rhs);       // UVM hands you a generic parent handle
  my_transaction rhs_t;
  if (!$cast(rhs_t, rhs))                    // downcast to the real type
    `uvm_fatal("DO_COPY", "wrong type")
  super.do_copy(rhs);
  this.addr = rhs_t.addr;
endfunction

// clone() returns uvm_object → always downcast
$cast(c, t.clone());                         // seen in your mem_mon.sv
```

---

## 6. Practice questions (from your notes)

| # | Code | Answer |
|---|---|---|
| Q1 | `c = new(); b = c;` | **Legal** – upcast |
| Q2 | `b = new(); c = b;` | **Not legal** – needs `$cast(c, b)`, and that succeeds only if `b` points to a child |
| Q3 | `c = new(); b = c; $cast(c, b);` | **Succeeds** – `b` really points to a child object |
| Q4 | `b = new(); $cast(c, b);` | **Fails** – the actual object is a base |
| Q5 | virtual `f()` in base, child overrides; `b = c; b.f();` | prints **CHILD** |
| Q6 | same, but remove `virtual` | prints **BASE** |
| Q7 | Can an abstract-class handle point to a derived object? | **Yes** – `calculator calc; calc = add_h;` |
| Q8 | Can you instantiate an abstract class? | **No** – `calculator calc = new();` is illegal; declaring the handle is fine |

---

## 7. Other OOP topics to revise (covered in `OOPS_STUDY_Cache_UVMTB.pdf`)

| Topic | One-liner |
|---|---|
| `super` | call parent's version: `super.new(name, parent)`, `super.build_phase(phase)` |
| `this` | disambiguates `this.len = len;` inside `new` |
| Hiding | same variable name in parent & child → two separate variables; handle type picks which |
| Shallow vs deep copy | `new h2 = h1` copies handles of nested objects; deep copy needs a custom `copy()` |
| Monitor must clone | writing the same object every cycle overwrites what the scoreboard holds |
| Parameterized class | `class fifo #(type T = int, int DEPTH = 8);` |
| `static` | one copy shared by all objects (e.g. ID counter) |
| `typedef class` | forward declaration for two classes that reference each other |
| `const` | `const int MAX = 10;` / `const` class members set once in `new` |
| Factory override | `set_type_override_by_type(old::get_type(), new::get_type())` – see [06](06_Sequences_VirtualSeq_pSequencer.md#factory) |
