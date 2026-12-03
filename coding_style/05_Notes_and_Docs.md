# Coding Style — Notes, explanations and docs

> **For any AI model or collaborator: follow this file when writing notes, explanations or Markdown docs for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| `revision/` and `comp_arch/` notes | tables, ASCII diagrams, bad/good boxes |

✅ **DO** = my style, always follow. ⛔ **DON'T** = appears in my old code but must not be repeated.

<br>

---

## 5. Explanations, notes and docs

When writing notes or explaining code to me (this is how the `revision/` notes are built):

- ✅ Markdown, short sections, **tables** for comparisons, **ASCII box diagrams** for flows, timelines and memory.
- ✅ Every code block tagged (` ```systemverilog `, ` ```verilog `, ` ```cpp `).
- ✅ ❌ bad / ✅ good code side by side (red/green alert boxes on GitHub), and say **why** the fix works.
- ✅ Practice questions with the answer hidden in `<details>`.
- ✅ Clickable table of contents at the top.
- ✅ Blank lines and `---` between blocks; never cram code together.

**Topics already covered in `revision/`** (assume I know them; link back instead of re-explaining):
01 OOP / inheritance / polymorphism / `$cast` · 01b 30 polymorphism cases with memory diagrams · 02 TLM FIFO put/get/peek · 03 constraint randomization · 04 SVA · 05 driver / monitor / scoreboard (AXI) · 05b Q067–Q076 · 06 sequences, virtual sequencer, `p_sequencer`, factory · 07 scheduling and fork/join · 07b fork-in-loop cases · 08 blocking vs nonblocking and event regions.

