# A header's constant that is lent through its module has no C

**Severity:** S2: a program that `yo check` accepts does not build.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/FFI.md`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
{ println } :: import("std/fmt");
C :: c_include("<limits.h>", INT_MAX : i32);
main :: (fn() -> unit)(println(`${C.INT_MAX}`));
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: object: the static C@m.yo@1:0, whose bytes the body does not say
```

The LLVM backend says the same with E1510. `f(&C.INT_MAX)` fails in the same way. These work: `n := C.INT_MAX;` and then `${n}`; `${C.INT_MAX + i32(0)}`; and the bare name after `{ INT_MAX } :: c_include(…)`.

## Root cause

The lowering takes `C` in `&C.INT_MAX` for a static object with a field, and not for a module whose member is a C object. `issues/2027-01-01-addr-of-an-object-of-a-header-is-an-internal-error.md` is the neighbour for `addr_of`.

## Fix direction

Resolve a member of a module value to the object before the lend is lowered, as a read does.
