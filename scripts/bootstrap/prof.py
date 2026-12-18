#!/usr/bin/env python3
"""prof.py SAMPLES EXE [FIDMAP|-] [TOP] — tables from a cpu_sample.c profile.

    python3 scripts/bootstrap/prof.py /tmp/run.samples <yo binary> fidmap.tsv > run.prof.txt

SAMPLES is cpu_sample.so's output (beside it, SAMPLES.maps); EXE the profiled binary, to tell
its own symbols from libraries'. FIDMAP (scripts/bootstrap/fid_name_map.py's output, on the C
emitted with YO_DEBUG_FN_ORIGIN=1) names the `yo_id_...` frames `<file>::<name>`; `-` leaves them
raw. Prints the sample count and stack depths, then five tables, each a sample count and a share
of all samples: the leaf symbol (self time), the first src/ frame, the first two src/ frames,
inclusive src/ functions (a function counts once per sample) and inclusive std/libc frames.
Writes SAMPLES.stacks.pkl, the symbolized stacks cats.py reads. Symbolizes with `nm`, so the
binary must not be stripped. Shares of samples are shares of CPU time, not of instructions.
"""
import sys, struct, bisect, subprocess, collections, os, re, pickle
if len(sys.argv) < 3:
    sys.exit(__doc__)
binf, exe = sys.argv[1:3]
fidp = sys.argv[3] if len(sys.argv) > 3 else '-'
top = int(sys.argv[4]) if len(sys.argv) > 4 else 60
maps = [l.split() for l in open(binf + '.maps').read().splitlines()]
regions = []  # (lo, hi, base, path)
bases = {}
for p in maps:
    if len(p) < 6: continue
    lo, hi = [int(x, 16) for x in p[0].split('-')]
    path = p[5]; off = int(p[2], 16)
    if path not in bases: bases[path] = lo - off
    regions.append((lo, hi, bases[path], path))
regions.sort()
rlo = [r[0] for r in regions]
symtabs = {}
def load_syms(path):
    if path in symtabs: return symtabs[path]
    syms = []
    if os.path.exists(path):
        for args in (['nm', '-n', '--defined-only', path], ['nm', '-n', '-D', '--defined-only', path]):
            out = subprocess.run(args, capture_output=True, text=True).stdout
            for l in out.splitlines():
                p = l.split()
                if len(p) == 3 and p[1] in 'tTwWiI': syms.append((int(p[0], 16), p[2]))
            if syms: break
    syms.sort()
    symtabs[path] = ([a for a, _ in syms], [n for _, n in syms])
    return symtabs[path]
fid = {}
for l in (open(fidp) if fidp != '-' else []):
    c, pos, name = l.rstrip('\n').split('\t')
    pos = re.sub(r'^.*?/(src|std)/', r'\1/', pos) if pos.startswith('/') else pos
    fid[c] = pos.rsplit(':', 1)[0] + '::' + name
cache = {}
def sym(a):
    r = cache.get(a)
    if r is not None: return r
    i = bisect.bisect_right(rlo, a) - 1
    r = '?'
    if i >= 0 and regions[i][0] <= a < regions[i][1]:
        lo, hi, base, path = regions[i]
        addrs, names = load_syms(path)
        j = bisect.bisect_right(addrs, a - 1 - base) - 1
        b = os.path.basename(path)
        if j >= 0:
            n = names[j]
            r = fid.get(n, n if path.endswith(os.path.basename(exe)) else b.split('.')[0] + ':' + n)
        else:
            r = b + ':?'
    cache[a] = r
    return r
data = open(binf, 'rb').read(); n = len(data) // 8
vals = struct.unpack('<%dQ' % n, data)
i = 0
stacks = []
while i < n:
    d = vals[i]; fr = vals[i+1:i+1+d]; i += 1 + d
    names = [sym(a) for a in fr]
    # drop the sampler's own frames (handler, signal trampoline)
    k = 0
    while k < len(names) and names[k].startswith('cpu_sample'): k += 1
    k += 1  # the signal trampoline (__restore_rt)
    stacks.append(names[k:])
pickle.dump(stacks, open(binf + '.stacks.pkl', 'wb'))
ns = len(stacks)
print('samples', ns)
depths = sorted(len(s) for s in stacks)
print('depth p50 %d p90 %d max %d' % (depths[ns//2], depths[ns*9//10], depths[-1]))
selfc = collections.Counter(); first = collections.Counter(); first2 = collections.Counter(); incl = collections.Counter()
def is_src(x): return x.startswith('src/')
for s in stacks:
    if not s: continue
    selfc[s[0]] += 1
    src = [x for x in s if is_src(x)]
    first[src[0] if src else '(none)'] += 1
    first2[' <- '.join(src[:2]) if src else '(none)'] += 1
    for x in set(s): incl[x] += 1
def show(title, c, k=top):
    print('== ' + title)
    for name, v in c.most_common(k): print('%8d %5.1f%%  %s' % (v, 100.0 * v / ns, name))
show('self (leaf symbol)', selfc)
show('first src/ frame', first)
show('first two src/ frames', first2, 40)
show('inclusive (any frame)', collections.Counter({k: v for k, v in incl.items() if is_src(k)}), 150)
show('inclusive std/libc', collections.Counter({k: v for k, v in incl.items() if not is_src(k)}), 60)
