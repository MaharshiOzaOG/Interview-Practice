# Coding Style — General habits (all languages)

> **For any AI model or collaborator: follow this file when writing any code for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| all of my repos | habits that apply everywhere |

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

