# A type in its own field has one origin too many

**Severity:** S1 — safe code that reads freed memory passes `yo check`, with both borrow checkers on. The same fault refuses right programs (E0923).

Found 2026-12-31 by the review program `tests/origins/facts/review/r02b-recursion.yo`, when the loan-facts pass decided alone. Released v0.2.98 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
N :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E, next : Option(Box(Self))));
last :: (fn(generic(T : Type), n : &N(T), where(T <: Copy)) -> T)(
  match(&n.next, .Some(more) => recur(&more.*.*), .None => n.v)
);
main :: (fn() -> unit)({
  a := String.from("first");
  mut(b) := String.from("a text that is long enough for a block of the heap");
  n := N(&str)(v : a.as_str(), next : .Some(Box.new(N(&str)(v : b.as_str(), next : .None))));
  y := last(&n);
  b = String.from("another text that is long enough for a block of the heap");
  println(y);
});
export(main);
```

`yo compile --optimize 1 --sanitize address` accepts it, and the program ends with

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x70ba2e9e3020
READ of size 50 at 0x70ba2e9e3020 thread T1
```

The right half: `(fn(generic(T : Type), n : &N(T), where(T <: Copy)) -> T)(n.v)` called with `T = &str` is refused.

```text
error[E0923]: Cannot return a value that holds the origin inside `n`'s pointee: the type there is declared over what `T` may hold, and nothing says that the origin inside `n`'s pointee lives as long, so the reference could outlive what it points into.
```

## Root cause

`N(&str)` has one origin, that of its argument. The pass gave it two. The constructor marks what `E` brings into the fields it is written in (`v`), and the arguments of the copy of `N(&str)` that `next` holds have no mark. `_is_own_elision` (`src/evaluator/loans/relate.yo`) takes a reference without a mark, whose argument is marked elsewhere, for one that the definition writes itself and does not name, so the `&str` inside `next` became a position of its own beside the argument's.

`&N(&str)` and `&N(T)` then have different shapes. Where one is related to the other the pass has no verdict on the body, and the tree checker's answer stands: it accepts the program above. A body that only reads `n.v` is E0923.

## Fix

What is matched as the instance's own type is told to be the instance's (`_match_itself`), and a position that is told is no elision of the definition (`_is_own_elision`). v0.2.99.

## Tests

`tests/origins/unsound/self-field-keeps-the-argument.yo` (E0911) and `self-field-keeps-the-argument-pos.yo` (accepted).
