# The chunked-emission gate prints its exit statuses and hollow counts and enforces none of them

**Severity:** S3 — a CI gate that could pass on a failed compile. No wrong result is known to have passed it: the two
latest green develop runs (`a35f16c908`, `5d68fa0a3f`) show rc 0 for both builds and `hollow=0` for both emissions.

- Filed: 2026-12-23 (found by the coordinator reading `scripts/bootstrap/chunked_gate.sh`).
- Status: fixed 2026-12-23 (branch `v0293/chunked-gate-rc`).

## What was wrong

1. `echo "$(echo "$side" | tr ...)_EMIT_RC=$?"`: the command substitution runs first, so `$?` is `tr`'s status and the
   line always said 0. A failing emission was noticed only when its file was missing or empty.
2. `SINGLE_BUILD_RC` and `CHUNKED_BUILD_RC` were printed and not tested. A failed build was noticed by the missing
   binary, which a binary left in `/tmp` by an earlier run hid. A stale emission hid a missing one the same way.
3. The `hollow=` counts were printed and not tested, though the comment beside them says that a hollow emission makes
   the byte comparison vacuous.
4. `SIDE=compare` accepted two empty files as identical.

## Fix

The script removes this run's outputs before it starts, and each status, each output file and each hollow count ends the
gate with `GATE_FAILED: <what>` and exit 1. The printed lines keep their format.

## Test

By hand, with a stand-in compiler (a shell script that fails on request), each path through the old script and the new
one:

| case | old | new |
| --- | --- | --- |
| everything succeeds | 0 | 0 |
| an emission exits 9 after writing its file | 0, "holds" | 1 |
| the same with `SIDE=single` | 0 | 1 |
| a build exits 7, a binary from an earlier run is there | 0, "holds" | 1 |
| a build exits 7 after writing its binary | 0, "holds" | 1 |
| a build exits 0 and writes no binary, an old one is there | 0, "holds" | 1 |
| an emission exits 0 and writes no file, an old one is there | 0, "holds" | 1 |
| both emissions hollow, whole gate and `SIDE=compare` | 0, "holds" | 1 |
| `SIDE=compare`, both files empty | 0, "holds" | 1 |
| `SIDE=compare`, both files missing | 1, "broken" | 1 |
| the emissions differ | 1, "broken" | 1, "broken" |
