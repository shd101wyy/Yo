# A coroutine nothing calls has its resume type declared on demand, ahead of the types its fields name

**Severity:** S2 — a valid program (a `coro` whose resume type is a struct of a reference or of a value, and that no
code in the program calls) fails in the C compiler with `unknown type name`; calling the coroutine hides it.

Found 2026-12-15 by lane `v90-cgen-s2` with a stage 1 built from develop `239c917dc`
(`yo-base`). It showed as `tests/coroutines.test.yo` passing whole but failing under
`--test-name-pattern '<any one test>'`: the pattern leaves the coroutines whose tests are filtered out uncalled.

## Reproducer

`issues/repros/2026-12-15-an-uncalled-coroutines-resume-type-is-declared-on-demand-ahead-of-the-types-its-fields-name.yo`
(copied to `tmp/fixme.yo`):

```yo
World :: struct(load : i64);
Watcher :: struct(w : &World);
watch :: (fn() -> Impl(Coroutine(Watcher)(Yield := i64, Return := unit)))(
  coro((first : Watcher) => {
    ()
  })
);
main :: (fn() -> unit)(());
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std -o x.bin` (clang, from `nix develop`):

```text
e.bin.c:228:3: error: unknown type name '__yo_t_11167829669157676223'
  228 |   __yo_t_11167829669157676223 const * __yo_v_w;
      |   ^
1 warning and 1 error generated.
```

The emitted C has `typedef struct __yo_t_..._struct __yo_t_...; // Forward declaration (on-demand)` and the body of
`Watcher` at line 226, right after `__yo_future_state_t` and before the runtime preamble; `World`'s typedef is at line
~905. The same failure with `Watcher :: struct(w : World)` (a field by value). Not reproduced when:

- `main` calls `watch()` (the type is then collected with the called function);
- the resume type is `&World` itself, or `Watcher` is the `Yield` type, or `Watcher :: struct(w : i64)`.

`Drop` on `Watcher` and a `yield` in the body are not needed.

## Root cause

Established by reading, not yet by a patch:

- `preregister_gen_frames` (`src/codegen/exprs/gen.yo`) runs in `compile_module` before `generate_type_declarations`
  (`src/codegen/codegen-c.yo`) and lays out the frame of every generator/coroutine type the evaluator made, called or
  not. Only the types of a function the walk reached were collected at that point; the resume type of an uncalled
  `coro` was not.
- `_layout_gen_frame` ends with a loop that does `collect_type(t, ...)` before `get_type_string(t, ...)` on every
  type the frame names, with the comment that "a type met first here (the resume type of a coroutine nothing calls)
  is not declared on demand, ahead of the types its fields point to". That loop is the intended guard.
- But an earlier line runs first: `_coro_param_slot` builds the parameter slot with
  `_item_slot_c(&info.resume, context)` (gen.yo ~393), which calls `get_type_string` on the still-uncollected
  `Watcher`. `_lookup_named_c_type` (`src/codegen/utils/index.yo`) then fires the on-demand hook
  `_on_demand_collect_and_declare` (`src/codegen/codegen-c.yo`), which emits `Watcher`'s forward typedef and its
  body into the declarations buffer at once (`generate_struct_declaration`), before the forward typedefs of every
  other type: those come from the declaration passes of `generate_type_declarations`, which have not run. The
  field `World const * w` (or `World w`) names `World`, whose typedef is not yet there.
- So the guard in the loop is too late for the first use of the resume type. A fix is to collect the resume type
  (and, to be safe, every type `_layout_gen_frame` names) before `_coro_param_slot`, or to make `_item_slot_c` not
  declare on demand; either way the type is then declared by the ordinary topological pass.

Not established: that this is the only early `get_type_string` on an uncollected type in `_layout_gen_frame` (I
traced the one that fires for this reproducer; a patch confirms or refutes it by making the reproducer compile), and
whether a coroutine's `Yield`/`Return` types need the same order (the `Yield := Watcher` variant compiled).

## Test

A test in `tests/coroutines.test.yo` or a new standalone case would be: a `coro` function whose resume type is a
struct of a `&World` field, declared with no call in the program, followed by a test that does not use it. It fails
before the fix in the C compiler (`unknown type name`) and passes after. `yo test tests/coroutines.test.yo
--test-name-pattern "a coroutine takes a value at each resume and ends with a result"` is the existing failing
shape (every other coroutine in the file is then uncalled).

## Fix (v0.2.90, #2519)

Fixed 2026-12-17 with `issues/fixed/2026-12-17-an-uncalled-generators-frame-declares-a-map-entry-tuple-ahead-of-its-fields.md`,
the same order bug through a generator's frame. The early `get_type_string` this doc traced stays: the on-demand hook
`_on_demand_collect_and_declare` (`src/codegen/codegen-c.yo`) now only collects a type it meets before the declaration
passes start (`CodeGenContext.type_declaration_passes_started`, set by `generate_type_declarations`), and the passes
declare `Watcher` after `World`. Test: `tests/coroutines.test.yo`, "an uncalled coroutine's resume type is declared after
the types its fields name", which failed before with `unknown type name` in the batch's C and passes after.

## A second fix, written on `v0291/s2-gen` and not kept

Lane v91-s2-gen (2026-12-16, Claude Opus 5.5) fixed it independently, before #2519 reached develop:
`_layout_gen_frame` (`src/codegen/exprs/gen.yo`) called `collect_type` on a coroutine's resume type before
`_coro_param_slot`, so the first `get_type_string` met a collected type. Before that change (a stage 1 of `ad2f6e172`)
the lane's test made the whole of `tests/coroutines.test.yo` fail to compile, 66 of 66, with `unknown type name`; after
it, 66 of 66 passed.

On the v0.2.91 integration chain (2026-12-17) the lane was rebased onto develop, which has #2519. A stage 1 of the
rebased lane WITHOUT the `gen.yo` change passes all 70 tests of `tests/coroutines.test.yo`, including both
uncalled-coroutine tests, and the doc's filtered run (`--test-name-pattern "a coroutine takes a value at each resume
and ends with a result"`). #2519's hook covers the resume type, so the `gen.yo` change was dropped; the lane's test
stays.

### Test

`tests/coroutines.test.yo`, "a coroutine nothing calls declares its resume type after the types its fields name": two
uncalled coroutines whose resume types are `UncalledWatcher(w : &UncalledWorld)` and `UncalledHolder(w :
UncalledWorld)`, a reference field and a by-value field (#2519's test has the reference field only).
