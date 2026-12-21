# In an `AllowUnsafe` file, a reborrow of a reference binding registers no borrow: safe code reads a dropped value

**Severity:** S1 — memory safety: in a module with `pragma(Pragma.AllowUnsafe)` (and in every std module, which
is privileged), safe code reads a value after a write through the reference it was reborrowed from dropped it.
No `unsafe` block is involved: the pragma alone turns the check off.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` while probing rule P of `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`
  (the probes' store needs the pragma, and `r := &a.*` there registered nothing).
- Status: fixed on branch `v0291/fix-allow-unsafe-reborrow` (lane `v91-fix-l-open`). Present on develop `425e1e8ea3`
  and `5332db3a3a`; not part of the A4-lend fix.

## Reproducer

`issues/repros/2026-12-21-in-an-allow-unsafe-file-a-reborrow-of-a-reference-binding-registers-no-borrow.yo`:

```yo ignore
pragma(Pragma.AllowUnsafe);
mut(x) := Option(String).Some(String.from("hello, a string long enough to live on the heap"));
a := &mut x;
r := &a.*;
match(r, .Some(s) => {
  a.* = .None;          // drops the `String` `s` points at
  println(s.as_str());  // prints an empty line
}, .None => ());
```

`yo check` accepts it, and the program prints an empty line instead of the string. The same program without
the pragma is rejected:

```text
error[E0911]: Cannot write `a` here: `s` borrows `a` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `a`, the places
```

## Root cause

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) sets `place_has_deref` for
any `*` hop when the file is privileged (`is_implicitly_unsafe_capable_file`), and a place with a deref
registers no local borrow (`lb_place` is `.None`). The exemption exists for the prelude's borrowed `for`,
which binds `x := &mut ptr.*` through a raw pointer guarded by the runtime borrow flag. A reference binding's
own deref (`&a.*` with `a` a reference binding, `d_is_reference_deref` a few lines below) is not a raw pointer:
its place is `a`, which the safe rule tracks. The exemption should cover a `*` hop over a raw pointer only.

The same exemption covered every `*` hop of a local borrow in a privileged file, so `r := &mut a.*`, a field
through a reference binding (`r := &a.*.s`) and a reborrow through a `&mut` parameter (`r := &a.*` in
`f(a : &mut Option(String))`) were accepted too, all probed on `bin-f1`; each is E0911 without the pragma.

## Fix

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) runs its `*`-hop
classification in privileged code as in safe code. A hop safe code admits (a reference binding's own deref,
a reference field's, a read-only handle's, a deref-forwarding step) is now tracked as in safe code: the
binding registers its borrow of the place (`lb_place`). Only a hop safe code rejects, a raw pointer's, keeps
the privilege: in safe code it is still an error, in a privileged file it sets `place_has_deref`, so the
prelude's borrowed `for` (`x := &mut ptr.*`, guarded by the runtime borrow flag) is unchanged.

### Census (FABLE-PREEXISTING-S1-CUT-RULING-2026-12-21 §5)

Every privileged file is re-checked by the change. With the census stage 1 (`bin-h5b`, built from
`f80cebb75b`, this branch over the loop-head fix), `check ./std --require-solver` and `check ./src
--require-solver` report **no new E0911**: the only errors in either are the loop-head branch's three D11a
spec errors, identical with that branch's own stage 1 and fixed there. std and `src/` do reborrow through
reference bindings in privileged code (`std/fs/walker.yo` `bs := &pattern.*`, `std/string/unicode.yo`
`bytes := &input.*`, `src/evaluator/calls/helper.yo` `input := &tok.*.input.*`, the async codegen's
`&b.*.*.analysis…`); each now registers its borrow and none conflicts.

## Verification

Rows: four G-B programs `tests/origins/unsound/allow-unsafe-*.yo` (`&a.*`, `&mut a.*`, `&a.*.s`, a `&mut`
parameter) with a positive twin, and three `comptime_expect_error` rows and one test in
`tests/privilege-pragma.test.yo`.

- Before (`bin-f1`): every negative is accepted (the two drop rows print an empty line); the twin runs clean.
- After (stage 1 `bin-h5d`, built from `b07c20875b` on develop `e8945b56ac`; the head on develop `33d37c0599`
  has the same `src/` and `std/`): 4/4 negatives E0911, twin RUN-OK. `check ./src` and `check ./std
  --require-solver` rc=0; 21 borrow and origin language files rc=0, with `tests/privilege-pragma.test.yo` 8
  passed and `tests/unsafe-cell.test.yo` 29 passed (re-run after develop's #2594); `origins-unsound.sh` 4 shards,
  833 passed, 0 failed; `origins-corpus.sh today` 152 passed, 0 failed; seven `tests/internal` files rc=0.
