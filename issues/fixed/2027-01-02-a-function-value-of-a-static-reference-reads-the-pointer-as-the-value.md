# A function value of a static reference reads the pointer as the value

**Severity:** S1: a right program reads memory of another object, and nothing is said.

**Fixed:** v0.2.100, with `tests/kept-reference-by-pointer.test.yo`.

```yo
{ println } :: import("std/fmt");
P :: struct(a : i64, b : i64, c : i64);
K :: P(a : i64(7), b : i64(8), c : i64(9));
show :: (fn(v : &P) -> unit)(println(`${v.a} ${v.c}`));
call :: (fn(h : (fn(v : &(P, static)) -> unit)) -> unit)(h(&K));
main :: (fn() -> unit)(call(show));
export(main);
```

It prints `7 9`. Without optimization v0.2.99 prints two other numbers, such as `101372524023072 101372523946800`, through C and through LLVM. With `--optimize 2` the C compiler inlines the call and happens to give the right ones.

A `&Dyn(Fn(v : &(P, static)) -> unit)` over a closure whose parameter is a `&P` was invalid C (`passing 'P *' to parameter of incompatible type 'P'`).

## Root cause

A function that takes any `&P` stands where one of a `&(P, static)` is asked for, and the two function types are one type: an origin is no part of a type's identity. But the way a `&T` is passed depends on the origin (`fn_param_is_ptr_borrow`: a `static` slot is a pointer, an elided one a copy). So the call through the value passed a pointer, and `show` took a `P` by value. The cast of the function pointer in the emitted C hid it.

## Fix

What is called by its type alone takes each `&T` by pointer, whatever its origin (`fn_value_param_is_ptr`, `src/types/utils.yo`): a function value, and the `call` slot of a `Dyn(Fn(...))`, as the slots of a `Dyn`'s methods did already (`dyn_method_slot_is_ptr`). The value of a function that takes the copy is a function that converts (`fn_value_c_name`, `src/codegen/functions/declarations.yo`), and the wrapper behind a `Dyn` passes what the pointer leads to.
