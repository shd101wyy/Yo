# A `&Dyn` match binding read after a `yield` reads the arm's C local

**Severity:** S1 — a valid generator reads an uninitialized C local after it resumes: a call through the value
jumps to a null function pointer (rc=139), or uses garbage silently.

## Symptom

Found writing std's `error_chain` as a generator (GENERATORS G-4); std's form computes the next link before the
`yield`, which does not hit it. Reproducer (`tmp/fixme.yo`):

```yo
{ eprintln } :: import("std/fmt");
{ Error, AnyError, Context } :: import("std/error");
{ String } :: import("std/string");

_src :: (fn(generic(p : Origin), e : &(Dyn(Error), p)) -> Option(&(Dyn(Error), p)))(e.source());

chain :: (fn(err : &Dyn(Error)) -> Impl(Iterator(Item := &Dyn(Error))))(
  gen({ err }() => {
    mut(cur) := Option(&Dyn(Error)).Some(err);
    while(true, {
      match(
        cur,
        .Some(link) => {
          yield(link);
          cur = _src(link);
        },
        .None => {
          break;
        }
      );
    });
  })
);

main :: (fn() -> unit)({
  (base : AnyError) = dyn(Box.new(String.from("boom")));
  (top : AnyError) = dyn(Box.new(Context.new("while loading", base)));
  mut(it) := chain(&top.*);
  match(it.next(), .Some(link) => eprintln(&link.to_string()), .None => ());
  match(it.next(), .Some(link) => eprintln(&link.to_string()), .None => ());
});
export(main);
```

The tree of `v0290/g4` (stage 1): the first link prints, the second `next()` crashes (rc=139, ASan: SEGV, "pc points
to the zero page"). Walked with `for` instead of `next()` the same generator happened to print both links (the
stack slot still held the value). The step function, from `--emit-c`:

```text
case __YO_T_..._SOME: {
  __yo_t_9258289812456890487 __yo_v_link = ((__yo_t_9258289812456890487)(sm->var_cur_....data.__yo_v_Some.__yo_v_value));
  sm->var_link_387853064241506933 = __yo_v_link;
  *__yo_res = sm->var_link_387853064241506933;
  sm->__yo_fs = 1;
  return __YO_STEP_PENDING;
  __yo_resume_1: ;
  ... = yo_id_...((__yo_t_9258289812456890487)(__yo_v_link));     // the C local, never set on this path
```

## Root cause as filed (not yet traced to the line)

`link` is a frame field (it is live across the `yield`), and its slot is stored. The read after the resume, an
argument to a call whose parameter is a `&(Dyn(Error), p)`, names the arm's C local `__yo_v_link` instead of the
slot. Whether a method call on the binding after the `yield` or a sized binding reads the slot was not checked
on the manual `next()` walk. The argument path (`_materialize_arg`'s atom branch, `src/codegen/exprs/other-fn-call.yo`)
keeps a name `already_in_scope` when the atom's code is not a slot read; the atom's code for this fat binding is the
C local, so the shadow slot (`_bind_pattern_name` → `_shadow_slot_set`) is either not recorded for a fat
reference binding or not consulted on this read. The scope run's fix for a `&str`/`&[T]` local across a suspension
(`issues/fixed/2026-12-16-a-str-or-slice-local-across-a-suspension-reads-as-empty.md`) covered `:=` bindings, not
pattern bindings.

Workaround: use the binding before the `yield` (`cur = _src(link); yield(link);`).

## Root cause, traced (2026-12-16, lane `v91-async-destr`)

The bug is not specific to `&Dyn`, to `gen`, or to a fat binding. Any reference payload bound by a `match`
arm (an `is_ref` binding, such as `.Some(v)` of an `Option(&T)`) and passed as a call argument after a
suspension reads the arm's C local. The checks were run on the v0.2.90 chain at `5c3b5c038`, where a
`{ err }` capture of a `&Dyn` does not compile yet (g4 fixes that), so the `&Dyn` shape is reached through
a captured `&AnyError` (`Option(&Dyn(Error)).Some(&top.*.*)`).

| After the `yield` (or `await`) | Before the fix |
| --- | --- |
| `f(v)`, `f : fn(&i32)`, `v` a `&i32` payload | garbage: `(int32_t)(__yo_v_v)`, the pointer's bits |
| `f(v.*)`, `f : fn(i32)` | garbage, the same C |
| `f(link)`, `f : fn(&Dyn(Error))` | uninitialized fat pair: SEGV in `next()` |
| `v.* + 0`, `w := v`, `link.source()`, `yield(link)` | correct |
| the same in an `io.async` body across an `await` | garbage |

The atom generator renders such a binding through its slot: `(*sm->var_v)`, the slot holding the pointer,
or, for a `&Dyn` binding whose atom is the unsized referent, `(*sm->var_link)`, decision 49's spelling of
the fat pair `sm->var_link`. `_materialize_arg` (`src/codegen/exprs/other-fn-call.yo`) took only `sm->…`
and a `&` match binding's `(*sm->…)` as slot reads. Every other `(*sm->…)` fell through to
`already_in_scope`. The arm had declared `__yo_v_v` and `__yo_v_link` in its open C block, so the argument
became that C local. The resume jumps into the block past the local's initialization, so on the next step
the local is uninitialized. The restriction to `&` match bindings came from #1795 ("only a & match
binding's (*sm->…) read is passed as a slot read") and was never widened to the other bindings that read
through a pointer slot.

The g4 note was right that `_materialize_arg` was the place. The shadow slot is recorded and consulted: the
operator and `:=` paths read it.

## Fix

In `_materialize_arg`, an argument code that reads a task slot, `sm->…` or `(*sm->…)`, is a slot read for
any binding. A by-value slot read is passed in place. An unsized operand's `(*X)` passes the fat pair `X`,
as the materializing branch already did for a temp (decision 49; one `value_code` now serves both
branches).

## Regression test

- `tests/generators.test.yo`: "a reference match binding passed as a call argument after a yield reads its
  frame slot" (`&i32` and `v.*` arguments) and "a &Dyn match binding passed as a call argument after a
  yield reads its frame slot". The second steps with `next()`, because a `for` walk left the dead local's
  stack bytes in place and passed by chance.
- `tests/async-await.test.yo`: "a reference match binding passed as a call argument after an await reads
  its task slot".

All three fail with the base's stage 1 (`5c3b5c038`) and pass with the fix.
