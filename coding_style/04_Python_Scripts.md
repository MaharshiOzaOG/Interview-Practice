# Coding Style — Python helper scripts

> **For any AI model or collaborator: follow this file when writing Python helper scripts for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| `scripts/input_gen*.py`, `comp_arch/ppa/` | generators, sweeps, plots |

✅ **DO** = my style, always follow. ⛔ **DON'T** = appears in my old code but must not be repeated.

<br>

---

## 4. Python helper scripts

Input generators, sweeps, plots (`scripts/input_gen*.py`, `comp_arch/ppa/sweep.py`):
- ✅ Paths and the simulator command as constants at the top (`D = r"M:\…"`, `SIM = …`).
- ✅ Write results to CSV first, then a separate script reads the CSV and plots.

