# A trait member written as an arrow, whose future captures `self`, is E0912

**Severity:** S2 — a valid program is refused: `one : ((self, io) -> io.async({ self : &self.* }(io : Io) => …))`. The same member written with its signature, `one : (fn(self : &Self, io : Io) -> Impl(Future(usize)))(…)`, compiles and runs.

**Status:** FIXED 2026-12-25 on `v0295/arrow-parameters`.

**Found:** 2026-12-25, by lane `ir-routing`, from the lines `YO_BORROW_FACTS` prints for `std/io/index.yo`. The published v0.2.93 refuses it too.

## Reproducer

`issues/repros/2026-12-25-an-arrow-member-whose-future-captures-self-is-e0912.yo`:

```yo
R :: trait(
  one : (fn(self : &Self, io : Io) -> Impl(Future(usize)))
);
S :: struct(n : usize);
impl(
  S,
  R(
    one : (
      (self, io) -> io.async({ self : &self.* }(io : Io) => self.n)
    )
  )
);
main :: (fn(io : Io) -> unit)({
  s := S(n : usize(3));
  _n := io.await(s.one(io));
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `self`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
  --> 2026-12-25-an-arrow-member-whose-future-captures-self-is-e0912.yo:5:34
```

| The member | Verdict |
| --- | --- |
| `((self, io) -> io.async({ self : &self.* }(io : Io) => self.n))` | E0912 |
| `((self : &Self, io : Io) -> io.async({ self : &self.* }(io : Io) => self.n))` | E0912 |
| `((self, io) -> io.async({ n : self.n }(io : Io) => n))` | accepted |
| `(fn(self : &Self, io : Io) -> Impl(Future(usize)))(io.async({ self : &self.* }(io : Io) => self.n))` | accepted, runs |

## Root cause

Not an origin rule. `return_check` (`src/evaluator/utils.yo`) accepts a result over the place of a reference-typed
parameter, and it reads whether a name is one from the variable's `is_parameter`. The binder of a `->` literal's
parameters (`evaluate_anonymous_function_implementation`, `src/evaluator/values/anonymous-function.yo`) set that mark
only for a parameter that owns memory, for one of a projection and for one passed by address, so `self : &Self` was a
local of the body. The binder of a `fn(...)` literal marks every parameter.

## The same rejection is dropped for a trait's default

std's `Read`, `Write` and `BufRead` write their defaults this way (`read_to_end`, `read_to_string`, `read_exact`, …), and they work. `_check_defaults_as_bounded` (`src/evaluator/types/trait.yo`) evaluates each default once more, over an open `Self`. That evaluation meets this E0912 and drops it, as it drops every error. So nothing is refused, but the check of these five defaults ends in an error that no one sees, and under `YO_BORROW_FACTS` each has a line with `skip=abstract`.

## Fix

The binder of a `->` literal marks each parameter as one. A `=>` closure's are left as they were: what a closure's body
returns is judged by its captures' rules.

Regression test: `tests/arrow-member-captures-self.test.yo` (a future with and without an `await`, a `&mut` borrow, a
trait's default). A `gen` member that borrows `self` is refused in both forms, by the rule that a trait's member names
the origin its `Impl(Iterator(…))` holds (E0923).
