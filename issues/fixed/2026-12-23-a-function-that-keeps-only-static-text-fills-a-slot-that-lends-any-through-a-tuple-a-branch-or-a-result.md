# A function that keeps only `static` text fills a slot that lends any text, through a tuple, a branch or a result

**Severity:** S1: safe code reads freed memory. v0.2.92 accepts it.

- Filed: 2026-12-23, while probing function types inside generic types. Fixed 2026-12-24.

## Reproducer

`issues/repros/2026-12-23-a-function-that-keeps-only-static-text-fills-a-slot-that-lends-any-through-a-tuple-a-branch-or-a-result.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
kept :: (fn(x : &(str, static)) -> Option(&(str, static)))(.Some(x));
main :: (fn() -> unit)({
  (p : Tuple((fn(x : &str) -> Option(&(str, static))), i32)) = (kept, i32(1));
  g := p.0;
  (mut(slot) : Option(&(str, static))) = .None;
  {
    t := String.from("a heap text that is dropped at the end of this block");
    slot = g(t.as_str());
  };
  match(slot, .Some(r) => println(r), .None => ());
});
export(main);
```

`kept` takes only a `static` reference and gives it back as one. The slot `p.0` says that its function takes any text, so the caller may lend it the local `t`. v0.2.92 compiles the program, and under ASan it is a heap-use-after-free.

Three ways in, with the same slot type `F`, a `fn(x : &str) -> Option(&(str, static))`. Each ran on v0.2.92 with the same result:

| Way in | Program |
| --- | --- |
| a tuple's element | `(p : Tuple(F, i32)) = (kept, i32(1))` |
| a branch of an `if` or a `match` | `(g : F) = if(true, kept, kept)` |
| a function's result | `pick :: (fn() -> F)(kept)` |

On a build of `v0293/self-result` (develop of the same day) the check accepts further shapes that contain these: a branch written as a call argument or as a field of a constructor, an assignment `g = if(…)`, and `Option(Tuple(F, i32)).Some((kept, i32(1)))`. They were not run.

It is not only `static`. With `first`, whose result is `&(str, x)`, the same build accepts the tuple, the branch and the result at a slot whose result is `&(str, y)`.

A value written at the slot itself is refused there, as E0923: `(g : F) = kept`, an argument, a field, `Option(F).Some(kept)`, `list.push(kept)`. v0.2.92 accepts the typed binding too.

## Workaround

Give the slot a function whose own signature is the slot's, and call the other one in its body:

```yo ignore
any_text :: (fn(x : &str) -> Option(&(str, static)))(kept(x)); // E0923 at `kept(x)`
```

The body is checked against that signature, so a function that would keep a local is refused where it is written. Run on v0.2.92 for the tuple and the `if`: E0923. A function with the slot's signature that keeps nothing is accepted.

## Root cause

`raise_function_value_origin_mismatch` (`src/evaluator/trait-checking.yo`) compares a function value's origins with its slot's. Four places call it: an argument, a constructor's field, a field write and the write of a variable. It compares only when the slot is itself a function type and the value's own type is known at that place. A tuple's type holds the function type one level down, a branch has already taken the slot's type, and the check of a function's result does not call it.

## Fix

A function value is compared with its slot wherever it flows into one (`_function_flow_mismatch`, `src/evaluator/trait-checking.yo`):

- **Every leaf of the value.** Each arm of a branch, a block's tail and each element of a tuple or an array literal is judged by its own type, before the slot's type covers it.
- **Every function type in the slot.** The two types are followed into tuples, arrays, referents and type arguments. Below a `&mut` and at an invariant argument the comparison runs both ways.
- **A function's result**, at a `return` and at the body's tail (`_result_function_flow`, `src/evaluator/exprs/begin.yo`).

## Test

`tests/origins/unsound/fn-value-through-*.yo`: 14 ways in, each with a twin whose function fits the slot.
