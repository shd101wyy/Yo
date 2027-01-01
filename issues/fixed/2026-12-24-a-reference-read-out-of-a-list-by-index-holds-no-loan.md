# A reference read out of a list or an array by index holds no loan

**Severity:** S1: safe code reads freed memory. `out = k(usize(0))` is accepted when `out` outlives what the element refers to. No origin is written and nothing else is needed: it is ordinary code.

**Found:** 2026-12-24, by lane `named-origins`, while looking for programs that `issues/fixed/2026-12-24-a-spelled-origin-of-one-function-decides-the-type-of-another-functions-inferred-holder.md` lets through. v0.2.92 and develop 1bd49c6c1b accept it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  x := String.from("x, long enough to be on the heap");
  mut(out) := x.as_str();
  {
    y := String.from("y, long enough to be on the heap");
    mut(k) := ArrayList(&str).new();
    k.push(y.as_str());
    out = k(usize(0));
  };
  println(out);
});
export(main);
```

`yo check` accepts it. Built with `--sanitize address`, the program ends with `AddressSanitizer: heap-use-after-free` on v0.2.92. So do these two, in the same place:

```yo ignore
r := k(usize(0));
out = r;
```

```yo ignore
a := Array(&str, usize(1))(y.as_str());
out = a(usize(0));
```

`match(k.pop(), .Some(r) => { out = r; }, .None => ())` at the same line is refused with E0911, as it must be.

## Root cause

`_origin_of_into` (`src/evaluator/utils.yo`) had no rule for a subscript read as a value. `xs(i)` went to the rule of a call (R-CALL). That rule asks the callee's type for the arguments the result is rooted at, and `projection_call_mode_of` leaves a subscript out on purpose, since its place is found another way. So the set came out empty, and an empty set means that the value borrows nothing. `YO_DEBUG_ORIGIN=1` shows it: `[origin] k(usize(0)) -> []`, where `k` holds `y`.

`_static_value_roots` had the same gap for a slot over `static` (`issues/fixed/2026-12-23-an-element-read-out-of-a-list-is-taken-for-a-static-value.md`).

## Fix

R-INDEX: an element read out of a collection holds what the collection holds (`_element_held_into`), whether the element is a reference or a value that holds one. Through a local reference to the collection it is what the collection it refers to holds. A copy of an element does not borrow the collection itself, so the list may change after the read. A call that takes the element as an argument is judged the same way (`reference_value_root_held`), and `k(i).*` is yielded only where the element points (`_element_referent_root_error`, `src/evaluator/builtins/ptr-fns.yo`).

`_static_value_roots` reads an element as its collection, a parameter included.

## Tests

`tests/origins/unsound/element-read-*.yo`: every way in, with an accepted twin (`-pos`) beside it. A closure that returns an element of a captured list is refused in both forms, which is `issues/fixed/2026-12-24-a-closure-cannot-return-an-element-of-a-captured-list-in-a-variant.md`.
