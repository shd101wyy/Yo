# `Allocator.global()` is unknown until something loads `std/allocator`

**Severity:** S3: the program is refused, and an import is the way round.

- Filed: 2027-01-01, found by the docs sweep while checking the examples of `docs/en-US/EXPLICIT_ALLOCATORS.md`.
- Status: open. Reproduced on the base of the v0.3.0 docs sweep (`5cfecd1a64`), both backends.

```yo
main :: (fn() -> unit)({
  a := Allocator.global();
  _ := a;
});
export(main);
```

```text
error[E0610]: No method "global" on Allocator: the type has no field or method with that name.
```

The same program is accepted once any module it loads imports `std/allocator`, so adding `{ ArrayList } :: import("std/collections/array-list");` makes the error go away.

## Root cause

`Allocator` is a prelude type, and its constructors (`global`, `from`, `from_raw`) are an inherent `impl` in `std/allocator.yo`. An impl is registered when its module is evaluated.

## Fix direction

Name the module in the message, as E0401 does for a name that std exports: `Allocator.global` is in `std/allocator`. Moving the impl into the prelude costs every program its evaluation.
