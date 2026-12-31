# A generic recursive constructor over a type parameter runs away minting structs (SIGSEGV)

**Severity:** S2 — a valid generic recursive type constructor over a type parameter (`L :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, next : Option(&L(T))))`) sends the evaluator into unbounded struct minting and crashes with SIGSEGV (rc 139) instead of a diagnostic or a type. Found while probing RN (`issues/fixed/2026-12-19-a-recursive-origin-parameterized-constructor-leaves-a-recursion-placeholder-in-its-field-types.md`); reproduces on develop without the arena code.

**Found:** 2026-12-18, probe `tmp/rn-g4.yo`. **Status:** fixed in v0.2.96.

The memo keeps no call whose argument is a type variable, and it was not ASKED for one either, so `L(T)` in the body of
`L` at a type variable missed the entry of the call in progress and evaluated the body again. The calls in progress are
now asked for such a call (`_calls_in_progress`, `src/evaluator/calls/comptime-fn.yo`). A constructor that names itself at
a type that grows (`L(Option(T))`) has no finite type and is E1106. Tests: `tests/generic-instantiation-compat.test.yo`,
"a generic constructor that names itself by its call".

## Reproducer

```yo
{ println } :: import("std/fmt");
L :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, next : Option(Box(L(T)))));
f :: (fn(n : &L(i32)) -> i32)(match(n.next, .Some(c) => (n.v + c.v), .None => n.v));
main :: (fn() -> unit)({
  a := L(i32)(v : i32(1), next : .None);
  println(f(&a));
});
export(main);
```

On a stage 1 built from `f40e838006` (and the v0.2.90 seed):

```text
$ YO_DEBUG_TMINT=1 yo check tmp/rn-g4.yo --std-path ./std
...
[tmint-mint] struct_tmp__rn_g4_L_r0c48_n9661
[tmint-mint] struct_tmp__rn_g4_L_r0c48_n9662
[tmint-mint] struct_tmp__rn_g4_L_r0c48_n9663
rc=139 (SIGSEGV)
```

The same runaway appears without `Box` (`Option(&L(T))`, `Option(&(L(T), static))`) and with the
generic-origin spelling (`_Node :: (fn(generic(p : Origin)) -> comptime(Type))(struct(v : i32, next : Option(&(_Node(p), p))))`).

## Root cause

Not traced to a line. The type constructor `L(T)` evaluates its own body, which calls `L(T)` recursively
(under `Option`, `Box` or `&`). The in-progress temp cache entry for `L` is keyed on the argument values, and
at `T` being the open parameter (`SomeT`) the recursive call does not hit the entry: each level's `L(T)` mints
a fresh `struct_tmp__<module>_L_r0c48_n<k>` and the argument `T` never becomes concrete, so the mint loop never
terminates. A plain recursive struct (`Self`) and an origin-parameterized constructor that recurses on the
same origin bind fine; the generic-`Type` recursion is the missing case.
