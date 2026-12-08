# Low-Power House Guide (LP Genus CUI labs)

Open `index.html` in a browser. Download the raw file first; GitHub shows HTML as source.

The guide explains the LP Genus CUI labs (4-1, 5-1, 7-1, 7-2) using one house analogy. Topics:

- isolation, level shifters, switches, modes, retention
- clock gating, leakage, dynamic power, switching activity, library domains
- the Genus flow, CLP and power-aware LEC

Each topic shows CPF next to UPF, the tool commands, worked lab answers and interview drills.

`lpcells.py` counts the low-power cells in each module of a gate netlist:

    python3 lpcells.py top.vg

Note: the guide quotes short excerpts of Cadence course material, which is marked do-not-distribute. Keep this repository private.
