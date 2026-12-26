# A generic impl's bound that names its own parameter is not judged when another bound is checked

**Severity:** S2 — an invalid program is accepted: `Box(Plain)` meets `where(T <: Eq(T))` although `Plain` has no `Eq`.
The error comes later, from inside the impl's body, and only if the callee compares.

- Filed: 2026-12-24, found by the YIR `calls` lane from a `no-callee` fault in the lowering of `Box(T)`'s `==`
  (`std/prelude.yo`) at `T := Dyn(Error)`.
- Related: `2026-11-19-a-blanket-over-a-reference-whose-where-mentions-its-binder-is-never-judged-at-dispatch.md` has the
  same clause shape, with the opposite effect (a valid call rejected).
  `2026-11-13-a-method-call-ignores-a-generic-impls-where-clause.md` is about method calls; it says that a trait query
  honours the clause, which is true only of a clause whose trait does not name the impl's parameter.

## Reproducer

```yo
Plain :: struct(n : i32);
wants :: (fn(generic(T : Type), a : &T, where(T <: Eq(T))) -> i32)(i32(1));
boxed :: (fn(a : &Box(Plain)) -> i32)(wants(a));
export(boxed);
```

`yo check` accepts it (v0.2.92 over the tree's std, rc 0), and the same call in a `main` compiles and runs. Expected: E0602
at `wants`, as `wants` gives for a bare `&Plain`:

```text
error[E0602]: Type Plain does not implement required trait (== : fn(lhs : &Self, rhs : &Plain) -> bool, != : fn(lhs : &Self, rhs : &Plain) -> bool).
```

`Option(Plain)` and `Rc(Plain)` are accepted as well.

## Which clauses are judged

With `My :: (fn(comptime(V) : Type) -> comptime(Type))(struct(v : V));` and a callee bounded by the same trait:

| The impl | `&My(Plain)` at the bound | Correct |
| --- | --- | --- |
| `where(T <: Tag), My(T), Tag(…)` (a plain trait) | E0602 | E0602 |
| `where(T <: Conv(i32)), My(T), Conv(i32)(…)` (a constructed trait, no parameter) | E0602 | E0602 |
| `where(T <: Eq(T)), My(T), Eq(My(T))(…)` (a trait over the impl's parameter) | accepted | E0602 |

When the callee does compare, the error is raised in the impl's body. For `a.* == b.*` on two `&Box(Plain)`:

```text
error[E0610]: No matching call found for operator "==" with receiver type "Plain"
note: raised here, inside the standard library
      --> std/prelude.yo:10985:57
```

For a `Box(Dyn(Speak))` it does not name the cause at all:

```text
error[E0604]: Function body has type `unit`, but the declared result type is `bool`.
```

## A valid program instantiates such a body too

```yo
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");
{ AnyError } :: import("std/error");
(g_errs : RefCell(ArrayList(AnyError))) = RefCell(ArrayList(AnyError)).new(ArrayList(AnyError).new());
note :: (fn(e : AnyError) -> unit)({
  g_errs.with_mut({ e }(xs) => xs.push(e));
});
export(note);
```

`check` accepts it, rightly. On the way the evaluator instantiates `Box(T)`'s `==` at `T := Dyn(Error)`, which cannot be
typed, and drops the error. The YIR builder is handed that body and refuses it: `[yir] fault no-callee: … the callee `==` is
neither a function nor a closure`.

## Root cause

Not traced in this case. The 2026-11-19 issue traces the shape: `try_match_generic_impl`'s where pass
(`src/evaluator/values/impl.yo`) asks with the clause's trait as it was stored when the impl was registered, `Eq(T)` over
the impl's own parameter. That trait is no type's, so the clause is left unjudged instead of being asked as `Eq(Plain)`.

## Test

With the fix, in `tests/`: `comptime_expect_error` for the reproducer with `Box`, `Option`, `Rc` and the user's `My`, each
naming E0602, beside the accepted `My(i32)`.

## Fix

Fixed 2026-12-25 (v0.2.95). `try_match_generic_impl` left out every clause whose trait still named a type variable after
the substitution test, and it tested the stored trait. A clause over the impl's own parameters is now judged with the
parameters replaced by what the match bound them to, whenever the answer is asked for with the clauses enforced and the
bound type is known. Where the bound type is still open, the clause waits for the instance. Test:
`tests/impl-bound-own-parameter.test.yo`.
