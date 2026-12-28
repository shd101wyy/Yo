# `check --watch` says that a type is incompatible with itself after an edit in a dependency

**Severity:** S3: a watch round reports a false E0601 on code that did not change. A cold `yo check` accepts the same tree. No wrong code is accepted.

**Status:** FIXED (found and fixed 2026-12-28, while the time of an edit was measured for `plans/backlog/COMPILE_TIME.md` A5). Test: `tests/internal/check-watch.test.yo`, "watch: a generic type of a module that stays is made again for a type of a module that is evaluated again".

## Reproduction

In the compiler's own tree, about 85 s for the first check and 40 s for the round:

```bash
yo check src/value.yo src/utils.yo --std-path ./std --watch &
sed -i 's/taken < usize(12)/taken < usize(13)/' src/utils.yo
```

The first check passes. The round after the edit says:

```text
error[E0601]: Cannot unify incompatible struct types: "ConstantPlaceOf(Rc(Self))" and "ConstantPlaceOf(Rc(Self))"
    --> src/value.yo:384:14
    |
384 |             (afs.len() != bfs.len()) => false,
    |              ^^^
watch: revalidated 43 definition(s), rechecked 1 file(s), 1 failed (37095ms)
```

The edit changes one number in the body of one function of `src/utils.yo`. `yo check src/value.yo` of the edited tree passes.

`src/version-cache.yo`, which few modules import, does not show it: 35 definitions are evaluated again and the only error is one that the first check has too.

A small project shows it too:

```yo
// items.yo
{ ArrayList } :: import("std/collections/array-list");
Items :: (fn(comptime(T) : Type) -> comptime(Type))(struct(items : ArrayList(T)));
export(Items);
```

```yo
// node.yo; width.yo holds one function, whose body is edited
{ width } :: import("./width.yo");
{ Items } :: import("./items.yo");
PlaceOf :: (fn(comptime(V) : Type) -> comptime(Type))(struct(root : V));
Node :: enum(Lent(place : Rc(PlaceOf(Rc(Self)))), Many(fields : Items(Rc(Self))));
impl(Items(Rc(Node)), size : (fn(self : &Self) -> usize)(self.items.len()));
impl(Node, tag : (fn(self : &Self) -> usize)(width()));
same :: (fn(a : &Node, b : &Node) -> bool)(
  match(a, .Many(xs) => match(b, .Many(ys) => (xs.size() == ys.size()), _ => false), _ => false)
);
export(Node, same);
```

## Cause

The cache of compile-time calls (`g_comptime_fn_caches`, `src/evaluator/calls/comptime-fn.yo`) is one for the process and nothing removed an entry when a module was evaluated again. An impl that calls the edited function sends its module to the file-level path: `node.yo` is evaluated again and has a new `Node` with the id of the old one, because ids are stable. The module of the generic type (`items.yo`) stays. So `Items(Rc(Node))` finds the entry of the old `Node` and gives a type whose fields hold the old one. The two are taken for one type until the comparison reaches `PlaceOf(Rc(Self))`, a struct that the new round made with an id of its own.

## Fix

`mm_invalidate_document` drops the entries that have an argument with a type declared in a module that it removes (`purge_comptime_calls_with_types_of`).

A second holder of the old `Node` was the registry of finished types (`g_enum_finals`, `g_struct_finals`): it keeps the first type registered for an id, and a type has the same id when its module is evaluated again. While the new `Node` was made, its self-shell therefore resolved to the old one, and `PlaceOf(Rc(Self))` was built over that. `forget_type_finals` (`src/types/creators.yo`) drops these entries in the same step.
