"""Builds all OOO power-performance graphs from the simulator sweep (sweep.csv) and the traces."""
import csv, math, os, sys, json
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import animation, cm

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
D = r"M:\Projects\Dynamic-instruction-scheduling-simulator-ECE-563\proj3-traces"
rows = list(csv.DictReader(open(os.path.join(os.path.dirname(__file__), "sweep.csv"))))
for r in rows:
    r["width"], r["iq"], r["rob"] = int(r["width"]), int(r["iq"]), int(r["rob"]); r["ipc"] = float(r["ipc"])
IPC = {(r["bench"], r["width"], r["iq"], r["rob"]): r["ipc"] for r in rows}
W = sorted({r["width"] for r in rows}); IQS = sorted({r["iq"] for r in rows}); ROBS = sorted({r["rob"] for r in rows})
BENCH = ["gcc", "perl"]
COL = {w: c for w, c in zip(W, plt.cm.viridis(np.linspace(0, 0.92, len(W))))}
plt.rcParams.update({"figure.dpi": 110, "axes.grid": True, "grid.alpha": .3, "font.size": 10})
facts = {}

def save(fig, name):
    fig.tight_layout(); fig.savefig(os.path.join(OUT, name)); plt.close(fig)

# ---------- G1: IPC vs IQ (ROB=512) ----------
fig, axs = plt.subplots(1, 2, figsize=(12, 4.6), sharey=True)
for ax, b in zip(axs, BENCH):
    for w in W:
        xs = [q for q in IQS if (b, w, q, 512) in IPC]
        ax.plot(xs, [IPC[(b, w, q, 512)] for q in xs], "o-", color=COL[w], lw=2 if w in (1, 2, 4, 8) else 1,
                alpha=1 if w in (1, 2, 4, 8) else .55, label=f"W={w}")
        ax.axhline(w, color=COL[w], ls=":", lw=.7)
    ax.set_xscale("log", base=2); ax.set_xticks(IQS); ax.set_xticklabels(IQS)
    ax.set_title(f"{b}, ROB=512: IPC vs IQ_SIZE"); ax.set_xlabel("IQ_SIZE"); ax.set_ylabel("IPC")
axs[1].legend(ncol=2, fontsize=8)
save(fig, "g01_ipc_vs_iq.png")

# optimized IQ (min IQ within 5% of IQ=256), using report sizes 8..256 only
REP_IQ = [8, 16, 32, 64, 128, 256]
opt = {}
for b in BENCH:
    for w in W:
        best = IPC[(b, w, 256, 512)]
        cands = [q for q in REP_IQ if (b, w, q, 512) in IPC and IPC[(b, w, q, 512)] >= 0.95 * best]
        opt[(b, w)] = min(cands)
facts["opt_iq"] = {f"{b}-W{w}": opt[(b, w)] for (b, w) in opt}
facts["gcc_w8_iq64_ratio"] = IPC[("gcc", 8, 64, 512)] / IPC[("gcc", 8, 256, 512)]

# ---------- G2: IPC vs ROB at optimized IQ ----------
fig, axs = plt.subplots(1, 2, figsize=(12, 4.6), sharey=True)
for ax, b in zip(axs, BENCH):
    for w in W:
        q = opt[(b, w)]
        xs = [r for r in ROBS if (b, w, q, r) in IPC]
        ax.plot(xs, [IPC[(b, w, q, r)] for r in xs], "o-", color=COL[w], lw=2 if w in (1, 2, 4, 8) else 1,
                alpha=1 if w in (1, 2, 4, 8) else .55, label=f"W={w} (IQ={q})")
    ax.set_xscale("log", base=2); ax.set_xticks(ROBS); ax.set_xticklabels(ROBS, rotation=45)
    ax.set_title(f"{b}: IPC vs ROB_SIZE (optimized IQ per width)"); ax.set_xlabel("ROB_SIZE"); ax.set_ylabel("IPC")
axs[1].legend(ncol=2, fontsize=7)
save(fig, "g02_ipc_vs_rob.png")

# ---------- G3: heatmaps IQ x ROB ----------
def grid(b, w, f=lambda v: v):
    M = np.full((len(IQS), len(ROBS)), np.nan)
    for i, q in enumerate(IQS):
        for j, r in enumerate(ROBS):
            if (b, w, q, r) in IPC: M[i, j] = f(IPC[(b, w, q, r)])
    return M
