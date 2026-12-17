# `yo fix --errors-as-values` emits the future forms E-6b retires

**Severity:** S2 — a conversion must leave the tree in the one spelling E-6b keeps, but it writes `Future(Result(T, AnyError), Io)` rows and two-argument awaits, so every directory converted after E-6b comes back with the old forms, and the manual documents that output.

Filed 2026-12-06 by lane v85-e6b (ERRORS_AS_VALUES E-6b), which was recording
the tool's cli case when the v0.2.85 tree moved to the one-argument forms.
**Status: RETIRED (2026-12-06).** E-4d deletes `yo fix --errors-as-values` with its
`--errors-as-values` / `--callers` options, its two cli cases and the manual
paragraph, so the tool's retired-form output no longer exists in v0.2.85. The
fix the coordinator had split out of that lane into `v0285/fixeav-tool`
(round B) is not needed: nothing in the tree writes those two spellings through
the tool. See `## Verification` at the end.

## Symptom

`yo fix <path> --errors-as-values` converts handler-style functions into
`Result`-returning ones. Its output spells a converted future with an `Io`
row and awaits it with two arguments, exactly the two spellings
`yo fix --future-io-row` (E-6b) removes from the tree. After E-6b a lane that
runs the tool over a directory re-introduces both, and
`docs/en-US/ERROR_DIAGNOSTICS.md` and `docs/zh-CN/ERROR_DIAGNOSTICS.md`
describe that output ("the row becomes `Io`", `try(io.await(g(a, io), io))`).

The output is valid Yo (both spellings are accepted since E-6a), so nothing
fails: a second pass, `yo fix <paths> --future-io-row`, is needed to bring it
to the tree's spelling, and nobody is told so.

## Reproducer

A scratch copy of `tests/cli-cases/fix-errors-as-values/fixture` (three
files: `legacy.yo`, `lib.yo`, `main.yo`), with the v0.2.84 seed:

```bash
rm -rf <scratch> && mkdir -p <scratch>
cp -r tests/cli-cases/fix-errors-as-values/fixture/. <scratch>/
cd <scratch>
yo fix lib.yo --errors-as-values --callers main.yo --std-path <tree>/std
```

```text
fix: errors-as-values: <scratch>/lib.yo:113: checked_half is not converted: has a contract clause (ERRORS_AS_VALUES §2, invariant 3); convert it by hand
fix: errors-as-values: converted 14 definition(s) (13 now return a Result, 1 with the adapter), 1 left as they are; 166 edit(s) in 2 file(s)
Formatted 1 Yo file(s).
```

rc=0. The rewritten `lib.yo` and `main.yo` contain:

```text
lib.yo:56: double_later :: (fn(x : i32, io : Io) -> Impl(Future(Result(i32, AnyError), Io)))(
lib.yo:63: quadruple_later :: (fn(x : i32, io : Io) -> Impl(Future(Result(i32, AnyError), Io)))(
lib.yo:70: double_later_str :: (fn(s : &String, io : Io) -> Impl(Future(Result(i32, AnyError), Io)))(
lib.yo:65:     v := try(e.await(double_later(x, e), e));
main.yo:36:   g := match(io.await(double_later(i32(5), io), io), .Ok(v) => v, .Err(err) => top.throw(err));
main.yo:37:   h := match(io.await(quadruple_later(i32(5), io), io), .Ok(v) => v, .Err(err) => top.throw(err));
main.yo:39:   k := match(io.await(double_later_str(&s, io), io), .Ok(v) => v, .Err(err) => top.throw(err));
```

Three spelled `Io` rows and four two-argument awaits. A stage-1 binary of the
E-6b tip (`802d043eb`) then rewrites all seven:

```bash
yo fix lib.yo main.yo --future-io-row --std-path <tree>/std
```

```text
fix: future-io-row: made 7 edit(s) in 2 file(s)
```

## Root cause

The tool's emitters predate E-6b; `src/fix-errors-as-values.yo` writes the
forms that were current when it landed (E-2):

- `_ev_convert_def` rewrites a converted definition's row in place:
  `_ev_replace(st, fut.row, (fut.row + usize(1)), String.from("Io"))` puts
  `Io` where `IoExn` stood, so `Future(T, IoExn)` becomes
  `Future(Result(T, AnyError), Io)` (and `Future(T, Io)` for a definition
  whose handler is never used). E-6b's form has no row: the row goes with its
  comma.
- `_ev_await` rewrites the await or spawn of a converted async definition by
  editing its second argument in place ("`B` becomes its `Io`"): an
  `IoExn(io : X, exn : Y)` literal keeps only `X`, a bundle value `b` becomes
  `b.io`, and an `io.async` body's own bundle stays. The call keeps two
  arguments. E-6b's form takes one, the bundle's `Io` being the receiver.
