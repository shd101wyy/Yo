# `.V(..)` emits a C variable named `..` that copies the variant's first field

**Severity:** S3 — the emitted C holds one dead copy per `.V(..)` arm, and differs from the C of `.V(_, _)`; no wrong behaviour was found.

**Status:** fixed (`src/codegen/utils/index.yo` `arm_params`); test `tests/cli-cases/compile-a-rest-pattern-binds-nothing`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Held :: enum(Num(a : u8, b : i32), Other);
tag :: (fn(h : &Held) -> i32)(match(h, .Num(..) => i32(1), .Other => i32(2)));
main :: (fn() -> unit)({
  println(tag(&Held.Num(u8(1), i32(2))));
});
export(main);
```

`yo compile main.yo --emit-c --skip-c-compiler -o out` wrote into `tag`:

```c
    uint8_t _u46__u46_ = __yo_v_h->data.__yo_v_Num.__yo_v_a;
```

`_u46__u46_` is the mangling of `..`. `.Num(_, _)` wrote no such line. The same happened for a nullable-pointer enum (`.Some(..)`) and in a task's state machine.

## The copy is never dropped or cloned

The variable is declared and then not named again, so an owned first field gets no second drop and an `Rc` handle no extra count. `match(e, .A(..) => …)` by value and through `&`, with first fields `String`, `Box(String)` and `Rc(String)`, ran under the address sanitizer with leak detection on a compiler without the fix: no leak, no double free, and the `Rc` counts were right (`tests/match-rest-drops.test.yo` holds the case). In the C of the whole compiler built from a swept `src/`, all 809 lines naming `_u46__u46_` are declarations.

## Root cause

The evaluator compiles `.V(..)` to a variant test with no sub-patterns (`src/evaluator/exprs/pattern-compile.yo`), but the C emitters read a variant arm's binders from the pattern's AST (`arm_params`, `src/codegen/utils/index.yo`). There `..` was one positional parameter: an atom that is neither `_` nor a literal, so a binder for the first field.

## Found by

Comparing the C of `src/main.yo` before and after `yo fix ./src --rest-patterns`.