fig, axs = plt.subplots(2, 2, figsize=(12, 9))
for ax, (b, w) in zip(axs.flat, [("gcc", 4), ("gcc", 8), ("perl", 4), ("perl", 8)]):
    M = grid(b, w)
    im = ax.imshow(M, origin="lower", cmap="magma", vmin=0, vmax=w, aspect="auto")
    for i in range(len(IQS)):
        for j in range(len(ROBS)):
            if not np.isnan(M[i, j]): ax.text(j, i, f"{M[i,j]:.1f}", ha="center", va="center", fontsize=6.5,
                                               color="white" if M[i, j] < .6 * w else "black")
    ax.set_xticks(range(len(ROBS))); ax.set_xticklabels(ROBS, fontsize=7); ax.set_yticks(range(len(IQS))); ax.set_yticklabels(IQS, fontsize=7)
    ax.set_xlabel("ROB_SIZE"); ax.set_ylabel("IQ_SIZE"); ax.set_title(f"{b}, WIDTH={w}: IPC (max {w})")
    fig.colorbar(im, ax=ax, fraction=.04)
save(fig, "g03_heatmap_iq_rob.png")

# ---------- G4: animated GIF + tall small-multiples across widths ----------
for b in BENCH:
    fig, ax = plt.subplots(figsize=(7.5, 5.6))
    def frame(k):
        ax.clear(); w = W[k]; M = grid(b, w, lambda v: v / w)
        ax.imshow(M, origin="lower", cmap="RdYlGn", vmin=0, vmax=1, aspect="auto")
        for i in range(len(IQS)):
            for j in range(len(ROBS)):
                if not np.isnan(M[i, j]): ax.text(j, i, f"{M[i,j]*100:.0f}", ha="center", va="center", fontsize=6.5)
        ax.set_xticks(range(len(ROBS))); ax.set_xticklabels(ROBS, fontsize=7); ax.set_yticks(range(len(IQS))); ax.set_yticklabels(IQS, fontsize=7)
        ax.set_xlabel("ROB_SIZE"); ax.set_ylabel("IQ_SIZE")
        ax.set_title(f"{b}: lane utilization IPC/WIDTH (%)  —  WIDTH = {w}", fontsize=11)
    ani = animation.FuncAnimation(fig, frame, frames=len(W))
    ani.save(os.path.join(OUT, f"g04_anim_util_{b}.gif"), writer=animation.PillowWriter(fps=0.8))
    plt.close(fig)
fig, axs = plt.subplots(len(W), 2, figsize=(11, 3.2 * len(W)))
for k, w in enumerate(W):
    for c, b in enumerate(BENCH):
        ax = axs[k, c]; M = grid(b, w, lambda v: v / w)
        ax.imshow(M, origin="lower", cmap="RdYlGn", vmin=0, vmax=1, aspect="auto")
        for i in range(len(IQS)):
            for j in range(len(ROBS)):
                if not np.isnan(M[i, j]): ax.text(j, i, f"{M[i,j]*100:.0f}", ha="center", va="center", fontsize=5.5)
        ax.set_xticks(range(len(ROBS))); ax.set_xticklabels(ROBS, fontsize=6); ax.set_yticks(range(len(IQS))); ax.set_yticklabels(IQS, fontsize=6)
        ax.set_title(f"{b}  WIDTH={w}: IPC/WIDTH %", fontsize=9); ax.set_xlabel("ROB", fontsize=7); ax.set_ylabel("IQ", fontsize=7)
save(fig, "g04_scroll_util_all_widths.png")

# ---------- G5: dispatch cliff (small IQ) ----------
fig, axs = plt.subplots(1, 2, figsize=(12, 4.4), sharey=True)
for ax, b in zip(axs, BENCH):
    for w in [4, 5, 6, 7, 8]:
        xs = [q for q in IQS if q <= 64 and (b, w, q, 512) in IPC]
        ax.plot(xs, [IPC[(b, w, q, 512)] for q in xs], "o-", color=COL[w], label=f"W={w}")
        ax.axvline(2 * w, color=COL[w], ls="--", lw=.8)
    ax.set_title(f"{b}: small IQ (ROB=512). Dashed = 2×WIDTH"); ax.set_xlabel("IQ_SIZE"); ax.set_ylabel("IPC")
