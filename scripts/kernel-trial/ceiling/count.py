"""For each check of a report that is not proved, what `bv_decide` says of its obligations (`run.sh`).

  python3 -I count.py <report.json> <proofs.ndjson> <answers.txt>...

A check is `false` when one of its obligations is, `provable` when each open one is, else `no answer`. The questions that
belong to no check are left out: the prover asks about loop invariants that it guessed, and about each obligation first
with little work. Writes the checks with their places to <report.json>.rows.tsv.
"""
import json, re, sys, collections
R = json.load(open(sys.argv[1])); A = {}
P = set(re.findall(r'"str":"([0-9a-f]{64})"', open(sys.argv[2]).read()))
for f in sys.argv[3:]:
    for l in open(f):
        r = l.rstrip("\n").split("\t"); m = re.search(r"([0-9a-f]{64})", r[0]); A.setdefault(m.group(1), r)
print("summary", R["summary"]); C = collections.Counter(); G = collections.defaultdict(collections.Counter); out = []
for c in R["checks"]:
    if c["status"] != "runs": C["(" + c["status"] + ")"] += 1; continue
    ks = re.findall(r"[0-9a-f]{64}", c["id"].split(" ")[-1])
    if not ks: C["not asked: " + c["why"].split(":")[0][:60]] += 1; continue
    # one that the prover proved, perhaps in its second try, is not open
    a = [A[k][2] if k in A else None for k in ks if k not in P]
    v = "false" if "false" in a else "no record" if not a or None in a else "provable" if all(x == "proved" for x in a) else "no answer"
    C[v] += 1; G["no cause named" if not c["unknown"] else "a cause named"][v] += 1; out.append((v, c["at"], c["function"], c["kind"], "; ".join(c["unknown"])))
for k, n in C.most_common(): print(n, k)
for g in G: print(g, dict(G[g]))
open(sys.argv[1] + ".rows.tsv", "w").write("".join("\t".join(r) + "\n" for r in sorted(out)))
