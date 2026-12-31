# A generic struct that names itself by its call is not `Send`, `Runtime` or `Comptime`

**Severity:** S2 — a valid program is rejected: a recursive generic struct whose field is written
`Box(Node(T))` satisfies no `where(T <: Send)`. Written `Box(Self)` it does.

**Status:** OPEN. Found 2026-12-29 by the `v96-eval-speed` lane, on develop at `b99d22b843`, while it
repaired a remembered trait answer. By `yo check` alone; no program was run.

## Reproducer

```yo
Node :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, next : Option(Box(Node(T)))));
need :: (fn(generic(T : Type), x : &T, where(T <: Send)) -> unit)({
  _ := x;
});
main :: (fn() -> unit)({
  a := Node(i32)(v : i32(1), next : .None);
  need(&a);
});
export(main);
```

```text
error[E0602]: Type Node(i32) does not implement required trait Send.
```

`comptime_assert(Node(i32) <: Runtime)` and `… <: Comptime` report the missing trait as well. With
`next : Option(Box(Self))` in the same constructor the program checks.

## Where it comes from

By reading the code, with one observation: the memo check mode of a compiler under work found the answer
about `*(Node(i32))` to be `true` once and `false` later. The steps are not traced. While the body of `Node(i32)` is evaluated, `Node(T)` in it is the unfinished
struct: it has the id of the finished one and no fields. The markers of the finished struct are derived
from its fields (`auto_derive_traits_for_struct_type`, `src/evaluator/types/utils.yo`) and asked again
on demand (`type_implements_trait`, step 4b, `src/evaluator/trait-checking.yo`). Two things there meet:

- The guard of step 4b is keyed by the id. Below the open question about `Node(i32)`, the question about
  the unfinished struct is taken for a cycle and answered `false`.
- Asked on its own, the unfinished struct has no field that lacks the trait, so it is answered `true`.

The answer about `*(Node(i32))` so depends on which question is open. The memo of
`_find_matching_generic_impl` must keep the two apart.

A struct's shell is expanded by `resolve_struct_shell`; step 4b reads `field_types` without it.

## Not done

No test in `tests/` yet: the type of `tests/generic-instantiation-compat.test.yo`, "a generic constructor
that names itself by its call", is the one to extend with the markers.

## Its impls are not found either (added 2026-12-31)

`impl(generic(T : Type), Lc(T), Tagged(tag : …))` with `Lc : struct(v : T, next : Option(Box(Lc(T))))`: `c.next`'s payload is still the
placeholder of the recursion, `Box(recur_yo_id_…)`. `n.*.tag()` on it is E0610 and `_tag_of(&c.next)` with `where(T <: Tagged)` is
E0602, while `Self` in the place of `Lc(T)` is right.