axs[0].legend()
save(fig, "g05_dispatch_cliff.png")
facts["cliff"] = {f"{b}-W{w}-IQ{q}": IPC.get((b, w, q, 512)) for b in BENCH for w in (4, 8) for q in (8, 12, 16)}

# ---------- G6: trace characterization + dataflow limit ----------
LAT = {0: 1, 1: 2, 2: 5}
def load(b):
    T = []
    for line in open(os.path.join(D, f"val_trace_{b}1")):
        p = line.split(); T.append((int(p[1]), int(p[2]), int(p[3]), int(p[4])))
    return T
def dataflow_ipc(T, window):
    """Idealized: unlimited width/FUs; instruction i cannot start before instruction i-window has finished (window limit)."""
    ready = {}; fin = []
    for i, (op, d, s1, s2) in enumerate(T):
        t = 0
        for s in (s1, s2):
            if s >= 0: t = max(t, ready.get(s, 0))
        if window and i >= window: t = max(t, fin[i - window])
        f = t + LAT[op]; fin.append(f)
        if d >= 0: ready[d] = f
    return len(T) / max(fin)
fig, axs = plt.subplots(1, 3, figsize=(15, 4.3))
wins = [4, 8, 16, 32, 64, 128, 256, 512, 1024, 0]
for b, c in zip(BENCH, ["tab:blue", "tab:red"]):
    T = load(b)
    ys = [dataflow_ipc(T, w) for w in wins]
    facts[f"dataflow_{b}"] = dict(zip([str(w) for w in wins], [round(y, 2) for y in ys]))
    axs[0].plot(range(len(wins)), ys, "o-", color=c, label=b)
    last = {}; dist = []
    for i, (op, d, s1, s2) in enumerate(T):
        for s in (s1, s2):
            if s >= 0 and s in last: dist.append(i - last[s])
        if d >= 0: last[d] = i
    dist = np.array(dist)
    facts[f"dep_{b}"] = {"pct_le2": round((dist <= 2).mean() * 100, 1), "pct_le8": round((dist <= 8).mean() * 100, 1), "median": float(np.median(dist))}
    bins = [1, 2, 3, 5, 9, 17, 33, 65, 10**6]
    h = np.histogram(dist, bins=bins)[0] / len(dist) * 100
    off = -.2 if b == "gcc" else .2
    axs[1].bar(np.arange(len(h)) + off, h, width=.4, color=c, label=b)
    ops = np.bincount([t[0] for t in T], minlength=3) / len(T) * 100
    facts[f"opmix_{b}"] = [round(x, 1) for x in ops]
    axs[2].bar(np.arange(3) + off, ops, width=.4, color=c, label=b)
axs[0].set_yscale("log"); axs[0].set_xticks(range(len(wins))); axs[0].set_xticklabels([str(w) if w else "∞" for w in wins])
axs[0].set_title("Dataflow-limit IPC (infinite width) vs window"); axs[0].set_xlabel("instruction window"); axs[0].legend()
axs[1].set_xticks(range(8)); axs[1].set_xticklabels(["1", "2", "3-4", "5-8", "9-16", "17-32", "33-64", "65+"])
axs[1].set_title("RAW distance producer→consumer (% of operands)"); axs[1].set_xlabel("instructions apart"); axs[1].legend()
axs[2].set_xticks(range(3)); axs[2].set_xticklabels(["type0 (1 cyc)", "type1 (2 cyc)", "type2 (5 cyc)"])
axs[2].set_title("Operation mix (%)"); axs[2].legend()
save(fig, "g06_trace_ilp.png")

# ---------- Power model ----------
# First-order, *relative* model. Arbitrary energy units; only ratios/shapes are meaningful.
pf = lambda P: 1 + P / 4                          # array cell pitch grows with #ports (per dimension)
def energy(w, iq, rob):
    tag = math.log2(rob)
    E = {}
    E["Fetch/Decode/FU (fixed)"] = 60.0
    E["ROB (RAM, 3W ports)"] = 5 * rob * 80 * pf(3 * w) * 0.00017       # alloc, WB write, 2 reads, retire read
    E["IQ write+select"] = iq * 40 * pf(w) * 0.002 + iq * 0.01 * w
    E["IQ wakeup (CAM)"] = 0.8 * 2 * iq * tag * pf(w) * 0.028             # every result compared against 2 srcs of every entry
    E["Rename (RMT, 3W ports)"] = 3 * 67 * 9 * pf(3 * w) * 0.0012
    E["Bypass network"] = 0.8 * 2.0 * w * (w + 1) / 2
    return E
