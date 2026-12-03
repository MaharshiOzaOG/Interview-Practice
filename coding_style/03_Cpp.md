# Coding Style — C++

> **For any AI model or collaborator: follow this file when writing C++ (simulators, models, practice code) for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| Cache & memory hierarchy simulator | class design, enums, LRU, prefetch |
| SMP cache coherence simulator | protocol state machines, CLI, stats |
| ECE 563 OOO superscalar simulator (team project) | per-stage functions, ROB/IQ structures |
| `cpp/` practice set (written together) | self-contained problem format |

✅ **DO** = my style, always follow. ⛔ **DON'T** = appears in my old code but must not be repeated.

<br>

---

## 0. How I think about code (the mental model)

Read this before the language sections. These habits apply everywhere.

1. **Show the data flow in comments.** I draw the path in ASCII (`monitor ----> agent ----> predictor`) right above the line that makes the connection.
2. **Model first, then compare.** Testbench = reference model (pure function, separate package) + scoreboard that compares. Simulators = a structure per hardware block.
3. **Control and data are separate.** In RTL: one FSM decides *what* happens (`*_sel` signals), and each datapath register decides *how* it changes based on its own `_sel`. In C++: one function per pipeline stage or per protocol action.
4. **Count everything, report at the end.** Matches, mismatches, hits, misses, writebacks, flushes: counters in the class, printed in a summary block at the end.
5. **Make it traceable.** A `uvm_info` / `cout` after each build/connect step and for every predicted/observed transaction, at a verbosity that can be turned off.
6. **Explain the WHY in the comment, not the what.** E.g. "`analysis_export` is already implemented in `uvm_subscriber`", "function is 0-time, so fork…join_none here".
7. **Name things after the hardware/spec terms.** `ROB`, `IQ`, `RMT`, `ARF`, `E_control`, `W_control`, `BusRdX`, `HEAD_sb`, `tag/index/blockOffset`. Don't rename spec signals into "nicer" words.
8. **Line things up in columns.** Declarations, assignments, port lists and `case` arms are aligned so the reader scans down a column.


<br>

---

## 3. C++ (architecture simulators)

### 3.1 Structure

| ✅ DO | Example |
|---|---|
| A params struct filled from `argv`, typedef'd with `_t` | `cache_params_t`, `proc_params` |
| One class per hardware block | `Cache_c`, `Cache`, `cacheLine`, `issueQueue`, `reorderBuffer` |
| Nested `struct`s for entries, with a **default constructor that initialises every field** (initializer list) | `CacheBlock(): dirty_s(CLEAN), LRU(0), Valid_s(NOT_VALID), TAG(0) {}` |
| `enum` for every state, plus a `*ToString()` helper for printing | `CacheBlockDirty {CLEAN, DIRTY}`, `cacheBlockDirtyToString()`; `INVALID, Shared, Modified, Exclusive, Owner` |
| `-1` means "empty / not present" in table fields, with a comment saying so | `dst = -1;  // -1: no destination` |
| 2-D storage indexed `[set][way]` | `cacheMatrix[L1_index][i]` |
| One function per pipeline stage, called **in reverse order** each cycle inside `do { … } while (Advance_cycle());` | `Retire(); Writeback(); Execute(); Issue(); Dispatch(); RegRead(); Rename(); Decode(); Fetch();` |
| One function per protocol action | `MESI_Processor_Access()`, `MESI_Bus_Snoop()`, `MOESI_…` |
| Flags whose name states the encoding | `bool read1_write0` |
| Latency / config constants as named members or `#define`s | `memory_latency = 100`, `flush_transfer = 15`, `Latency_type_2 5` |

### 3.2 Naming

| Thing | ✅ Style |
|---|---|
| Classes | `PascalCase` + `_c` for my own (`Cache_c`), or the course skeleton's name when extending one |
| Hardware structures | the textbook acronym in CAPS: `ROB`, `IQ`, `RMT`, `ARF`, `LRU`, `TAG` |
| Functions | verb first: `checkCacheSet`, `PerformMissLogic`, `updateStreamBuffer`, `LRU_update_C` |
| Counters | `<Level>_<Event>` : `L1_Read_HITT`, `readMisses`, `writeBacks`, `mem_trans`, `c_to_c_trans` |
| Stream-buffer / prefetch fields | `_sb` suffix: `HEAD_sb`, `LRU_sb`, `Valid_s_sb` |

### 3.3 Algorithms I reuse

