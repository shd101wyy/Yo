# A branch over string literals under a `*char` annotation emits C that does not compile

**Severity:** S2

**Status:** open. Present in v0.2.97 and in the tree of v0.2.99.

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

Not looked into. The expected type reaches `check`, and the emission of the arm does not use it; the fix of the
argument position
([2026-12-12](fixed/2026-12-12-a-string-literal-passed-to-a-char-pointer-parameter-emits-c-that-does-not-compile.md))
does not cover a branch.

## Effect on std

The report lines of `std/heap/debug.yo` and `std/heap/tlsf.yo` write their label into a local buffer for this reason.
