# A local is stored whole through a parameter typed by a type variable

**Severity:** S1

**Status:** FIXED for `t.* = value`. The same store made by a call (`t.push(&w.*)`, `c.set(.Some(&w.*))`) was refused by the caller's join in v0.2.93 and is not changed here.

`yo check` accepted, at `T := &str`:

```yo
f :: (fn(generic(T : Type), t : &mut Option(T)) -> unit)({
  w := String.from("own string that is long enough for the heap");
  t.* = .Some(w.as_str());
});
```

`w` is dropped when `f` returns, so the caller reads freed memory (AddressSanitizer: `heap-use-after-free`). With `t : &mut Option(&(str, p))` it was E0912.

## Root cause

`bind_join` and `place_write_join` (`src/evaluator/utils.yo`) compared the places a stored value holds only where the holder's type names an origin. `&mut Option(T)` names none, and the check was skipped.

## Fix

A holder that refers to the caller's place is judged for the places of the function's own frame whatever its type names (`_is_callers_place`): E0912.

Tests: `tests/origins/unsound/local-stored-whole-at-a-*.yo`.
