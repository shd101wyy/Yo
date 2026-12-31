# Two one-literal blocks at `*char`, one of them a `cond` arm, emit C that does not compile

**Severity:** S2: a program that type-checks stops in the C compiler.

**Status:** open. Found while testing the fix of
`issues/fixed/2026-12-31-a-branch-over-string-literals-under-a-char-pointer-annotation-emits-c-that-does-not-compile.md`.
Before that fix an arm `{ "yes" }` at `*char` failed by itself, so no program that built before is affected.

## Reproducer

```yo
{ puts } :: c_include("<stdio.h>", puts : (fn(s : *char) -> int));
main :: (fn() -> unit)({
  (flag : bool) = runtime(true);
  (a : *char) = { "block" };
  (b : *char) = cond(
    flag => { "yes" },
    true => "no"
  );
  _ := unsafe(puts(a));
});
export(main);
```

```text
error: initializing 'char *' with an expression of incompatible type '__yo_str'
  char* __yo_v_a = (__yo_str){ .ptr = (const uint8_t*)"block", .len = 5 };
```

It is the other binding (`a`) that goes wrong. The same with a `match` arm and with `*u8`, and the order of the two
bindings does not matter. Each of these builds: `a` or `b` alone, `a = "block"` without braces, and an arm block of two
expressions (`{ _ := i32(1); "yes" }`). With `a = { _ := i32(1); "block" }` the error is
`assigning to '__yo_str' from incompatible type 'char[6]'`.

## Root cause

Not found. A block of one expression shares its AST node id, and so its entry in the side table, with that expression,
and the block at `a` keeps the type `str` although its literal is read at a `*char` slot.

## Workaround

Write the literal without braces.
