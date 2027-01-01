# A generic function that passes on a reference parameter lends the parameter's slot when `T` is a reference

**Severity:** S2: valid programs are refused. v0.2.92 accepts two of the shapes and compiles them to correct C; develop refuses them.

**Status:** FIXED in v0.2.99.

**Found:** 2026-12-23, by lane `array-origins`, writing controls for `v0293/instance-static`.

## Reproducer

```yo
_id :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> &(T, p))(x);
_id2 :: (fn(generic(T : Type, p : Origin), x : &(T, p)) -> &(T, p))(_id(x));
main :: (fn() -> unit)({
  k := i32(3);
  r := &k;
  t := _id2(&r);
  if(t.*.* != i32(3), {
    __yo_panic("n");
  });
});
export(main);
```

`yo check` on develop `2f247cc007` with the three lane branches of `272547e6d1`; the binaries of three other lanes say the same:

```text
error[E0912]: A projection yields a place reached from one of its `&`/`&mut` parameters, and `_id(x)` points into `x` it…
```

With `_id2(&k)`, where `T` is `i32`, the program is accepted.

## Shapes

`_mk` is `(fn(generic(T : Type, p : Origin), x : &(T, p), n : i32) -> Tuple(&(T, p), i32))((x, n))`. `_mk2` has the same signature and the body in the table. It is called with `&r`, so `T` is `&i32`.

| Body                                              | v0.2.92 | develop |
| ------------------------------------------------- | ------- | ------- |
| `_id(x)` (above)                                  | accept  | E0912   |
| `{ t := _mk(x, n); t }`                           | accept  | E0912   |
| `_mk(x, n)`                                       | E0604   | E0604   |
| `_mk(x, n)`, `x : &(&i32, p)` written in `_mk2`   | E0604   | E0604   |
| `_mk(&x.*, n)`                                    | accept  | accept  |

The E0604 reads: "Function body has type `Tuple(0 : &&&i32, 1 : i32)`, but the declared result type is `Tuple(0 : &&i32, 1 : …`". The first two rows compiled with v0.2.92 run clean under ASan, and the emitted C passes `x` on as it is.

## Cause (read from the messages, not traced)

`x` has the type `&&i32` and the slot is `&(T, p)`. `T := &i32` takes `x` as it is. The call takes `&x` instead, the address of the parameter's own slot, with `T := &&i32`: hence the third `&` in E0604. v0.2.92 did the same in the types and passed `x` in the C. Since #2651 (`19bcf423c8`) a borrow of a place that holds a reference names that place, so the wrong lend is now also an escape of `x`.

The refusal is right for a slot that is lent. The lend is the fault.

## Rewrite

`_id(&x.*)`: a reborrow of what `x` refers to. Both versions accept it.

## Related

`issues/fixed/2026-12-22-a-generic-reference-parameter-over-a-reference-instance-is-lent-one-pointer-too-many.md` is the same shape at a `&H(T)` slot: there `yo check` accepts and the C does not compile.

## Fixed

The slot `&(T, p)` at `T := &i32` takes `x`, a `& &i32`, as it is. Both call paths ask `argument_of_reference_slot` (`src/evaluator/calls/helper.yo`) now: a name keeps its own type at a slot over a reference, and any other operand is evaluated for the slot's type. The argument is no lend of the slot then, and `_arg_lends_slot` (`src/evaluator/utils.yo`) counts the references of the name's own type.

Test: `tests/reference-type-arguments-nested.test.yo`, "a generic function that passes on its reference parameter".
