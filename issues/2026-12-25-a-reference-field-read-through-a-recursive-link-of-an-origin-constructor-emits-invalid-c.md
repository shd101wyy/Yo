# A reference field read through the recursive link of an origin-parameterized struct emits invalid C

**Severity:** S2 — a right program passes `yo check` and fails in the C compiler.

- Filed: 2026-12-25 by the lane of E0958. Status: open. Reproduced with a stage 1 of develop `29e52ed805` and three branches since merged (Linux, clang 21).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Nd :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : &(String, p), i : i32, next : Option(Box(Nd(p)))));
main :: (fn() -> unit)({
  x := String.from("x");
  y := String.from("y");
  n := Nd((x, y))(a : &x, i : i32(1), next : .None);
  m := Nd((x, y))(a : &y, i : i32(2), next : .Some(Box.new(n)));
  match(&m.next, .Some(k) => println(&k.*.*.a.*), .None => ());
});
export(main);
```

```text
error: initializing '__yo_t_15272848145725883863' (aka 'struct __yo_t_13131926937638635352_struct') with an expression of incompatible type 'const __yo_t_15272848145725883863 *'
    __yo_t_15272848145725883863 _file____home_temp_… = (*((__yo_t_10750233884354248808)((uintptr_t)((*__yo_v_k)) & ~(uintptr_t)1))).__yo_v_a;
```

The generated code takes `k.*.*.a` for a `String`, and the field holds a pointer to one.

What works: the plain field, `&k.*.*.i`, prints `1`; the same struct with no origin parameter, `Nd :: struct(a : &String, i : i32, next : Option(Box(Self)))`, prints `x`. The link written `Box(Self)` in the constructor with the origin parameter fails too, with "incompatible pointer types" between two C types for one `Box`.

`issues/fixed/2026-12-19-an-origin-parameterized-recursive-enum-with-a-reference-payload-gets-two-c-types.md` is the enum's failure; whether the cause is one was not looked into.

## Root cause

Not known. The link's type is the type in progress (`Box(recur_<id>)` in messages), whose fields may be read without the reference.

## Test

A run of the reproducer in `tests/recursive-enum.test.yo`, beside the other recursive types.
