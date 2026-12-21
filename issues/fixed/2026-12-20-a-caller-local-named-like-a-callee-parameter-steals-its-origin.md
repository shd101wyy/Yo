# A caller local named like a callee parameter steals the parameter's origin, so a returned closure loses its capture borrow

**Severity:** S1 — a program that reads a freed value is accepted (`yo check` rc=0) and crashes under
AddressSanitizer (heap-use-after-free), or returns a closure whose borrow the checker never registered.
With a caller local named `f` (the callee parameter's name), `ret_cap`'s returned closure is no longer
second-class: `bind g` registers no root, a later move of the captured `String` is not E0911, and the call
to `g()` reads freed storage. Renaming either binding makes the same program reject as E0909.

- Filed: 2026-12-20, by the `v91-closures` lane (P4-1), on `v0291/closures-p41`.
- Component: `src/evaluator/utils.yo` (`_holder_roots_into`, `_holder_roots_named_into`,
  `_holder_roots_of_name`, `local_borrow_joins_clear`).
- Status: FIXED (`92dbcbc07d`, `v0291/closures-p41`): the stage-1 build from that head rejects the reproducer
  (`error[E0909]`: `` `g` would outlive `f` ``) and `tests/origins/unsound/p4-1-caller-local-param-name-collision.yo`
  passes its `// expect: E0909`; see Fix below.

## Reproducer

`issues/repros/2026-12-20-a-caller-local-named-like-a-callee-parameter-steals-its-origin.yo`
(and `tests/origins/unsound/p4-1-caller-local-param-name-collision.yo`):

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
ret_cap :: (fn(f : &Impl(Fn() -> u8)) -> Impl(Fn() -> u8))({ f }() => f());
take :: (fn(s : String) -> usize)(s.len());
main :: (fn() -> unit)({
  mut(s) := String.from("0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz");
  (f : Impl(Fn() -> u8)) = ({ &s }() => s.byte_at(usize(0)));
  g := ret_cap(&f);
  n := take(s);
  println(`OUT: ${(n + usize(g())).to_string()}`);
});
export(main);
```

`yo-p41 check <repro> --std-path ./std` → rc=0. Compiled with `--optimize 1 --sanitize address --cc clang`
and run: AddressSanitizer heap-use-after-free, READ of size 1 in `g()` after `take(s)` freed `s`.

The same program with the caller local named `other` (`ret_cap(&other)`) is rejected:
`error[E0909]: \`g\` would outlive \`f\` (the capture \`f : &f\` at the closure literal): \`f\` is dropped first, and
the closure would point at freed storage.` The only difference is the name `f`.

## Root cause

`_holder_roots_into` (R-READ's atom hook) read the holder's roots by the atom's name and module only:
`_holder_roots_named_into` matched `info.name == hv_name && info.decl.*.module_path == hv_decl.*.module_path`
against the program-wide `g_local_borrows` table. Evaluating a callee body runs with the caller's borrow
entries still live in that table. When the caller's local is named `f` (same as the callee's `&Impl` parameter),
the callee's `f` atom resolves to the caller's borrow `[s(imm)]` instead of the parameter `[f(imm)]`. The
closure literal's capture record then sees no borrow on `f` (the capture's `root_id`/parameter check fails),
so `type_holds_closure_loans` is false for the returned `Impl(Fn() -> u8)`, `bind g` registers no root (the
`[n2b] bind g` line is absent), and the move of `s` after `g` is not E0911. `local_borrow_joins_clear` had the
same name+module match, so a same-named caller join entry could be cleared from the callee frame too.

## Fix

`_holder_roots_into` now resolves the atom's binding in `env` and passes that binding's declaration token
(`_lb_same_decl`: name, declaration character and module) to `_holder_roots_of_name` / `_holder_roots_named_into`
with `strict : true` (`_holder_roots_named_into` and `_holder_roots_of_name` gained a `(strict : bool) ?= true`
parameter; the lenient name+module match stays for an atom whose binding is no longer in scope — a match arm
binding whose frame ended). `local_borrow_joins_clear` matches with `_lb_same_decl` too.
Seed check of `src/evaluator/utils.yo` rc=0. The reproducer is pinned as
`tests/origins/unsound/p4-1-caller-local-param-name-collision.yo`. Since H5 (`295140f179`: a returned closure
over a `&T` parameter re-roots at the caller's call) the rejection moved to the caller's move: `g` borrows `s`
through `f`, and `take(s)` is ``error[E0911]: Cannot move `s` here: `g` borrows `s` with `&` and is still live``
(stage 1 `yo-p41d`), so the row expects E0911. With the origin stolen, `g` holds no loan and the move is accepted.
