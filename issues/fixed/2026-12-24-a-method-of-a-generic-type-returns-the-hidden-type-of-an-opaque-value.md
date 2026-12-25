# A method of a generic type returns the hidden type of an `Impl(Trait)` value it holds

**Severity:** S1: wrong code. `xs(usize(0)).get()` on an `ArrayList` of `Impl(Num)` values runs the hidden type's own `get`, not `Num`'s. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.94.

Found 2026-12-24 by lane call-ref-reads, testing [the generic struct over an opaque value](2026-12-23-a-generic-struct-made-by-a-generic-function-shows-the-hidden-type-of-an-opaque-value.md). That fix covers a field read directly, `h.v`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)));
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn(n : i32) -> Impl(Num))(C(n : n));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), H(T), peek : (fn(self : &Self) -> &T)(&self.v));
hold :: (fn(generic(T : Type), v : T) -> H(T))(H(T)(v : v));
list :: (fn(generic(T : Type), v : T) -> ArrayList(T))({
  mut(xs) := ArrayList(T).new();
  xs.push(v);
  xs
});
main :: (fn() -> unit)({
  h := hold(mk(i32(1)));
  println(h.v.get());
  println(h.peek().get());
  xs := list(mk(i32(5)));
  println(xs(usize(0)).get());
  for(&xs, x => {
    println(x.get());
  });
});
export(main);
```

It prints `1`, `1001`, `1005`, `1005`. Expected: `1`, `1`, `5`, `5`. On v0.2.92 the first line is `1001` too. An `Index` impl of one's own and `pop()` behave as `peek`.

## Root cause

A method of a generic type is found by matching the receiver's type against the impl's pattern, `H(T)`, and the matching binds `T` to `Impl(Num)`. `_resolve_one_forall_binding_from` (`src/evaluator/values/impl.yo`) then replaced a bound closure identity with the capture struct it stands for, so that the marker rules judge `T` as a concrete type. An opaque value type is such an identity too (`is_bound_closure_identity`), and `T` became `C`. Every member of the impl was then typed over `C`: the result, a closure parameter, an associated type (`Output` of an `Index` impl, `Item` of an iterator).

With `T` bound right, four more places put the hidden type back:

- `_resolve_some_types_deep` and `_resolve_type_arg_somes` (`src/evaluator/types/function.yo`) read every resolved type variable through to its end when they rebuild a result, so `Option(T)` or a struct over `T` became `Option(C)`.
- A call's result type was given the type of the specialized body as its resolution. The body of `peek` is typed `&C`, and the call's result is the referent `Impl(Num)`, so the resolution became a reference and the C had one `*` too many.
- The memos of associated types, of an impl's captures and of a constructed type are keyed by `type_key`, which is one key for `H(C)` and `H(Impl(Num))`: the first of the two to be asked answered for both.
- A closure's recorded result type is what its body's type resolves to (`src/evaluator/values/anonymous-function.yo`), so `h.map(x => mk(x))` bound `U` to `C`.

## Fix

An opaque value type (`is_opaque_value_type`) binds as itself, and the substitutions leave it as it is. The tests that ask whether a type is still open ask `is_type_variable`, which is false of an opaque type. The C is the same: the type key of an instance reads the hidden type, so `peek` over `H(C)` and over `H(Impl(Num))` is one function. A memo whose answer names types carries the opaque types in its key (`opaque_types_text`), and `_result_with_body_type` leaves the result alone unless the callee's own signature spells it.

What the value is made of is still asked of the hidden type: the marker traits (`type_implements_trait`), the drop of a place in a generic body (`resolve_some_type_param_type`, `src/codegen/exprs/drop-dup.yo`), the C type to collect, and the vtable of a `Box(Dyn)`.

Such a call now returns the `Impl(Num)` that another call declared, which the origin rule read as an opaque result of its own: `h.put(x)` takes `&mut self`, so every value of `mk` counted as holding a reference, and a later `HashMap(i32, type_of(mk(…)))` was E0909. `note_opaque_result_origins` leaves out an opaque type that the call was given, in an argument or a type argument, and one whose own signature has no parameter that a reference could come through (`OpaqueLends`, `src/types/utils.yo`).

`fn(v : &T) -> T` is one C function for every opaque type over one hidden type, so its parameter ABI reads an opaque type as the hidden one (`_layout_carries_origin`), whatever the calls that made the values lent.

## Test

`tests/opaque-generic-method.test.yo`.