def area(w, iq, rob):
    A = {}
    A["fixed"] = 400.0; A["FUs"] = 60.0 * w
    A["ROB"] = rob * 80 * pf(3 * w) ** 2 * 0.004
    A["IQ"] = iq * (40 + 2 * math.log2(rob) * 2) * pf(w) ** 2 * 0.006
    A["RMT"] = 67 * 9 * pf(3 * w) ** 2 * 0.004
    A["Bypass"] = 6.0 * w * w
    return A
LEAK = 0.09   # leakage energy per area-unit per cycle
def power(b, w, iq, rob):
    ipc = IPC[(b, w, iq, rob)]; E = energy(w, iq, rob); A = sum(area(w, iq, rob).values())
    dyn = {k: v * ipc for k, v in E.items()}; dyn["Leakage"] = LEAK * A
    P = sum(dyn.values())
    return P, dyn, ipc
base = power("gcc", 4, 32, 128)
facts["baseline_breakdown_pct"] = {k: round(v / base[0] * 100, 1) for k, v in base[1].items()}

# G7: power breakdown for representative configs
cfgs = [(1, 8, 32), (2, 16, 64), (4, 32, 128), (4, 64, 256), (8, 64, 256), (8, 128, 512), (8, 256, 512)]
fig, axs = plt.subplots(1, 2, figsize=(14, 5))
keys = list(base[1].keys()); colors = plt.cm.tab10(np.arange(len(keys)))
for ax, b in zip(axs, BENCH):
    bottom = np.zeros(len(cfgs))
    for k, col in zip(keys, colors):
        vals = np.array([power(b, *c)[1][k] / base[0] for c in cfgs])
        ax.bar(range(len(cfgs)), vals, bottom=bottom, color=col, label=k); bottom += vals
    for i, c in enumerate(cfgs):
        ax.text(i, bottom[i] + .05, f"IPC {IPC[(b,)+c]:.2f}", ha="center", fontsize=8)
    ax.set_xticks(range(len(cfgs))); ax.set_xticklabels([f"W{w}\nIQ{q}\nROB{r}" for w, q, r in cfgs], fontsize=8)
    ax.set_ylabel("power (relative to gcc W4/IQ32/ROB128)"); ax.set_title(f"{b}: modeled power breakdown")
axs[0].legend(fontsize=8, loc="upper left")
save(fig, "g07_power_breakdown.png")

