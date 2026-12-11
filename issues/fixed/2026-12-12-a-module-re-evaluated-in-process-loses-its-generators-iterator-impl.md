# A module re-evaluated in process loses its generators' `Iterator` impl: `yo fix`'s second pass fails

**Severity:** S2 — any file that holds a `gen` expression fails its second
evaluation in one process with a false error, so `yo fix` cannot finish a
repair in such a file (it reports the file as still failing after applying
the repair), and an LSP edit to such a file shows the same false error.

- Filed: 2026-12-12 by lane `gen23` (v0.2.88, GENERATORS G-2), found while
  recording the E0944 repair's cli-case. Present since G-1b (v0.2.87).
- Status: fixed on `v0288/gen2`.

## Reproducer

`tmp/fixgen.yo` (now `tests/cli-cases/fix-reevaluates-a-generator/fixture/main.yo`):

```yo
{ println } :: import("std/fmt");
upto :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      yield(i);
      i = (i + i32(1));
    });
  })
);
main :: (fn() -> unit)({
  counter := i32(3);
  for(upto(countr), v => println(v.to_string()));
});
export(main);
```

`yo fix tmp/fixgen.yo` with the v0.2.87 seed (`YO_DEBUG_FIX=1`):

```text
[fix]   span.path="tmp/fixgen.yo" repair="counter" msg=Variable "countr" not found.
fix: tmp/fixgen.yo:13:12: rename to "counter"
[fix]   span.path="tmp/fixgen.yo" repair=none msg=Function body has type gen@tmp/fixgen.yo:3:3, which does not implement required trait Iterator of the declared result Impl(Iterator)
yo: error: fix: 1 file(s) still do not evaluate — run `yo check tmp/fixgen.yo` for the remaining diagnostics
```

The rewritten file evaluates when checked on its own.

## Root cause

`src/evaluator/builtins/gen.yo` keeps a generator type per instance key
(`g_gen_type_of_key`, `g_gen_types`) and registers the type's `Iterator`
and `Drop` impls only when it makes the type. `mm_invalidate_document`
(`src/module-manager.yo`) drops a rewritten module and purges the impls it
registered, by owner, but not the key cache. The re-evaluation found the
key, reused the type and registered no impl, so the body's type did not
implement `Iterator`.

## Fix

The instance keys are recorded under the module that made them
(`owned_keys_record(&g_gen_keys_owned, key)`), and `mm_invalidate_document`
calls `purge_gen_types_owned_by(owner)`, which drops each key and its
`GenTypeInfo`. The re-evaluation makes the type and its impls again (the
struct id is a hash of the key, so it is the same id).

Test: `tests/cli-cases/fix-reevaluates-a-generator` (rc=1 and the false
error before, rc=0 after), and `tests/cli-cases/fix-boxes-a-recursive-generator`,
whose two repairs take two passes.
