# A coroutine whose `Yield` spells `static` at a reference resume type is E0923 in its synthesized impl

**Severity:** S3 — a valid program is rejected with a message that points at compiler-synthesized code: a `coro` at `R = &World` whose slot says `Yield := &(i64, static)` cannot be written, even when every item is a module-level place.

Found while probing review finding F2 on `v0289/coro` at `824cfc4e3`. Not fixed on the branch (see Recommendation).

## Symptom

`tmp/fixme.yo`:

```yo
World :: struct(load : i64);
(G_LOAD : i64) = i64(5);
f :: (fn() -> Impl(Coroutine(&World)(Yield := &(i64, static), Return := unit)))(
  coro((first : &World) => {
    yield(&G_LOAD);
  })
);
main :: (fn() -> unit)({
  mut(c) := f();
  w := World(load : i64(5));
  c.resume(&w);
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `arg`: the result is declared over the empty origin `static`, which holds only values that borrow no place, and the value holds `arg`.
  --> auto-generated://
// === START auto-generated code ===
impl(__yo_gen_self, Coroutine(__yo_coro_resume_ty)(Yield : __yo_gen_item, Return : __yo_coro_return_ty, resume : (fn(self : &mut Self, arg : __yo_coro_resume_ty) -> CoroutineState(__yo_gen_item, __yo_coro_return_ty))(__yo_coro_resume(self, arg))))
```

## Root cause

The `Coroutine` impl a `coro` type gets is synthesized with the body `__yo_coro_resume(self, arg)`. The return check reads that builtin call's result as holding every reference argument, `arg` included, so a result type over `static` rejects it. C2 already guarantees that no `Yield` or `Return` value of the body names the per-resume origin, so the call's result holds only what `self` holds.

## Recommendation

Give `__yo_coro_resume`'s result the origin of `self` alone (the coroutine's captures), as C2 makes true, so the synthesized impl type-checks for any `Yield` the body's own checks accept. It touches the origin of a builtin call's result, not the body checks, and C-1's corpus has no row that needs it; schedule it with C-2's `Dyn` rows (v0.2.90), which add the other synthesized `Coroutine` paths.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-coroutine-whose-yield-spells-static-at-a-reference-resume-type-is-e0923-in-its-synthesized-impl.yo` (`scripts/origins-unsound.sh`).
