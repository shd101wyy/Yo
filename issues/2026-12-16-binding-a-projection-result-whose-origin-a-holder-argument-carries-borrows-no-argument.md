# Binding a projection's result whose origin a holder argument's pointee carries is "the projection borrows no argument"

**Severity:** S2 — a valid program is rejected: `f := first(&h)`, where `first` returns `&(String, p)` and `p` is the
origin of `h : &Strs(p)`'s pointee, fails, while the same call used in place (`println(first(&h))`) is accepted. The
diagnostic has no code and names no fix.

- Filed: 2026-12-16 by lane `v91-s2-origins` (Claude Opus 5.5), while writing a caller-side must-reject program for
  `issues/fixed/2026-12-16-a-projection-bound-to-a-local-through-a-reference-field-is-rooted-in-self.md` (a list
  pushed while the bound result lives): the program cannot bind the result at all. Reproduces on the stage 1 of
  `integ/v0290` `06323fc7f`, so it predates that fix.
- Status: open.

## Reproducer

[`repros/2026-12-16-binding-a-projection-result-whose-origin-a-holder-argument-carries.yo`](repros/2026-12-16-binding-a-projection-result-whose-origin-a-holder-argument-carries.yo):

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
Strs :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(xs : &(ArrayList(String), p), i : usize));
first :: (fn(generic(p : Origin), h : &Strs(p)) -> &(String, p))(
  h.xs.index(usize(0))
);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(String).new();
  xs.push(String.from("a"));
  h := Strs(xs)(xs : &xs, i : usize(0));
  println(first(&h));
  f := first(&h);
  println(f);
});
export(main);
```

```text
$ yo check r.yo --std-path ./std      # stage 1 of 06323fc7f
error: Cannot bind `f` to `first(&(h))`: the projection borrows no argument, so its place has no storage to borrow.
   --> r.yo:13:8
   |
13 |   f := first(&h);
   |        ^^^^^
```

## Root cause (not traced to a line)

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) binds a projection's result to the
places of the call's root arguments (`projection_call_root_args`). The result's origin `p` is spelled, and the only
argument it reaches is `h`, whose POINTEE carries it (`h : &Strs(p)`): `projection_call_root_args` says such a
receiver is no root ("the result points where the receiver's references point", the holder walk). `origin_of` walks
the holder there and finds `xs`, which is why the unbound call is judged and accepted; the binding has no such step,
ends with no place, and reports the bare "borrows no argument" error meant for a projection that borrows nothing.

## Fix direction

When a root is carried only through an argument's pointee, the binding takes that argument's held places (what `h`
holds: `xs`, through its own registered entries or `origin_held_by`), as `origin_of` does. Tests: the reproducer as a
language test, and a must-reject program in `tests/origins/unsound/` that binds `f := first(&h)` and pushes onto `xs`
while `f` lives (E0911).
