# Three doc examples in std bind a local named `old`, which is E0407

**Severity:** S3 — a documentation defect: the example under `replace` in `std/mem.yo`, the module example above it, and the example under `RefCell.replace_with` do not check. A model that copies the example from `yo context` gets E0407 on its first line.

**Status:** OPEN. Found 2026-12-23 (`plans/backlog/BLOOD_ADOPTION_CANDIDATES.md` §8 F5, probe `p11`), while writing the repair for `issues/2026-12-23-e0901-at-a-field-moved-out-through-a-mut-reference-names-no-repair-that-applies.md`.

## Where

| File | Line | Text |
| --- | --- | --- |
| `std/mem.yo` | 18 | ``//! old := replace(&mut job.name, `test`); // `build` `` |
| `std/mem.yo` | 37 | `/// old := replace(&mut x, i32(2));` |
| `std/sync/refcell.yo` | 176 | `/// old := hits.replace_with(n => (n + i32(1))); // old is 4, the cell holds 5` |

## Reproducer

`issues/repros/2026-12-23-three-std-doc-examples-bind-old-which-is-e0407.yo` is the second example, verbatim, inside a `main`:

```yo
{ assert } :: import("std/assert");
{ replace } :: import("std/mem");

// The doc example of `replace` in std/mem.yo, verbatim, inside a `main`.
main :: (fn() -> unit)({
  (mut(x) : i32) = i32(1);
  old := replace(&mut x, i32(2));
  assert((old == i32(1)) && (x == i32(2)), "replace hands back the old value");
});
export(main);
```

## Output

A stage 1 of develop (reports `yo 0.2.92`), std of `825a73e626`, 2026-12-23:

```text
error[E0407]: "old" names a builtin: a call `old(...)` reaches the builtin before any binding, so this binding could never be what it calls.
  --> issues/repros/2026-12-23-three-std-doc-examples-bind-old-which-is-e0407.yo:7:3
  |
7 |   old := replace(&mut x, i32(2));
  |   ^^^
help: `old` is a builtin; rename the binding (e.g. `old_`)
help: run `yo explain E0407` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

## Root cause

`old` is the contracts' builtin, so a binding of that name is E0407. The body of `replace` itself was renamed (`old_ := unsafe(__yo_ptr_read(p));`); its examples were not. The gate over doc-comment samples, `scripts/check-doc-blocks.py`, fails a sample only on a parse-class code ("looks ONLY at E00xx error codes"), because a sample may be a fragment whose names are not bound. E0407 is a name-resolution code, so the three examples pass the gate.

## Fix direction

Rename the three bindings (`prev`, or `old_` as the diagnostic suggests) and the comment in the third. Then one of:

- add E0407 to the codes `scripts/check-doc-blocks.py` fails on: unlike E0401 it cannot be an artefact of a fragment, since it fires on the binding's own name; or
- leave the gate and accept that it does not see this class.

*Judgment:* the first. A grep of `std/`, `docs/` and `pack/` for a binding named `old` finds only these three, so the gate would be green after the rename.

## Test

With the gate change, `scripts/check-doc-blocks.py` fails on today's tree and passes after the rename. The repro under `issues/repros/` is the failing case until then.
