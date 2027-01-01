# `check` refuses a Send `Dyn` of `i32` after an import that holds `std/assert` and a `Drop` impl

**Severity:** S3 (`check` refuses a program that `compile` accepts; the order of modules decides)

## Reproducer

`a.yo`:

```yo
{ assert } :: import("std/assert");
_Tick :: struct(n : i32);
impl(_Tick, Drop(drop : (fn(self : &mut Self) -> unit)(())));
```

`main.yo`:

```yo
import("./a.yo");
{ Display } :: import("std/fmt");
main :: (fn() -> unit)({
  (s : Box(Dyn(Display, Send))) = dyn(Box.new(i32(2)));
});
export(main);
```

`yo check main.yo`:

```text
error[E0906]: A Dyn(Display, Send) value may be used on another thread (it is Send), but its method 'fmt' has a body that was never evaluated (a forward reference?) — a closure that runs on another thread may only call functions w
```

`yo compile main.yo --skip-c-compiler` accepts the same program. Without the import, without the `std/assert` line or without the `Drop` impl, `check` accepts it too.

The same happens with two files in one run, `yo check a.yo b.test.yo --test-bodies`, where `b.test.yo` holds the `dyn` line in a test. It was found so: `tests/deref-owner.test.yo` checked before `tests/handle-constructors.test.yo` makes line 105 of the second one fail, and each file passes alone.

Seen with a compiler of the v0.2.99 batch tree `c644a07b0d`.

## Root cause

Not found. The message says that the `Send` check of the `dyn` found the `fmt` of `i32` not yet evaluated, so what was evaluated before decides whether the body is there.
