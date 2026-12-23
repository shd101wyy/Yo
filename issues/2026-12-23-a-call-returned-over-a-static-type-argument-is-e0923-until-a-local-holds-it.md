# A call returned as `Tuple(&T, i32)` is E0923 at `T := &(str, static)` until a local holds it

**Severity:** S3: a sound program is refused; the rewrite is one binding. v0.2.92 accepts it.

**Found:** 2026-12-23, by lane `array-origins`, from `tests/borrow-spelling.test.yo` on `v0293/static-in-holder`.

## Reproducer

```yo
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : T, n : i32));
impl(
  generic(T : Type),
  W(T),
  pair : (fn(self : &Self) -> Tuple(&T, i32))((&self.x, self.n)),
  again : (fn(self : &Self) -> Tuple(&T, i32))(self.pair())
);
main :: (fn() -> unit)({
  w := W(&(str, static))(x : "xyz", n : i32(1));
  if(w.again().0.*.len() != usize(3), {
    __yo_panic("length");
  });
});
export(main);
```

```text
error[E0923]: Cannot keep this value in `the result`: its type is declared over the empty origin `static` (`Tuple(&&(str, static), i32)`), …
```

`pair` is accepted: a tuple literal is judged element by element.

## Root cause

In the instance the result type spells `static` below a reference, and the `static` is the type argument's. `_mixed_value_offense` (`src/evaluator/utils.yo`) does not trust the type of a call: it may have come from the slot, as `z.as_slice()` takes its type from the parameter it is passed to. So everything the call may hold must be static, and `self` is not.

A result such as `S2(&(str, static), self)`, a struct with a type and an origin argument, is refused by v0.2.92 already, as a literal too: the whole-value check reads the type argument's `static` as the result's own.

## Rewrite

`again : (fn(self : &Self) -> Tuple(&T, i32))({ t := self.pair(); t })`. A local's type comes from the call alone. E0923's help names this.

## Fix

Judge a result by the type its definition writes, where `T` is a variable and spells no `static`, as arguments are. The body's context (`FuncOrAsyncBlockCtx`) keeps only the instance's type. A plain skip would be wrong: `f(o)` with a result of elided origin could be returned as `T`.
