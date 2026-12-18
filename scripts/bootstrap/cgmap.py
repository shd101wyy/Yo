#!/usr/bin/env python3
"""cgmap.py CALLGRIND_OUT FIDMAP [--inclusive] [TOP] — callgrind_annotate with Yo names.

    valgrind --tool=callgrind --callgrind-out-file=/tmp/cg.out <yo binary> check <file> --std-path ./std
    python3 scripts/bootstrap/cgmap.py /tmp/cg.out fidmap.tsv --inclusive 60

Runs callgrind_annotate on CALLGRIND_OUT and renames each `yo_id_...` function through FIDMAP
(scripts/bootstrap/fid_name_map.py's output, on the C emitted with YO_DEBUG_FN_ORIGIN=1),
summing the instructions (Ir) of every function that maps to one `<file>::<name>` (with
--inclusive, the largest inclusive count among them). Prints the total and the TOP rows with
their share. eval_insn_report.sh keeps its callgrind outputs with KEEP=<dir>.
"""
import sys, subprocess, re, collections
if len(sys.argv) < 3:
    sys.exit(__doc__)
out, fidp = sys.argv[1:3]
incl = '--inclusive' in sys.argv
top = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 60
fid = {}
for l in open(fidp):
    c, pos, name = l.rstrip('\n').split('\t')
    pos = re.sub(r'^.*?/(src|std)/', r'\1/', pos) if pos.startswith('/') else pos
    fid[c] = pos.rsplit(':', 1)[0] + '::' + name
args = ['callgrind_annotate', '--threshold=100', '--show-percs=no'] + (['--inclusive=yes'] if incl else []) + [out]
txt = subprocess.run(args, capture_output=True, text=True).stdout
agg = collections.Counter(); total = None
for l in txt.splitlines():
    m = re.match(r'^\s*([\d,]+)\s+(.*)$', l)
    if not m: continue
    n = int(m.group(1).replace(',', '')); rest = m.group(2)
    if 'PROGRAM TOTALS' in rest: total = n; continue
    m2 = re.match(r'^(\S+?):(\S+?)(?:\'\d+)?(?: \[.*\])?$', rest.strip())
    if not m2: continue
    fn = m2.group(2)
    fn = re.sub(r"'\d+$", '', fn)
    name = fid.get(fn, fn)
    if incl: agg[name] = max(agg[name], n)
    else: agg[name] += n
print('total', total)
for k, v in agg.most_common(top): print('%15d %5.1f%%  %s' % (v, 100.0 * v / total, k))
