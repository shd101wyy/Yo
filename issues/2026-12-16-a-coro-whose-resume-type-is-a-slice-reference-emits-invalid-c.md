# A `coro` whose resume type is a slice reference emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: every `yield` in a `coro` resumed with `&[T]` (or any reference to an unsized type) casts the argument to `// Unknown type: Slice(u8)*`, and a binding of the received slice adds a flexible array member to the frame.

Found 2026-12-16 by the v0.2.90 `wire` lane (COROUTINES C-4), writing `std/http/wire.yo`'s framer as a `coro` resumed with one read's bytes. The released `yo 0.2.89` and develop `828cc2c7d` behave the same. `std/http/wire.yo` takes `&ArrayList(u8)` instead, which works.

## Reproducer

[`repros/2026-12-16-coro-slice-resume-argument.yo`](repros/2026-12-16-coro-slice-resume-argument.yo):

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
