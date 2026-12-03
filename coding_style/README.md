# Coding Style

> Give a model **only the file you need** (e.g. just C++), or the full guide for everything. Each file stands on its own.

| File | Use it when writing… |
|---|---|
| [00 · General habits](00_General_Mental_Model.md) | anything — the mental model behind all my code |
| [01 · SystemVerilog / UVM](01_SystemVerilog_UVM.md) | UVM testbenches, agents, scoreboards, practice SV problems |
| [02 · Verilog RTL](02_Verilog_RTL.md) | synthesizable RTL: FSM + datapath |
| [03 · C++](03_Cpp.md) | architecture simulators, reference models, interview-practice C++ |
| [04 · Python scripts](04_Python_Scripts.md) | input generators, sweeps, plotting |
| [05 · Notes and docs](05_Notes_and_Docs.md) | Markdown notes, explanations, revision docs |
| [**Full guide**](CODING_STYLE_FULL.md) | all of the above in one file |

Two flavours are covered:
- **Project style**: how I write in my own repos (LC3 UVM TB, FP matrix multiplier, transformer RTL, cache / coherence / OOO simulators).
- **Interview-practice style**: the self-contained problem format we wrote together in this repo (`cpp/`, `sv/refmodel/`). See 01 §1.6 and 03 §3.5.