- The header table of `src/fix-errors-as-values.yo` (the `| Today | After |`
  table) and the manual's `--errors-as-values` paragraph describe that
  output, so they say a future has an `Io` row.

What stays two-argument on purpose: an await of an unconverted callee, whose
bundle is the `<e>_bundle := IoExn(...)` place the tool writes for it. That
bundle is not `Io`, and `yo fix --future-io-row` leaves it.

## Required output

Each form the tool writes today, next to the form E-6b keeps for that site:
what the E-6b sweep and `yo fix --future-io-row` produce (the one-argument
await or spawn with the bundle's `Io` as the receiver; the signature without
the `Io` row).

| Site | Written today | The form E-6b keeps |
| --- | --- | --- |
| A converted async definition's result (`lib.yo:56`, `63`, `70`) | `-> Impl(Future(Result(i32, AnyError), Io))` | `-> Impl(Future(Result(i32, AnyError)))` |
| A converted definition whose handler is never used (the same line of `_ev_convert_def` without the `Result` wrap; the fixture has none) | `-> Impl(Future(T, Io))` | `-> Impl(Future(T))` |
| An await of a converted future inside an `io.async` body (`lib.yo:65`) | `try(e.await(double_later(x, e), e))` | `try(e.await(double_later(x, e)))` |
| An await whose bundle is `IoExn(io : io, exn : top)` in a caller (`main.yo:36`, `37`, `39`) | `match(io.await(double_later(i32(5), io), io), …)` | `match(io.await(double_later(i32(5), io)), …)` |
| A `spawn` of a converted future that takes no `Result` (same emitter as the awaits; the fixture has none) | `io.spawn(f(a, io), io)` | `io.spawn(f(a, io))` |

The receiver of the one-argument call is the bundle's `Io`, as
`yo fix --future-io-row` writes it (`a.await(f, b)` is `b.await(f)`), so
that the tool's output is what that tool leaves unchanged.

With the tool go its header table and the `--errors-as-values` paragraph of
`docs/en-US/ERROR_DIAGNOSTICS.md` and `docs/zh-CN/ERROR_DIAGNOSTICS.md`: the
row goes (not "becomes `Io`"), and the example await takes one argument.

## Test

`tests/cli-cases/fix-errors-as-values` and
`tests/cli-cases/fix-errors-as-values-reports` pin today's output: their
`expected_stdout` (the edit count) and `expected_tree` (the hashes of the
rewritten files) pass before the fix, so a re-record alone is not a test that
fails first. The fix lands with both re-recorded and with an assertion that
holds only after it, for example a fourth command in the first case:

```text
! grep -nE "Future\(([^()]|\([^()]*\))*, Io\)|\.(await|spawn)\(([^()]|\(([^()]|\([^()]*\))*\))*, [a-z_.]+\)" lib.yo main.yo
```

whose recorded golden is no output and rc=1 (today the pattern prints exactly
those seven lines and exits 0). A second check of the same kind: after the
fix, `yo fix lib.yo main.yo --future-io-row` over the rewritten files
reports `made 0 edit(s)`.

## Verification (E-4d: the tool is retired)

Lane v85-e4d (ERRORS_AS_VALUES E-4d, branch `v0285/e4d-evaluator`, on
`v0285/e4c2-drivers`): E-4d's census found no definition left in `src/` for the
tool to convert, so the tool is retired in the same release
(`plans/reference/ERRORS_AS_VALUES.md` §2). On that branch:

- `src/fix-errors-as-values.yo` is deleted, and with it `--errors-as-values`
  and `--callers`: their usage strings and the example line are gone from
  `src/main.yo`'s help in both languages.
- `tests/cli-cases/fix-errors-as-values` and
  `tests/cli-cases/fix-errors-as-values-reports` are deleted; the goldens of
  `tests/cli-cases/fix-help` and `tests/cli-cases/fix-help-zh` no longer list
  the option.
- The tool's paragraph is gone from `docs/en-US/ERROR_DIAGNOSTICS.md` and
  `docs/zh-CN/ERROR_DIAGNOSTICS.md`.

`yo fix <path>` (the diagnostics' repairs) and `yo fix <path> --future-io-row`
(E-6b's sweep) remain. What the retired tool could not do, this output among
the shapes E-4d met, is recorded in
`issues/retired/2026-12-05-yo-fix-errors-as-values-drops-a-tuple-tails-parens-omits-the-adapters-import-and-misses-an-rc-receivers-method.md`.
