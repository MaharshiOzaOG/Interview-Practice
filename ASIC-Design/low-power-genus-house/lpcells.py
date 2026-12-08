import re, sys
from collections import Counter, defaultdict
KIND = [(r'LS(LH|HL)_ISO', 'ELS iso+ls'), (r'S?RDFF|RTLAT', 'retention'),
        (r'ISO', 'isolation'), (r'LS(LH|HL)', 'level shifter'),
        (r'[HF]SW', 'switch'), (r'TLATNTSCA', 'clock gate')]
inst = re.compile(r'^\s*(?:module\s+(\w+)|(\w+)\s+(?:\\\S+|\w+)\s*\()', re.M)
mod, count = None, defaultdict(Counter)
for m in inst.finditer(open(sys.argv[1]).read()):
    if m.group(1):
        mod = m.group(1)
        continue
    kind = next((k for p, k in KIND if re.match(p, m.group(2))), None)
    if kind:
        count[mod][kind] += 1
for mod, c in count.items():
    print(f'{mod:11s}', ', '.join(f'{k}: {n}' for k, n in c.items()))
