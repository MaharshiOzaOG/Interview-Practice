# 03 · Constraint Randomization — Questions & Solutions

> Sources: OneNote *Leet Silicon* constraint pages (EAXI p.7 & p.13), *Factory reg, Leet Silicon 36-14 Const, fork join*, *SV_Leetsilicon CR*.
> Handwritten solutions transcribed; places where the note had a bug are marked **⚠ Fix**.

[← Index](README.md)

---

## 0. Rules you wrote down (read first)

| Rule | Detail |
|---|---|
| ❌ No procedural code in constraints | no `case`, no `temp = temp + …` loops, no assignments |
| ✅ Use `->` or `if/else` | `if (i > 0) arr[i] != arr[i-1];` |
| ✅ `sum()` / `product()` with `with` | `arr.sum() with (int'(item)) == 100;` — cast to avoid width overflow |
| ✅ Functions allowed | but their **arguments are solved first** (acts like `solve-before`) |
| `solve A before B` | changes probability distribution, not the solution set |
| `unique {}` | all elements distinct |
| `$countones()` | number of 1 bits |

---

## 1. Array sums

### Q – 10 elements summing to 100
```systemverilog
class c1;
  rand int unsigned arr[10];
  constraint c_rng { foreach (arr[i]) arr[i] inside {[0:100]}; }
  constraint c_sum { arr.sum() with (int'(item)) == 100; }     // ✅ preferred
endclass
```
**Not allowed** (you crossed this out): `foreach (arr[i]) temp = temp + arr[i];` — procedural.
**Alternative** (function): `constraint c { cal_sum() == 100; }` — works, but the function result is computed from already-solved values, so the solver can fail → prefer `sum()`.

### Q – Matrix sum below MAX_SUM
```systemverilog
rand int unsigned mat[N][N];
constraint c {
  foreach (mat[i,j]) mat[i][j] inside {[0:9]};
  mat.sum() with (item.sum() with (int'(item))) < MAX_SUM;
}
```

---

## 2. Ordering / uniqueness

### Q36 – queue: indices in range, size 3–20, ascending
```systemverilog
rand int queue[$];
constraint c1 { queue.size() inside {[3:20]}; }
constraint c2 { foreach (queue[i]) queue[i] inside {[0:queue.size()]}; }
constraint c3 { foreach (queue[i]) if (i > 0) queue[i] > queue[i-1]; }   // ascending sort
```

### Q – unique elements without `unique`
```systemverilog
constraint c { foreach (arr[i]) foreach (arr[j]) if (i < j) arr[i] != arr[j]; }
```

### Q14 – DA2 elements must come from DA1, DA1 sorted
```systemverilog
rand int DA1[], DA2[];
constraint c_sort { foreach (DA1[i]) foreach (DA1[j]) if (j > i) DA1[i] < DA1[j]; }
constraint c_pick { foreach (DA2[i]) DA2[i] inside {DA1}; }
```

---

## 3. Neighbour constraints

### Q – no two adjacent elements equal
```systemverilog
constraint c { foreach (arr[i]) if (i > 0) arr[i] != arr[i-1]; }
```

### Q – only the last 4 elements must differ from the previous one
```systemverilog
constraint c { foreach (arr[i]) if (i >= arr.size()-4 && i > 0) arr[i] != arr[i-1]; }
```

### Q24 – byte arr[8]: each element differs from the previous 4
```systemverilog
rand byte arr[8];
constraint c {
  foreach (arr[i]) {
    if (i >= 1) arr[i] != arr[i-1];
    if (i >= 2) arr[i] != arr[i-2];
    if (i >= 3) arr[i] != arr[i-3];
    if (i >= 4) arr[i] != arr[i-4];
  }
}
```

### Q31 – instruction stream: ADD never twice in a row, MUL not within 4
```systemverilog
typedef enum {ADD, SUB, MUL} op_e;
rand op_e IS[$];
constraint c {
  foreach (IS[i]) {
    if (IS[i] == ADD && i > 0) IS[i-1] != ADD;
    if (IS[i] == SUB && i > 0) IS[i-1] != SUB;
    if (IS[i] == MUL) {                    // no MUL in the previous 4
      if (i > 0) IS[i-1] != MUL;
      if (i > 1) IS[i-2] != MUL;
      if (i > 2) IS[i-3] != MUL;
      if (i > 3) IS[i-4] != MUL;
    }
  }
}
```
> Your note: **`case` inside a constraint is not allowed** → use implication `->` or `if`.

### Q16 – 2-D matrix: no cell equals the one above or to the left
```systemverilog
constraint c {
  foreach (M[i,j]) {
    if (i > 0) M[i][j] != M[i-1][j];
    if (j > 0) M[i][j] != M[i][j-1];
  }
}
```

### Q – buffer shifted pattern (`buf[i] == buf[i-k]`)
```systemverilog
constraint c { foreach (buf[i]) if (i >= 3) buf[i] == buf[i-3]; }   // repeats every 3
```
**⚠ Fix** (from your note): writing `buf[i] == buf[i+1]` goes **out of bounds** at the last index — always look backwards (`i-k`) with a guard.

