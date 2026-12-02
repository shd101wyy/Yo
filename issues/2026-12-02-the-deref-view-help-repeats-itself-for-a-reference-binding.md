# E0601's `Deref` view help tells a reference binding to write the argument it already wrote

**Severity:** S3: the help on E0601 for a reference to a `Deref` type at its `Target`'s slot says "lend its view with `&r.*`"; writing `&r.*` gives the same E0601 with the same help, and the form that works, `&r.*.*`, is named nowhere.

**Status:** OPEN.
**Found:** 2026-12-02, on develop 620a59523, while adding E0601's `as_str()` repair
(STD_RUST_ALIGNMENT S-0). A `&String` at a `&str` slot no longer reaches this help (it gets
the `as_str()` repair first); every other `Deref` type still does.

## Reproducer

```yo
{ println } :: import("std/fmt");
P :: struct(n : i32);
takes :: (fn(p : &P) -> i32)(p.n);
f :: (fn(r : &Rc(P)) -> i32)(takes(r));
main :: (fn() -> unit)({
  b := Rc.new(P(n : i32(1)));
  println(f(&b));
});
export(main);
```

`yo check` gives:

```text
error[E0601]: Cannot unify incompatible types:
Expected: "P"
Given: "Rc(P)"
  --> p9.yo:4:36
  |
4 | f :: (fn(r : &Rc(P)) -> i32)(takes(r));
  |                                    ^
help: `Rc(P)` implements `Deref` with `Target` `P`, and nothing dereferences at a parameter: lend its view with `&r.*`
```

Following the help (`takes(&r.*)`) gives the same error at the same place, with the same
help, `&r.*`. `takes(&r.*.*)` type-checks and runs.

## Cause

`_deref_view_lend_help` (`src/evaluator/calls/function.yo`) prints `&${place}.*`, with `place`
the argument's text with its lend marker stripped. That is right for a lend of an owned
place (`&b` → `&b.*`), but `r` is a reference: its `Deref` view is `r.*.*`, one step more.
The argument `&r.*` reaches the check as `r` (the reborrow of a reference is the reference),
so its help prints `&r.*` again. The help has to count the reference layers of the argument's
place and add one `.*` for each.
