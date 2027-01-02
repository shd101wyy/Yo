# An allocator written without `unsafe` can hand out any memory

**Severity:** S1: a program without `unsafe` writes to memory that is not its own. v0.2.99 was not run.

**Status: OPEN.** Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies. The wrap is accepted in v0.2.100 and required in v0.3.1.

```yo ignore
K :: struct();
impl(K, AllocOps(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)(.Some((*void)((*u8)("0123456789012345678901234567890123456789")))),
  realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)(ptr),
  free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)(())
));
_S :: K();
main :: (fn() -> unit)({
  mut(x) := ArrayList(i32).new(alloc : .Some(Allocator.from(&_S)));
  x.push(i32(1)); // writes into the text of the string literal
});
```

```text
AddressSanitizer: SEGV
```

## Root cause

`ArrayList` and every other container trust what an allocator returns: the block is `size` bytes long, aligned, writable, and nobody else's. `AllocOps` is a trait that any program may implement, and an implementation that breaks this promise needs no `unsafe(...)`: a pointer may be made from a string literal and returned. `Allocator.from` takes the implementor by `&(T, static)`, so its call is safe as well (`plans/reference/ALLOCATOR_PLACEMENT.md` §11.1: the implementor writes `unsafe(...)` because its receiver is raw; this one never reads its receiver).

`GlobalAlloc` (`std/heap`) has the same shape and the same promise. It was not run.

## Decision

An `impl` of `AllocOps` or `GlobalAlloc` is written inside `unsafe(...)`, as `unsafe(impl(T, Send()))` is. The writer of the allocator says once that the promise holds, and its users write nothing. Rust's `unsafe trait GlobalAlloc` is this. (`unsafe(...)` at the call of `Allocator.from` was the other way; it puts the word where the promise is not known.)

**v0.2.100 accepts the wrap and asks for nothing.** v0.2.99 refuses it with E1002, around a generic `impl` too, so neither std nor `src/` can write it while that is the seed.

**v0.3.1 requires it**, once `SEED_VERSION` is v0.2.100: `_throw_if_unimplementable_marker_impl` (`src/evaluator/values/impl.yo`) asks `unsafe_claim_gate` for the two traits as well, with an E1001 that names the line to write, `yo explain`, and both manuals. No module needs an exception then, because each of these can write the wrap:

- `std/heap`: `arena`, `debug`, `failing`, `fixed-buffer`, `logging`, `mimalloc`, `page`, `stack-fallback`, `system`, `tlsf`, and the tests of `pool` and `stack-fallback-raw`; then `std/unsafe-baseline.tsv`.
- `src/image-heap.yo`, the examples of E0962 in `src/diagnostics-registry.yo`, and its help in `src/evaluator/exprs/initialization-assignment.yo`.
- `tests/`: `explicit-allocators`, `arc`, `rc`, `yo-cell`, `handle-constructors`, `async/join-handle`, `async/box-future`, `collections/{array-list,deque,hash-map,hash-set}`, `string/{string,string-builder}`, `fixtures/counting-allocator.yo`, `prove-yir/{program-code,own-heap}.yo`, `internal/{prove-growth,yir-growth}`, and the CLI fixtures that hold `GlobalAlloc(` or `AllocOps(`.
- `docs/{en-US,zh-CN}/EXPLICIT_ALLOCATORS.md`, `plans/reference/ALLOCATOR_PLACEMENT.md`, `plans/backlog/ZIG_STYLE_ALLOCATORS.md`, `scripts/proved-checks-fuzz.py`.
