# A `coro` whose resume type is a slice reference emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: every `yield` in a `coro` resumed with `&[T]` (or any reference to an unsized type) casts the argument to `// Unknown type: Slice(u8)*`, and a binding of the received slice adds a flexible array member to the frame.

Found 2026-12-16 by the v0.2.90 `wire` lane (COROUTINES C-4), writing `std/http/wire.yo`'s framer as a `coro` resumed with one read's bytes. The released `yo 0.2.89` and develop `828cc2c7d` behave the same. `std/http/wire.yo` takes `&ArrayList(u8)` instead, which works.

## Reproducer

[`repros/2026-12-16-coro-slice-resume-argument.yo`](../repros/2026-12-16-coro-slice-resume-argument.yo):

```yo
{ println } :: import("std/fmt");

// The count of bytes seen; a `&[u8]` resume argument received by `yield`.
counter :: (fn() -> Impl(Coroutine(&[u8])(Yield := usize, Return := usize)))(
  coro((first : &[u8]) => {
    mut(total) := first.len();
    mut(chunk) := yield(total);
    total = (total + chunk.len());
    total
  })
);

main :: (fn() -> unit)({
  a := [u8(1), u8(2), u8(3)];
  mut(c) := counter();
  match(c.resume(unsize(&a)), .Yielded(n) => println(`yielded ${n}`), .Complete(_) => ());
  match(c.resume(unsize(&a)), .Yielded(_) => (), .Complete(n) => println(`complete ${n}`));
});
export(main);
```

`yo check` accepts it; `yo compile` fails in clang:

```text
tmp/fixme.c:1136:11: error: flexible array member '__yo_seq_135041' with type 'uint8_t[]' (aka 'unsigned char[]') is not at the end of struct
 1136 |   uint8_t __yo_seq_135041[];
tmp/fixme.c:3935:10: error: expected ')'
 3934 |   __yo_slice_t __yo_v_chunk = ((// Unknown type: Slice(u8)*)__yo_arg);
```

A body whose `yield` is a statement (`yield(total);`) fails on the cast alone:

```text
 3933 |   (*((// Unknown type: Slice(u8)*)__yo_arg));
error: indirection requires pointer operand ('size_t' (aka 'unsigned long') invalid)
```

## Root cause

- **The cast.** `generate_yield` (`src/codegen/exprs/gen.yo`) spells a coroutine `yield` at a reference resume type as the place `(*((T*)__yo_arg))`, with `T` the `yield`'s type, which is the referent. For an unsized referent `T` is `[u8]`, which `get_type_string` cannot spell, and `__yo_arg` is not a thin pointer but the fat pair `__yo_slice_t`. Decision 49's convention for an unsized place is `(*F)` with `F` the fat pointer (`unsized_place_fat_code` folds it back), so the place here is `(*__yo_arg)`.
- **The frame slot.** A received slice bound by `mut(chunk) := yield(...)` also gets a frame field `__yo_seq_N` typed by the place type `[u8]`, which C spells as a flexible array member in the middle of the frame struct. The slot should hold the fat pointer (`&[u8]`), as the parameter's slot `var_first` already does.

## Recommendation

In `generate_yield`, spell the unsized case as `(*__yo_arg)` (`type_is_sized(&resumed)` false), so every consumer of an unsized place reaches the pair through `unsized_place_fat_code`; and type the sequence slot of a reference-mode `yield` by its reference type, not its place type. The test is the reproducer as a `tests/coroutines.test.yo` case (a `&[u8]` and a `&str` resume type, both `yield` forms), run compiled.

## Fix

- **The cast.** `generate_yield` (`src/codegen/exprs/gen.yo`) spells a reference-mode `yield` whose place is unsized as `__yo_arg`, the fat pair itself, which is what an unsized projection call's result is (`_projection_result_unsized`, decision 49): a binding of it, a reference parameter and `.len()` take the pair, and the statement form `yield(e);` is `__yo_arg;`. The recommended `(*__yo_arg)` reads the same through `unsized_place_fat_code`, but the statement form would then be the C `(*__yo_arg);`, the indirection of a struct. A sized place keeps `(*((T*)__yo_arg))`.
- **The frame slot.** The `__yo_seq_N` field was not the binding's: it is an operand hold (`collect_operand_holds`, `src/codegen/exprs/async.yo`), laid out for every operand before a later operand that suspends, here the declaration's name before its `yield`. `operand_hold_type` (`src/codegen/exprs/other-fn-call.yo`) typed it by the operand's place type, `[u8]`. An unsized place has no C value, so a hold of one now keeps its fat pointer (`operand_hold_type` gives `&T`), the hold stores `unsized_place_fat_code(code)` and is read back as `(*slot)`, in the shape the operand's code had. This is the shared body: a `gen` that passes a captured `&[u8]` before a `yield` in a later operand (`both(xs, yield(v))`) emitted the same flexible array member, and so did an `io.async` body with an `await` there (whose hold field was `// Unknown type: Slice(u8)`, a commented-out line).

- **The re-pointed form** `chunk = yield(total)` then failed on its own: re-pointing any binding of an unsized reference stored an address where the pair belongs (`issues/fixed/2026-12-16-an-unsized-reference-binding-cannot-be-re-pointed.md`, fixed in the same change).

Tests: `tests/coroutines.test.yo` ("a coroutine resumed with a slice or a str reference": a `&[u8]` and a `&str` resume type, the bound, re-pointed and discarded `yield` forms, and a captured `&str` held across a `yield` in a later operand), `tests/generators.test.yo` ("an unsized operand before a yield in a later operand is held as its fat pointer"). Each failed in the C compiler with the v0.2.89 seed and with the v0.2.90 union binary (`a52659cc0`), and passes with the fix.
