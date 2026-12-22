# An early return drops an `ensures` binding that a later local of the body is named like: use after free

**Severity:** S1

A run-time `ensures` matches the result by reference and binds a name (`.Ok(x) => …`). The
body has an early `return`, and after it a local of the same name that owns something. At the
early return the compiler emits the drop of the local, which does not exist yet; the name
resolves to the clause's binding, so what is dropped is the result being returned.

When the two types are the same, the C compiles and the caller reads freed memory. When they
differ, the C compiler refuses the file (`incompatible pointer types`), which is how it was
found (`src/kernel/check.yo`, `_reduce_nat`).

## Reproducer

`issues/repros/2026-12-22-an-early-return-drops-the-ensures-binding-that-a-later-local-is-named-like.yo`:

```yo
{ println } :: import("std/fmt");
f :: (fn(a : u32, ensures(match(&r, .Ok(x) => ((x.*.* == u32(9)) || (a > u32(0))), .Err(_) => true))) -> (r : Result(Box(u32), u32)))({
  if(a == u32(0), {
    return(.Ok(Box(u32).new(u32(9))));
  });
  x := Box(u32).new(a);
  println(`${x.*}`);
  .Err(u32(1))
});
main :: (fn() -> unit)({
  a := f(u32(0));
  println(match(&a, .Ok(v) => `${v.*.*}`, .Err(_) => `err`));
});
export(main);
```

`yo compile <it> --optimize 2 --sanitize address -o e && ./e`, v0.2.91:

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 4
```

With the clause's `x` renamed the program prints `9`. With `Result(u32, u32)` as the result
type and `(x.* == u32(9))` as the condition, the C does not compile:

```text
error: incompatible pointer types passing 'uint32_t *' to parameter of type '__yo_t_… *'
```

The condition must hold a `&&` or a `||`: with a plain comparison, a clause of the same shape
compiled and ran clean.

## Root cause

Read from the emitted C; the place in `src/codegen/` was not traced. In the C of the early
return, the drop stands inside the `case` of the clause's `match`, right after the
short-circuit's temporary:

```c
uint32_t* __yo_v_x = &(__yo_contract_ret_368.data.__yo_v_Ok.__yo_v_value);
bool __yo_sc_n0 = true;
if (!(((*__yo_v_x)) == (4294967295U))) { __yo_sc_n0 = …; }
yo_id_4683339436075136311000032(&((*__yo_v_x)));   // the drop of the body's later local `x`
```

So the drop list the arm's body carries names the body's local. One contract expression is
spliced at every return, and the list looks to be one that a later splice, where the local is
in scope, recorded on the shared node. Issue
`issues/2026-12-20-a-contract-s-binding-named-like-a-body-local-loses-its-read-the-c-does-not-compile.md`
is the same name collision with another effect.

## Fix shape

Give the spliced contract its own names (or its own copy of the nodes) at each return, so that
no lookup by source name can reach a local of the body, and the reverse.
