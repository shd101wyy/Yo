# Four std functions fail at run time for an argument their contract does not exclude

**Severity:** S3 — no wrong value and no memory unsafety: each function already panics (or would divide by zero) on an input the caller can name, and the input is excluded only by prose or by a private caller's guard. The contract an agent reads, and the one the verifier uses at a call, says nothing, so a caller's proof of the call passes with an argument that panics. A missing `requires`, not a code defect.

**2026-12-31:** half repaired. The two `JsonValue` index methods have a `requires`; `h1_hash` and `ThreadPool.new` have none.

- Filed: 2026-12-10 (lane v87-census-docs, from the opaque-sorts census spike, `plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md` "Census spike results (2026-12-10)").
- Status: open. D11a (`plans/backlog/DEFAULT_ON_VERIFICATION.md`) makes a written spec mandatory for every function with a body; these four have a body, a panic and no `requires`.

## The four

All four paths and lines were re-read on develop `9349c6159`. The census found them as the only refutations (besides the five rotate helpers, `shift-in-width`, already on the baseline) once the verifier could walk their bodies.

| Function | Site | The input | Reachable? |
| --- | --- | --- | --- |
| `h1_hash` | `std/collections/hash-map.yo:78` | `capacity = 0`: `usize(mix_u64(hash) >> u64(7)) % capacity` divides by zero | No. `h1_hash` is not exported. Its three callers each check or restore the precondition first: `_find_bucket` returns `.None` at capacity 0 (line 376), `_probe` returns `Vacant(0)` at capacity 0 (line 417), and `_find_insert_bucket` (line 470) is called only after `_needs_resize` has grown the table (lines 582 and 628; `_needs_resize` is true at capacity 0) or on the fresh table `_resize` builds (line 524). A missing `requires` only. |
| `JsonValue` `Index(usize).index` | `std/encoding/json.yo:480` | `assert(idx < items.len(), "JsonValue: Array index out of bounds")` with `items.len() = 0`, `idx = 0` | Yes, by design: the doc comment says "panicking if `v` is not an Array or `i` is out of bounds" (the same contract as Rust's `Index`). A documented panic with no `requires`; the other arm (`_ => __yo_panic("... requires .Array variant")`) is the second unstated precondition. |
| `JsonValue` `IndexMut(usize).index_mut` | `std/encoding/json.yo:500` | the same | Yes, by design; the same. |
| `ThreadPool.new` | `std/thread.yo:245` | `assert(num_threads > usize(0), ...)` with `num_threads = 0` | Yes, by design: the doc comment says "`num_threads` must be > 0". `with_hardware_threads` does not reach it on Linux and WASM (`__yo_get_hardware_threads` returns `count > 0 ? count : 1`, and 1); macOS returns `hw.ncpu` unchecked and Windows `dwNumberOfProcessors`, neither guarded against 0 (not a case seen). |

So none is a wrong-value bug. Three are documented panics whose precondition is prose; one is a private helper whose precondition is held by its callers. `std/collections/array-list.yo` (header comment, lines 12 to 20) is the house convention: "the core index-taking ops declare their panicking precondition as `requires(...)`", and in runtime mode the `requires` lowers to the entry assert.

## Reproducer

The census ran on a spike binary (`YO_SPIKE_OPAQUE=2`, a patch to `vc.yo` that is not on develop), because on develop the real functions are `outside-subset` at their first obstacle (an unmodelled parameter type, such as the `JsonValue` receiver). The same bodies, reduced to the shape the verifier reads today, refute on develop with the seed:

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");

// the shape of std/collections/hash-map.yo:78 h1_hash
slot :: (fn(hash : u64, capacity : usize) -> usize)(usize(hash >> u64(7)) % capacity);

// the shape of std/thread.yo:245 ThreadPool.new
make :: (fn(num_threads : usize) -> usize)({
  assert(num_threads > usize(0), "num_threads must be > 0");
  num_threads
});
```

```text
$ yo verify tmp/fixme.yo --std-path ./std
  refuted  fn@tmp/fixme.yo:4 [verify]
    fn@tmp/fixme.yo:4/divisor-nonzero@5:75: REFUTED  counter-example: capacity = #x0000000000000000
  refuted  fn@tmp/fixme.yo:7 [verify]
    fn@tmp/fixme.yo:7/assert: REFUTED  counter-example: num_threads = #x0000000000000000
```

The census output for the real functions (`research/opaque-spike/mode2/`, `yo-spike4`, Z3 5.1.0), verbatim from the JSON:

```text
fn@std/collections/hash-map.yo:78/divisor-nonzero@79:87   refuted   model: capacity = #x0000000000000000
fn@std/encoding/json.yo:480/assert   refuted   goal: (bvult idx __yo_spikeuf1)   model: __yo_spikeuf1 = #x0000000000000000, idx = #x0000000000000000
fn@std/encoding/json.yo:500/assert   refuted   the same
fn@std/thread.yo:245/assert          refuted   goal: (bvugt num_threads (_ bv0 64))   model: num_threads = #x0000000000000000
```

`__yo_spikeuf1` is the spike's uninterpreted `items.len()`; the counter-example says the array is empty.

## Root cause

Each function states its precondition in a comment or an `assert`, not in a `requires`. The verifier treats an `assert` in a body as an obligation on the function's own inputs, so the proof fails on the function, where a `requires` would move it to every caller. D11a asks for the second.

## Fix and test

Add `requires(capacity > usize(0))` to `h1_hash`; `requires(idx < items.len())`-style clauses to the two `JsonValue` index methods (the Array-variant arm may need a predicate over the variant, or stay a documented panic until the clause language reaches it); `requires(num_threads > usize(0))` to `ThreadPool.new`. Keep each assert, as `array-list.yo` does: under the runtime mode it is the entry check.

The test, when the clauses land: a `tests/spec` fixture with one caller per function that passes the excluded argument, expecting `refuted` at the call (the pattern of the `tests/spec/*.test.yo` files over `tests/spec/fixtures/`), and the same caller with the argument guarded, expecting `ok`. It fails before the fix because the call is not refuted (the callee has no contract to violate). It needs no AV2: the callers are scalars.
