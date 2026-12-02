import subprocess, csv, itertools, os, sys
from concurrent.futures import ThreadPoolExecutor
D = r"M:\Projects\Dynamic-instruction-scheduling-simulator-ECE-563"
SIM = os.path.join(D, r"project3_read_trace\cpp_files\sim.exe")
TR = {"gcc": os.path.join(D, r"proj3-traces\val_trace_gcc1"), "perl": os.path.join(D, r"proj3-traces\val_trace_perl1")}
W = [1, 2, 3, 4, 5, 6, 7, 8]
IQ = [4, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256]
ROB = [16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512]

def run(a):
    b, w, iq, rob = a
    if iq > rob or rob < w or iq < w:   # IQ larger than ROB is pointless; bundle must fit
        return None
    out = subprocess.run([SIM, str(rob), str(iq), str(w), TR[b]], capture_output=True, text=True).stdout
    cyc = int([l for l in out.splitlines() if "Cycles" in l][0].split("=")[1])
    return (b, w, iq, rob, cyc, round(10000 / cyc, 4))

jobs = list(itertools.product(TR, W, IQ, ROB))
with ThreadPoolExecutor(8) as ex:
    res = [r for r in ex.map(run, jobs) if r]
with open(sys.argv[1], "w", newline="") as f:
    cw = csv.writer(f); cw.writerow(["bench", "width", "iq", "rob", "cycles", "ipc"]); cw.writerows(res)
print(len(res), "runs")
