# A call that returns a `&Dyn(...)` runs twice when a method is called on its result

**Severity:** S1 — a use after free in safe code when the call takes an owned argument; otherwise every side effect
of the call happens twice. No diagnostic.

**Status:** fixed in v0.2.93. v0.2.92 has the bug. **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/other-fn-call.yo` at
`177afb9393`; run on `coord-logs/v93/s1/k2-b`.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Speak :: trait(speak : (fn(self : &Self) -> unit));
D :: struct(n : i32);
impl(D, Speak(speak : (fn(self : &Self) -> unit)(println(`speak ${self.n}`))));
H :: struct(b : Box(Dyn(Speak)));
impl(
  H,
  view : (fn(self : &Self, key : String) -> &Dyn(Speak))({
    println(&key);
    &self.b.*
  })
);
main :: (fn() -> unit)({
  h := H(b : dyn(Box(D).new(D(n : i32(7)))));
  k := String.from("a-key-that-is-on-the-heap");
  h.view(k).speak();
});
export(main);
```

With `--sanitize address`: `AddressSanitizer: heap-use-after-free ... READ of size 25`. Without the `key` parameter
and with a `println("view")` in `view`, "view" is printed twice per call.

## Cause

A Dyn dispatch splices its receiver's C twice, `(F).vtable->m((F).data)`. A method call whose result is an unsized
projection returns its call text inline on the concrete path (`generate_other_function_call`, the
`_projection_result_unsized(&cm_place)` return near :2627; the direct call path has the same return near :3306, and
the function-value path near :3653). Only the vtable path stores the pair in a temporary first (:2398, whose comment
names this case). `sequence_operand` hoists the receiver only when a later operand needs it.

## The same double splice elsewhere

A receiver that is a place reached through a call is spliced as often, whatever the call returns:

- `m(key).*.speak()` with `m : HashMap(String, Box(Dyn(Speak)))`: the index takes its key by value and drops it, so the
  second run reads and frees a freed key. This is the smallest program, and it needs no function of its own:

  ```yo
  { println } :: import("std/fmt");
  { String } :: import("std/string");
  { HashMap } :: import("std/collections/hash-map");
  Speak :: trait(speak : (fn(self : &Self) -> unit));
  D :: struct(n : i32);
  impl(D, Speak(speak : (fn(self : &Self) -> unit)(println(`speak ${self.n}`))));
  main :: (fn() -> unit)({
    mut(m) := HashMap(String, Box(Dyn(Speak))).new();
    m.insert(String.from("a-key-that-is-on-the-heap"), dyn(Box(D).new(D(n : i32(7)))));
    m(String.from("a-key-that-is-on-the-heap")).*.speak();
  });
  export(main);
  ```

- `h.boxed().*.speak()` with `boxed : (fn(self : &Self) -> &Box(Dyn(Speak)))` ran `boxed` four times: the box's payload
  place reads the handle twice (`box_payload_place_code`), and the dispatch reads that place twice;
- `c.fun()(1)` with `fun : (fn(self : &Self) -> &Dyn(Fn(n : i32) -> i32))`, and `downcast(h.view(), D)`.

`&str` and `&[T]` results, `match` scrutinees, `cond` tests, loop conditions and `Dyn.clone()` ran their call once.

Workaround on v0.2.92: bind the reference first, `v := h.view(k); v.speak();`, or look the element up with
`match(m.get(&k), .Some(b) => b.*.speak(), .None => ())`.

## Fix

- Every call whose result is a fat pair stores it in a C local (`_unsized_projection_call_code`), so no such call is
  returned as inline text; the vtable path, the concrete method path, the direct path, the function-value path and
  `recur` share the one function.
- An emitter that reads two words of a place asks `spliced_code_once` (`src/codegen/exprs/dispatch.yo`), which evaluates
  the place into a C local when that runs a call (`_place_evaluation_runs_a_call`, the assignment's question): the `Dyn`
  receiver, `Dyn.clone()`, `clone_into`, a `Dyn(Fn)` callee, `downcast`, a `Box`'s payload place and a tail struct's field.

Tests: `tests/spliced-call-runs-once.test.yo`, `tests/spliced-call-runs-once-async.test.yo`.
