# A function with n sequential `if`s that reassign a local takes 3^n time to verify

**Severity:** S2 — `yo check` on a function with a dozen `if`s that reassign one local runs for minutes to hours
with no message.

**Retired (2026-12-31):** 3b38fc1834 (#2636) removed Z3 from the product; a plain `yo check` of the reproducer finishes without building the query.

Filed 2026-12-22 from the v92-examples lane (markdown-yo). Present in v0.2.90 (`yo verify`) and
v0.2.91 (`yo verify`, and `yo check` since proving became part of it, #2564).

## Reproducer

```yo
{ assert } :: import("std/assert");
f :: (fn(x : usize) -> usize)({
  mut(acc) := x;
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  if(acc > usize(3), {
    acc = (acc + usize(1));
  });
  assert(acc >= usize(0), "acc");
  acc
});
export(f);
```

`yo check` on this file (v0.2.91) proves its one obligation. Each further `if` triples the growing part, so
at n = 16 it was still running at the lane's 300 s cut, with no message. The `assert` matters: a function with no obligation, and no
caller that has one, builds no query.

Run again while filing (2026-12-22, `yo` 0.2.91, `nix develop`, one `yo check` at a time, load about 13 at the
start and 51 during the last two runs), the reproducer cut to n lines of `if`:

| n | solver | wall s | user s | sys s |
| --- | --- | --- | --- | --- |
| 0 | yes | 8.3 | 8.0 | 0.3 |
| 8 | yes | 9.7 | 8.9 | 0.2 |
| 12 | yes | 18.1 | 15.8 | 0.5 |
| 14 | yes | 95.6 | 58.3 | 11.2 |
| 14 | `YO_Z3_PATH=/nonexistent/z3` | 17.4 | 10.1 | 0.1 |

Each run ended rc=0; the runs with a solver printed `1 obligation(s) proved`.

## Measurements

From the examples lane, which also measured a second form of the same program: the function has no `assert`, and a `main` that asserts
something about its result is what owes the obligation (the callee's body is inlined into the
query). User CPU seconds of one `yo check`, 2026-12-22, a shared 32-thread box at load about 20.
The baseline of an empty function on the same box is 12 to 18 s.

| n                                  | 8    | 12   | 14   | 16          |
| ---------------------------------- | ---- | ---- | ---- | ----------- |
| v0.2.91 `check`                    | 12.5 | 17.7 | 57.5 | over 228 (cut at 300 s wall) |
| v0.2.91 `check`, `YO_Z3_PATH=/nonexistent/z3` | | | 15.4 | 15.9 |
| v0.2.90 `check` (does not prove it) |     |      | 19.3 |             |
| v0.2.90 `yo verify`                |      |      | 66.4 |             |

The time above the baseline grows by a factor of 8 to 9 per two `if`s, which is 3^n.
`cond`, `match` and an `if` whose branches assign nothing stay at the baseline (n = 14: 12.6 to
13.3 s). `if` with and without an `else` both blow up.

## Cause

`_cond_ite` (`src/verifier/vc.yo`, about line 8835 at v0.2.91; the join near line 9042) merges a
reassigned local as `ite(c, value_in_arm, value_before)`. The condition `c` and the arm's value
are both built from `value_before`, so after one `if` the previous term is referenced three
times. The terms are `Rc` nodes and share it, so the term DAG grows linearly.

`encode_term` (`src/verifier/encode.yo`, line 200 at v0.2.91; `_encode_ctor_app` at 180) prints a
term by plain recursion, with no `let` and no name for a shared node, so the SMT-LIB text is the
DAG unfolded into a tree: 3^n nodes. `encode_content` builds that text once per query for the
solver, and the cache key is the sha256 of it (`canonical_query`, `src/verifier/driver.yo`).

A flat `perf` profile of the n = 14 run is `encode_term`, `sha256`'s block function, string
slicing and pushes, `memmove` and `mimalloc`. With no solver nothing is encoded and the time is
the baseline.

## Direction

Print a DAG as a DAG: bind each node with more than one parent to a name (`let`, or a
`define-fun` per node), so the text is linear in the DAG. The cache key then has to be taken over
that form. Any other walk of a `VcTerm` that does not memoize by node has the same cost.

## After PROOF_KERNEL K0

K0 (`plans/backlog/PROOF_KERNEL.md`, on branch `v0292/k0` when this was filed, not on develop) takes the
solver out of the product: `check`, `compile` and `build` build no query and `yo verify` is deleted. From then
on no user command hits this, and the severity falls to S3. What is left:

- The walk (`vc.yo`) and the serializer (`encode.yo`) stay until K4, reached only from
  `tests/internal/verifier*.test.yo` under `YO_TEST_Z3=1` in CI. A `tests/spec`, `std/spec` or
  `std/collections` function of this shape would make that job slow or time it out.
- K4 writes obligations as Lean propositions from the same term DAG. That writer must not print a shared node
  once per parent either.
