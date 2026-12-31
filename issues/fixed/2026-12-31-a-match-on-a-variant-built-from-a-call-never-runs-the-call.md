# A `match` on a variant that is built from a call never runs the call

**Severity:** S1 (a call with its effects is left out, no diagnostic)

**Found:** 2026-12-31, by a generator of random run-time programs whose answers
a Python model gives. v0.2.97 has it too, with both printers.

```yo
{ println } :: import("std/fmt");
say :: (fn(v : i32) -> i32)({
  println(`say ${v}`);
  v
});
main :: (fn() -> unit)({
  r := match(Option(i32).Some(say(i32(1))), .Some(_) => i32(7), .None => i32(2));
  println(`${r}`);
});
export(main);
```

It printed 7 and not `say 1`. The same through a block, an `if` or an inner
`match` that yields the variant.

## Cause

`Option(i32).Some(say(i32(1)))` has a known variant with an unknown payload, so
the evaluator knows the arm. When that arm's value is a constant the `match`
became that constant, and the scrutinee was never emitted. A field read of a
literal had the same fault
(`2026-11-05-a-folded-field-read-of-a-struct-literal-drops-its-calls.md`).

## Repair

A `match` whose scrutinee is built in place and has to be (a part has an effect,
or owns something) runs. The rule is the one of the field read, now
`object_must_be_built` in `src/evaluator/literal-read.yo`. A `match` in
compile-time code keeps its value. Test:
`tests/match-runs-its-scrutinee.test.yo`.