# G8: Pareto
fig, axs = plt.subplots(1, 2, figsize=(13, 5.2))
facts["pareto"] = {}
for ax, b in zip(axs, BENCH):
    pts = [(power(b, w, q, r)[0] / base[0], IPC[(b, w, q, r)], w, q, r) for (bb, w, q, r) in IPC if bb == b]
    for w in W:
        p = [x for x in pts if x[2] == w]
        ax.scatter([x[0] for x in p], [x[1] for x in p], s=10, color=COL[w], alpha=.55, label=f"W={w}")
    pts.sort(key=lambda x: (x[0], -x[1])); front = []; best = -1
    for x in pts:
        if x[1] > best + 1e-9: front.append(x); best = x[1]
    ax.plot([x[0] for x in front], [x[1] for x in front], "k-", lw=1.5, label="Pareto frontier")
    for x in front[:: max(1, len(front) // 9)]:
        ax.annotate(f"W{x[2]}/IQ{x[3]}/ROB{x[4]}", (x[0], x[1]), fontsize=6.5, xytext=(4, -9), textcoords="offset points")
    facts["pareto"][b] = [f"W{x[2]}/IQ{x[3]}/ROB{x[4]} P={x[0]:.2f} IPC={x[1]:.2f}" for x in front]
    ax.set_xlabel("modeled power (relative)"); ax.set_ylabel("IPC"); ax.set_title(f"{b}: every simulated config — power vs performance")
axs[0].legend(fontsize=7, ncol=2)
save(fig, "g08_pareto.png")

# G9: efficiency metrics vs IQ for each width (ROB = 2*IQ capped, typical sizing)
def rob_for(q): return min(512, max(32, 4 * q))
fig, axs = plt.subplots(2, 2, figsize=(13, 8.5))
facts["best"] = {}
for c, b in enumerate(BENCH):
    for w in W:
        xs, ppw, edp = [], [], []
        for q in IQS:
            r = rob_for(q)
            if (b, w, q, r) not in IPC: continue
            P, _, ipc = power(b, w, q, r)
            xs.append(q); ppw.append(ipc / (P / base[0])); edp.append((P / base[0]) / ipc ** 2)  # E*D per instr ∝ P/IPC^2
        axs[0, c].plot(xs, ppw, "o-", color=COL[w], label=f"W={w}")
        axs[1, c].plot(xs, edp, "o-", color=COL[w], label=f"W={w}")
    for r_ in (0, 1): axs[r_, c].set_xscale("log", base=2); axs[r_, c].set_xticks(IQS); axs[r_, c].set_xticklabels(IQS, fontsize=7)
    axs[0, c].set_title(f"{b}: performance per watt (IPC / P)  [ROB = 4×IQ]"); axs[0, c].set_xlabel("IQ_SIZE")
    axs[1, c].set_title(f"{b}: energy-delay product per instr (lower = better)"); axs[1, c].set_yscale("log"); axs[1, c].set_xlabel("IQ_SIZE")
axs[0, 0].legend(ncol=2, fontsize=7)
save(fig, "g09_perf_per_watt_edp.png")

# global optimum per metric over full space
for b in BENCH:
    allc = [(w, q, r) for (bb, w, q, r) in IPC if bb == b]
    def m_ppw(c): P, _, i = power(b, *c); return i / P
    def m_edp(c): P, _, i = power(b, *c); return -P / i ** 2
    def m_ed2(c): P, _, i = power(b, *c); return -P / i ** 3
    for name, f in [("perf/W", m_ppw), ("EDP", m_edp), ("ED2P", m_ed2), ("IPC", lambda c: IPC[(b,) + c])]:
        c = max(allc, key=f); P, _, i = power(b, *c)
        facts["best"][f"{b} {name}"] = f"W{c[0]} IQ{c[1]} ROB{c[2]} IPC={i:.2f} P={P/base[0]:.2f}"

# G10: frequency-aware (wakeup+select on critical path)
def cycle_time(w, iq):  # relative clock period; Palacharla-style: wakeup grows with IQ*issue width, select with log2(IQ)
    return 1.0 + 0.0009 * iq * (1 + w / 2) + 0.03 * math.log2(iq)
fig, axs = plt.subplots(1, 2, figsize=(12, 4.5), sharey=True)
facts["bips_best"] = {}
for ax, b in zip(axs, BENCH):
    for w in W:
        xs = [q for q in IQS if (b, w, q, 512) in IPC]
        ys = [IPC[(b, w, q, 512)] / cycle_time(w, q) for q in xs]
        ax.plot(xs, ys, "o-", color=COL[w], label=f"W={w}")
        k = int(np.argmax(ys)); facts["bips_best"][f"{b}-W{w}"] = f"IQ={xs[k]} perf={ys[k]:.2f} (IPC-only best IQ={opt[(b,w)]})"
    ax.set_xscale("log", base=2); ax.set_xticks(IQS); ax.set_xticklabels(IQS, fontsize=7)
    ax.set_title(f"{b}: IPC × frequency (if wakeup-select sets the clock)"); ax.set_xlabel("IQ_SIZE"); ax.set_ylabel("relative BIPS")
axs[1].legend(ncol=2, fontsize=7)
save(fig, "g10_ipc_times_freq.png")

# Little's law: ROB occupancy needed
facts["littles"] = {f"{b}-W{w}": {r: IPC.get((b, w, opt[(b, w)], r)) for r in (64, 128, 256, 512)} for b in BENCH for w in (4, 8)}
json.dump(facts, open(os.path.join(OUT, "..", "..", "..", "ppa_facts.json") if False else os.path.join(os.path.dirname(__file__), "facts.json"), "w"), indent=1)
print(json.dumps(facts, indent=1))
