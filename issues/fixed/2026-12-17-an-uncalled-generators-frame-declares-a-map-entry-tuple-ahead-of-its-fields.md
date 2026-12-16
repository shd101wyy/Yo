# An uncalled generator's frame declares a map's entry tuple ahead of its fields

**Severity:** S1 — a valid program fails in the C compiler: any function nobody calls that walks a `HashMap(K, V)`'s `keys()` or `values()` (generators since v0.2.90's G-4) has the map's entry `Tuple(K, V)` declared in the middle of the type declarations, before `K`'s typedef and with `V`'s body inside its own; it broke `tests/internal/c-include-order.test.yo`, `chunk-assembly.test.yo` and the other internal tests that compile a part of the compiler, on the v0.2.90 release's final gate. An uncalled generator whose frame names a `&Dyn(T)` capture is a compiler panic.

Found 2026-12-17 on the integration chain tip `92858b5c8` (`integ/v0290`) by the release's final gate. The pre-gate on chain row 14 (`75fb98bd8`) was green; row 25 (`v0290/g4`, merge `0b67c38bc`) made `HashMap.keys()` and `values()` generators (`ac21f884e`, "HashMap keys/values and error_chain as gen"), and the compiler's `flush_future_value_structs` walks `context.future_values.keys()` on a `HashMap(String, FutureValueInfo)`, uncalled in a test that compiles only a part of the compiler.

## Reproducer

`tmp/fixme.yo`:

```yo
{ HashMap } :: import("std/collections/hash-map");
{ String } :: import("std/string");
Info :: struct(name : String, n : i64);
_names :: (fn(m : &HashMap(String, Info)) -> usize)({
  (mut(c) : usize) = usize(0);
  for(m.keys(), _k => {
    c = (c + usize(1));
  });
  c
});
main :: (fn() -> unit)(());
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std -o tmp/x.bin` (clang, inside `nix develop`):

```text
tmp/x.bin.c:932:3: error: unknown type name '__yo_t_8370710384216334288'
tmp/x.bin.c:933:1: error: type name does not allow storage class to be specified
tmp/x.bin.c:933:50: error: field has incomplete type 'struct __yo_t_7064773886660079679_struct'
tmp/x.bin.c:935:3: error: unknown type name '__yo_t_8370710384216334288'
tmp/x.bin.c:939:3: error: unknown type name '__yo_t_7064773886660079679'
tmp/x.bin.c:944:3: error: unknown type name '__yo_t_2440224302397992969'
tmp/x.bin.c:985:9: error: unknown type name '__yo_t_2440224302397992969'
1 warning and 7 errors generated.
```

The emitted C:

```c
struct __yo_t_2440224302397992969_struct { // Tuple(0 : String, 1 : Info)
  __yo_t_8370710384216334288 _0;
typedef struct __yo_t_7064773886660079679_struct __yo_t_7064773886660079679; // Forward declaration (on-demand)
struct __yo_t_7064773886660079679_struct { // Info : Info
  __yo_t_8370710384216334288 __yo_v_name;
  int64_t __yo_v_n;
};

  __yo_t_7064773886660079679 _1;
};

struct __yo_t_17648481052757962145_struct { //  : HashMap(String, Info)
  uint8_t* __yo_v_ctrl;
  __yo_t_2440224302397992969* __yo_v_data;
```

`String`'s typedef (`__yo_t_8370710384216334288`) is at line 965, after the tuple. The gate's batch C showed the same at line 6363 with `Tuple(String, FutureValueInfo)`. Calling `_names` from `main` hides it.

## Root cause

- `preregister_gen_frames` (`src/codegen/exprs/gen.yo`) lays out the frame of every generator type the evaluator made, called or not, after the collection walks and after `collect_pointer_pointees` (`src/codegen/codegen-c.yo`). The frame of `keys()` borrows the map, so laying it out collects `HashMap(String, Info)`; `collect_type` does not follow a pointer field, and `collect_pointer_pointees`, the pass that collects `data`'s pointee `Tuple(String, Info)`, had already run. No walk collected the tuple.
- The declaration passes (`generate_type_declarations`, `src/codegen/types/generation.yo`) then emit the map's body. Its field prewarm renders `?(*(Tuple(String, Info)))`, the lookup misses, and the on-demand hook (`_on_demand_collect_and_declare`) collects the tuple and emits its body at once: ahead of `String`, whose newtype typedef the topological pass emits later. `generate_tuple_declaration` has no field prewarm, so the tuple's `Info` field fires the hook again, inside the tuple's body.
- `collect_type` (`src/codegen/types/collection.yo`) walks a struct's, an enum's and a union's fields but not a tuple's elements. Collecting the entry tuple alone (the first patch) left `Info`, reachable only through it, uncollected: the hook declared `Info` at the start of the struct pass, still ahead of `String`'s typedef.
- The hook also emitted bodies before the passes started, for a type a frame names first (`issues/fixed/2026-12-15-an-uncalled-coroutines-resume-type-is-declared-on-demand-ahead-of-the-types-its-fields-name.md`: the body landed ahead of every forward typedef). An uncalled generator whose frame names a `&Dyn(T)` capture (`tests/generators.test.yo`'s `_gen_shown_twice`, under `--test-name-pattern`) panicked with `No C type name found for dynamic dispatch type`: the `DynT` arm of `get_type_string` has no on-demand recovery.

## Test

- `tests/generators.test.yo`: "an uncalled walk of a map's keys declares the entry tuple after its fields". Fails before the fix with the batch's C compile error, passes after.
- `tests/coroutines.test.yo`: "an uncalled coroutine's resume type is declared after the types its fields name" (the 2026-12-15 coroutine shape).
- `tests/internal/c-include-order.test.yo`, `tests/internal/chunk-assembly.test.yo`: the gate's reds.

## Fix

Fixed 2026-12-17 on `v0290/final-fix`. Every type is collected before the declaration passes, and the passes declare it
after the types it holds:

- `compile_module` (`src/codegen/codegen-c.yo`) runs `collect_pointer_pointees` again after `preregister_async_block_types`
  and `preregister_gen_frames`: the map their frames collect has its entry tuple collected.
- `collect_type` (`src/codegen/types/collection.yo`) walks a tuple's elements, as it walks a struct's fields.
- The on-demand hook `_on_demand_collect_and_declare` only collects a type it meets before the passes start
  (`CodeGenContext.type_declaration_passes_started`, set by `generate_type_declarations`). It used to emit the body at
  once, ahead of every forward typedef. This also fixes
  `issues/fixed/2026-12-15-an-uncalled-coroutines-resume-type-is-declared-on-demand-ahead-of-the-types-its-fields-name.md`.
- `get_type_string`'s `DynT` arm (`src/codegen/utils/index.yo`) recovers an uncollected `Dyn(T)` through the hook before
  the passes, and pass 5 declares it.

The reproducer compiles and runs. `tests/generators.test.yo` passes 47 of 47, and `tests/coroutines.test.yo` 69 of 69.
Both failed before with the batch's C compile error.
