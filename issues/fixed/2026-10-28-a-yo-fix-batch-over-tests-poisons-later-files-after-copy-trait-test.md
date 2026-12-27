# A `yo fix` batch over `tests/` rejects later files' std `clone()` of a `mut` global after `copy_trait.test.yo`

**Severity:** S2: a plain `yo check` over several files refuses a valid one
(update 2026-12-26; filed as S3, for `yo fix` alone: a migration tool misreports
files it never changes). In one
`yo fix ./tests --migrate rc-clone` run, every file evaluated after
`tests/copy_trait.test.yo` that reads a `mut` global through std's
`clone()` "does not evaluate" (E0916), so its copies are not migrated. Each
file alone evaluates. A plain `yo check` over several files is affected too
(update 2026-12-26).

> Found 2026-10-28 by the V2c rc-clone sweep of `tests/`: all 88
> `tests/internal` files that import `src/utils.yo` (`g_current_owner.clone()`)
> or `src/diagnostics.yo` (`g_error_format.clone()`) were reported as not
> evaluating. The sweep works around it by running `tests/internal` as its
> own batch.

## Reproducer

`tmp/zz_probe.yo`:

```yo ignore
{ String } :: import("std/string");
(mut(g_s) : String) = String.from("x");
read_s :: (fn() -> String)(g_s.clone());
export(read_s);
```

```bash
yo fix tests/copy_trait.test.yo tmp/zz_probe.yo --migrate rc-clone --dry-run --std-path ./std
# fix: tmp/zz_probe.yo does not evaluate; ...
YO_DEBUG_FIX=1 ...   # error[E0916]: Cannot lend `g_s` to `g_s.clone` ...
yo fix tmp/zz_probe.yo --migrate rc-clone --dry-run --std-path ./std            # clean
yo check tests/copy_trait.test.yo tmp/zz_probe.yo --std-path ./std              # clean
```

Bisected over the 740 non-internal `tests/` files (`yo fix` with the probe
appended): `tests/copy_trait.test.yo` alone poisons.

## Suspected cause (not yet confirmed)

`copy_trait.test.yo` checks rejected impls with `comptime_expect_error`, among
them the blanket `impl(generic(T : Type), T, Copy())` ("only a value type").
Under `yo fix` the expected error is still raised, but an impl registered
before the rejection seems to stay in the process-wide trait registry, so in a
later file `String`'s `clone()` resolves to a candidate defined outside std
and `_is_structural_clone_call` (`src/evaluator/calls/function.yo`) no longer
exempts the receiver from E0916. `yo check` evaluates the same file without
leaving it behind, so the difference is in the migration mode's evaluation of
`comptime_expect_error` bodies.

## Workaround

Run `tests/internal` (or any file that reads a `mut` global through
`clone()`) as a separate `yo fix` batch.

## Update 2026-11-09: not specific to `rc-clone`

`rc-clone` was retired with every migration except `deref`
(`vbd/retire-migrations`), but the poisoning outlives it: the same batch
reproduces with the surviving mode and with the plain repairs (tree binary of
that branch, and the v0.2.76 seed):

```bash
yo fix tests/copy_trait.test.yo tmp/zz_probe.yo --migrate deref --dry-run --std-path ./std
# fix: tmp/zz_probe.yo does not evaluate; ...
yo fix tests/copy_trait.test.yo tmp/zz_probe.yo --dry-run --std-path ./std
# fix: tmp/zz_probe.yo has errors, but no machine-applicable repair was available
yo fix tmp/zz_probe.yo --dry-run --std-path ./std                                  # clean
yo check tests/copy_trait.test.yo tmp/zz_probe.yo --std-path ./std                 # clean
```

So the leak is in how `yo fix` evaluates a batch, not in a migration's
recorder.

## Update 2026-12-26: a plain `yo check` is affected too

The two commands above that end in "clean" for `yo check` no longer do. The
test file is called `tests/copy-trait.test.yo` now. The released v0.2.94, with
its own std, and the tree's compiler of 65cefd10ab both refuse the probe:

```bash
yo check tests/copy-trait.test.yo tmp/zz_probe.yo   # E0916 on `g_s.clone()`, 1/2 file(s) passed
yo check tmp/zz_probe.yo                            # clean
```

It was found by checking all the test files in one process, with the compiler
of 65cefd10ab:

```bash
yo check $(ls tests/*.test.yo) --std-path ./std     # 288/289 file(s) passed
```

The one failure is `tests/package-tree-hash.test.yo`, which imports
`src/diagnostics.yo` through `src/fetch.yo` and `src/manifest.yo`:

```text
error[E0916]: Cannot lend `g_error_format` to `g_error_format.clone` (the receiver of a `self : &Self` method): ...
   --> src/diagnostics.yo:37:34
```

The same trigger file and the same message suggest one cause, but that is a
guess: neither the cause suspected above nor the date from which `yo check`
fails has been looked into. The sentence above that `yo check` leaves nothing
behind no longer holds.

## Fixed 2026-12-27 (v0.2.95)

The cause was not the rejected impls. `copy-trait.test.yo` and `impl.test.yo`
each have a hand-written generic `Clone` (`impl(generic(T : Type), _CtHand(T),
Clone(...))`), and one such impl anywhere made E0916 refuse `g.clone()` of every
`mut` global: the check read a coarse pre-filter ("may this impl's pattern match
the receiver?") as an answer. Now only an impl that can be the receiver's own
counts (`_receiver_could_be`, `src/evaluator/values/impl.yo`;
`tests/global-clone-beside-a-generic-clone.test.yo`).

`yo check tests/copy-trait.test.yo zz_probe.yo` and `yo check tests/impl.test.yo
zz_probe.yo` fail with v0.2.94 and pass now.