---

## 4. Index / "same value" arrays

### Q-2 – `arr[10]`, `same[3]` holds indices; those indices get `val`, others must not
```systemverilog
rand int arr[10];
rand int same[3];
int val = 7;
constraint c_idx { foreach (same[i]) same[i] inside {[0:9]}; unique {same}; }
constraint c_val {
  foreach (arr[i])
    if (i inside {same}) arr[i] == val;
    else                 arr[i] != val;
}
```

### Q-3 – arr of 300 values in [0:4]; count of zeros stored in `cnt[0]`
```systemverilog
rand int arr[];
rand int cnt[5];
constraint c {
  arr.size() == 300;
  foreach (arr[i]) arr[i] inside {[0:4]};
  foreach (cnt[k]) cnt[k] == arr.sum() with (int'(item == k));   // histogram
}
```

### Q-8 – bucket[] must contain every value in the queue at least once
```systemverilog
constraint BUCKET {
  foreach (queue[i]) bucket.sum() with (int'(item == queue[i])) >= 1;
}
```
> Your "very very important" note: `sum() with (int'(item == X))` **counts occurrences**.

---

## 5. Bit patterns

### Q25 – exactly 6 adjacent 1s in a 10-bit value
```systemverilog
rand bit [9:0] val;
rand int unsigned N;
constraint c { N inside {[0:4]};  val == ((1 << 6) - 1) << N; }
```

### Q25b – exactly 5 ones, none adjacent
```systemverilog
constraint c {
  $countones(val) == 5;
  foreach (val[i]) if (i > 0) !(val[i] && val[i-1]);
}
```
**⚠ Fix:** your note had `val[i] != val[i-1]`, which forces strict alternation (`1010101010`). The question only forbids two 1s together → use `!(val[i] && val[i-1])`.

### Q – power of two
```systemverilog
constraint c { $countones(v) == 1; }          // or: (v & (v-1)) == 0 && v != 0
```

### Q – `1 << 2n` style
```systemverilog
rand int unsigned n;  rand int unsigned v;
constraint c { n inside {[0:15]}; v == (1 << (2*n)); }   // powers of 4
```

### Q-22 – exactly half the bits set
```systemverilog
rand bit [W-1:0] var1;
constraint c { $countones(var1) == W/2; }
```

---

## 6. Distribution depending on previous value

### Q13 – parity "stickiness"
```systemverilog
constraint c {
  foreach (p[i]) if (i > 0) {
    if (p[i-1] % 2 == 1) (p[i] % 2) dist {0 := 75, 1 := 25};
    else                 (p[i] % 2) dist {0 := 25, 1 := 75};
  }
}
```
Same idea for a single variable across calls: keep `prev_val` (non-rand) and update it in `post_randomize()`.

---

## 7. Matrices

### Q35 – two 3×3 matrices, values 0–100, different minimums, rows unique
```systemverilog
rand int M1[3][3], M2[3][3];
constraint c1 { foreach (M1[i,j]) M1[i][j] inside {[0:100]};
                foreach (M2[i,j]) M2[i][j] inside {[0:100]}; }
constraint c2 { M1.min() != M2.min(); }          // ⚠ see note
constraint c3 { foreach (M1[i]) unique {M1[i]}; }
```
**⚠ Note:** array locator methods like `min()` are **not** guaranteed inside constraints on all tools. Portable way: add `rand int m1_min, m2_min;` with `foreach (M1[i,j]) M1[i][j] >= m1_min;` plus "at least one equals" (`M1.sum() with (item.sum() with (int'(item == m1_min))) >= 1`).

### Q29 – N×N magic square (all row/col sums equal)
```systemverilog
rand int unsigned M[N][N];
rand int unsigned S;
constraint c {
  foreach (M[i,j]) M[i][j] inside {[1:N*N]};
  unique {M};                                                  // 1..N² each once
  foreach (M[i]) M[i].sum() with (int'(item)) == S;            // rows
  foreach (M[0][j])                                            // columns
    M.sum() with (int'(item[j])) == S;
}
```
**⚠ Fix:** your note had only the range. Rows/columns need an explicit sum constraint. (`M.sum() with (item[j])` sums column j over all rows; some tools need a helper `rand int col_sum[N]` instead.)

### Q-8 – queue of arrays `q[N][$]`
Size each inner queue first, then constrain contents:
```systemverilog
rand int q[N][$];
constraint c { foreach (q[i]) q[i].size() inside {[1:8]};
               foreach (q[i,j]) q[i][j] inside {[0:255]}; }
```

---

## 8. Even/odd index patterns

### Q-5 – even indices even, odd indices odd
```systemverilog
constraint c {
  foreach (arr[i])
    if (i % 2 == 0) arr[i] % 2 == 0;
    else            arr[i] % 2 == 1;
}
```