- **LRU by counters:** 0 = most recent. On access to way `i`: every way with a smaller counter is incremented, then way `i` is set to 0. Victim = largest counter.
- **Address split:** `blockOffset = log2(BLOCKSIZE)`, `index = log2(sets)`, tag = the rest; compute once in a `parsingCacheParams()` function and store in members.
- **Coherence:** the requester first checks if any *other* cache has the line (`copy`), updates its own state, then calls `*_Bus_Snoop` on every other cache.

### 3.4 CLI and output

✅ `--flag value` parsing with a full **usage message** when something's missing. Print a configuration banner first, then results:

```cpp
cout << "===== 506 SMP Simulator configuration =====" << endl;
cout << "L1_SIZE:           " << size << endl;
```
```cpp
cout << "# === Simulation Results ========" << endl;
cout << "# Instructions Per Cycle (IPC) = " << fixed << setprecision(2) << ipc << endl;
```

| ✅ DO | ⛔ DON'T |
|---|---|
| Specific headers (`<vector>`, `<cmath>`, `<iostream>`, `<iomanip>`) | `#include <bits/stdc++.h>` in new code |
| Fixed-width types for addresses (`uint32_t`) | mixing `int32_t` / `ulong` for the same address |
| Debug prints behind a `DEBUG` flag | piles of commented-out `printf` / `cout` |
| Delete dead code | `#if 0` blocks and commented-out old functions left in the file |
| Matching `new[]` / `delete[]`, or use `std::vector` | `delete` on an array |


### 3.5 Interview-practice C++ files (the `cpp/` folder in this repo — written together)

Use this format for any **new standalone / interview / model** C++ file. Use §3.1–3.4 when extending an existing simulator.

| ✅ DO | Example |
|---|---|
| One self-contained problem per file, in a numbered topic folder | `cpp/06_verification_modeling/04_ooo_scoreboard_axi_id.cpp` |
| Header block: `folder / Qnn : Title   Difficulty: X`, a `---` rule, the problem, the API, error classes, and a **`HW link:`** line | see below |
| Only the std headers you use; always `std::` (no `using namespace std`) | `<cstdint>`, `<deque>`, `<unordered_map>` |
| A tiny test harness: `static int fails` + `CHECK(c)` macro | prints `FAIL line N: <expr>` |
| `// ===== SOLUTION =====` and `// ===== TESTS =====` banners | |
| `main()` runs the tests and prints `All tests passed` | |
| C++17; private members end in `_`; public counters; `report()` returns `bool` | `q_`, `matched`, `order_err`, `report()` |
| Short end-of-line comments that say why | `// did it jump the queue?` |
| Must build with `g++ -std=c++17 file.cpp` | |

```cpp
/*
 * 06_verification_modeling / Q04 : Out-of-order scoreboard by AXI ID   Difficulty: Hard
 * ---------------------------------------------------------------------------
 * AXI rule: responses with the SAME ID return in order; DIFFERENT IDs may not.
 *   add_expected(Resp)  -> queued per ID (unordered_map<int, deque<Resp>>)
 *   add_actual(Resp)    -> compare with the head of THAT ID's queue
 * Errors: UNEXPECTED / ORDER / DATA / MISSING
 *
 * HW link: the scoreboard for an AXI interconnect with multiple outstanding IDs.
 */
#include <cstdio>
#include <deque>
#include <unordered_map>

static int fails = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL line %d: %s\n", __LINE__, #c); fails++; } } while (0)

// ======================= SOLUTION =======================
class OooScoreboard {
    std::unordered_map<int, std::deque<Resp>> q_;
public:
    int matched = 0, unexpected = 0, order_err = 0, data_err = 0, missing = 0;
    void add_expected(const Resp& r) { q_[r.id].push_back(r); }
    // ...
    bool report();
};

// ======================= TESTS ==========================
int main() {
    // ...
    if (fails == 0) std::printf("All tests passed\n");
    return fails;
}
```

<br>

---

## Checklist before handing me code

- [ ] Project code: names and structure follow §3.1–3.3. Practice code: format of §3.5.
- [ ] Every struct/class field initialised in the constructor; `-1` = empty is commented.
- [ ] Counters + a results banner at the end; usage message for bad CLI args.
- [ ] Specific headers, no `bits/stdc++.h`; no `#if 0` / dead code; `delete[]` for arrays or `std::vector`.
- [ ] Builds warning-free with `g++ -std=c++17`.

