# A branch over string literals under a `*char` annotation emits C that does not compile

**Severity:** S2

**Status:** fixed (v0.2.99). Present in v0.2.97. Test: `tests/extern-unsafe-wrap.test.yo`.

A string literal bound to a `*char` is a C string. A `cond` or a `match` whose arms are literals, under the same
annotation, passes `check` and writes each arm as a `str`.

## Reproducer

```yo
{ puts } :: c_include("<stdio.h>", puts : (fn(s : *char) -> int));
pick :: (fn(b : bool) -> unit)({
  (label : *char) = cond(b => "yes", true => "no");
  _ := unsafe(puts(label));
});
main :: (fn() -> unit)({
  pick(true);
});
export(main);
```

```text
error: assigning to 'char *' from incompatible type '__yo_str'
```

`(label : *char) = "plain";` compiles and prints `plain`. `match(b, true => "yes", false => "no")` fails as the `cond`
does.

## Root cause

The `cond` or `match` took the expected `*char`, and nothing recorded on the arms' literals the type they are read at,
which codegen renders a literal in; only the argument and binding positions recorded it
([2026-12-12](2026-12-12-a-string-literal-passed-to-a-char-pointer-parameter-emits-c-that-does-not-compile.md)). The
same held for the tail of a block, a function body and a `return`, and for a `cond` passed to an extern.

## Fix

`adopt_byte_pointer_literal` (`src/evaluator/utils.yo`) records the pointer type on the literals that are the value of
a `cond`/`match` join, a `return` and a function body.

## Not fixed here

A literal written straight into a `*char` struct field (`S(p : "x")`) is E0601, and so is a `cond` nested in an arm
beside a literal (`cond(a => "x", true => cond(...))` at `*char`): rejections, not bad C.

A one-literal block beside a one-literal arm block still emits bad C
(`issues/2026-12-31-a-one-literal-block-beside-a-one-literal-arm-block-at-char-emits-c-that-does-not-compile.md`).

## Effect on std

The report lines of `std/heap/debug.yo` and `std/heap/tlsf.yo` write their label into a local buffer until
`SEED_VERSION` carries the fix (`plans/backlog/SEED_VERSION_AUTOMATION.md`).
