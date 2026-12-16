# A `&str` or `&[T]` local live across a `yield` or an `await` reads as empty

**Severity:** S1 — silently wrong results: a view bound in a `gen` or `io.async` body and read after its binding
reads a zeroed frame field, so its length is 0 (a loop over it runs no time) and an index into it fails its bounds
check.

- Filed: 2026-12-16 by lane v90-scope-run, found by GENERATORS §9.3's scope run on the v0.2.89 release: arm K's
  `tokens` bound `bytes := src.as_str().as_bytes();` before its loop, compiled, and yielded no token for any input.
- Fixed on the same branch (`v0290/scope-run`); reproduces with the v0.2.89 release and every earlier seed that has
  `gen` (the `io.async` form is older).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");

probe :: (fn(src : &String) -> Impl(Iterator(Item := usize)))(
  gen({ src }() => {
    bytes := src.as_str().as_bytes();
    n := bytes.len();
    yield(n);
    yield(bytes.len());
  })
);

main :: (fn() -> unit)({
  s := `abc`;
  for(probe(&s), i => {
    println(`item ${i}`);
  });
});
export(main);
```

```text
$ yo compile probe.yo -o probe && ./probe
item 0
item 0
```

Expected `item 3` twice. The `io.async` twin (`text := s.as_str(); io.await(yield_now(io)); text.len()`) returns 0.
A thin reference (`r := xs.index(i)`, `&i32`) and a `usize` local are correct.

## Root cause

`_generate_inout_local_binding` (`src/codegen/exprs/init-assignment.yo`) binds `name := <projection call>` and
`name := &place`. Its branch for an unsized place (decision 49: `&str`, `&[T]`, `&Dyn(T)`, where the binding's value is
the fat pair itself) always declared a C local, `__yo_slice_t __yo_v_bytes = ...;`. The sized branch below it looks up
the binding's task slot (`_sm_local_slot`) and stores into `sm->var_bytes_<id>` when the local lives across a
suspension. Every read of the local names that slot, so the reads saw the frame's zeroed field, not the value.

## Fix

The slot lookup moved above the unsized branch, which now stores the fat pair into the slot when there is one, as the
sized branch stores its pointer. Tests: `tests/generators.test.yo` ("a str or slice local bound before the first yield
keeps its value across it") and `tests/async-await.test.yo` ("a str or slice local keeps its value across an await"),
both failing on the v0.2.89 release (exit code 6) and passing on the fix.
