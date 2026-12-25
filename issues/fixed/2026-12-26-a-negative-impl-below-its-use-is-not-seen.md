# A negative impl below its use is not seen

**Severity:** S1: a type that opted out of `Send` crosses a thread boundary without a diagnostic.

- Filed: 2026-12-26, found while making the verdict on overlapping impls independent of their order.
- Seen on compilers of `develop` 65cefd10ab and 7c281c71f9.

## Reproducer

```yo
{ Thread } :: import("std/thread");
P :: struct(v : i32);
main :: (fn() -> unit)({
  h := P(v : i32(1));
  t := Thread(i32).spawn({ h }(io) => h.v);
  _ := t.join();
});
impl(P, !Send);
export(main);
```

This compiles and runs. With the `impl` above `main` it is refused:

```text
error[E0602]: Captured variable 'h' (type P) does not implement Send.
```

`Type.impls(P, Send)`, `Type.impls(W, Send)` for `W :: struct(p : P)`, a `where(T <: Send)` bound and `Arc(P)` for a `!Sync` type depend on the order in the same way. So does a struct in another module when the two modules import each other: `Holder` in `b.yo` holds the `P` of `a.yo`, and the `impl` stands below the import of `b.yo`.

## Root cause

`type_implements_trait` asked the registered negative impls only (`has_negative_impl`, `find_matching_negative_generic_impl`). `impl` registration is order-independent within a module (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`): a statement further down is pending until something forces it. A trait check forces the pending impls of a type when it misses. `Send` and `Sync` do not miss, because they are derived from the fields, so nothing forced the statement that denies them. The struct's own creation then recorded the derived `Send`.

Pending `Drop` impls and pending `Copy` and `Clone` impls had a pass of their own each, for the same reason.

## Fix

One rule for every question that an impl decides and no miss repairs: before it is answered, the pending impls and derives of the type that could answer it are registered (`_register_pending_answers`, `src/evaluator/context.yo`). The move-only question (`Drop`), the copy kind (`Copy`, `Clone`) and the trait check (a negative impl) use it. The question about a struct asks its fields, so `W` is covered through `P`.

A statement that cannot be registered yet waits: while its type is being defined, and for `Copy` and `Clone` while another impl of the type is being registered. A waiting `!Send` or `Drop` answers by its syntax. No answer given while a statement waits is remembered (`pending_answers_waited`).

A type is found by its name, so two forms are not covered by this change: an `impl` through an alias of the type (`Q :: P; impl(Q, !Send)`), and one for a type constructor's type (`impl(generic(T : Type), G(T), !Send)`), whose instances have no name. Both are the lookup of `issues/2026-12-24-a-later-impl-of-a-type-constructors-type-is-not-found.md`.

## Tests

`tests/negative-impl.test.yo`: "a negative impl below its use" and the assertions above it. `tests/cli-cases/check-negative-impl-below-in-an-import-cycle`: the two modules.
