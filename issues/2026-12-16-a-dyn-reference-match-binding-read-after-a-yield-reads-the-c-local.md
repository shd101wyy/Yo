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

## Root cause (not yet traced to the line)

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
