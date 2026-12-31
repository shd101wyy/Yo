# A clause message that is a method call leaves its body to the tree emitter

**Severity:** S3. The body has no lowered form: the C printer leaves it to the tree emitter, `YO_EMIT_VIA=yir` is an error, and `yo check --report` says nothing of its checks.

**Found:** 2026-12-31, while the switch of the default printer was tested. **Status:** fixed (v0.2.98).

## Reproducer

```yo
{ assert } :: import("std/assert");
at_least :: (fn(n : i32, requires(n > i32(3), `n is ${n}`.as_str())) -> i32)(n - i32(1));
main :: (fn() -> unit)({
  assert(at_least(i32(7)) == i32(6), "six");
});
export(main);
```

`YO_EMIT_VIA=yir yo compile main.yo`:

```
error: YO_EMIT_VIA=yir: the function yo_id_232491752597960903429809 is not printed from its lowered body: unlowered: refused
```

`YO_YIR=survey` names the cause:

```
[yir] fault V4: body main.yo:2:88: s15: a check's detail has type str, which is no string at s15
```

## Root cause

A call that returns a reference, in no slot for one, is the place behind the reference: `x.as_str()` is a `str` there. A panic evaluates its detail with no type to fill. The lowering of a check (`_check_fail`, `src/evaluator/yir-build/lowered.yo`) read that place and gave the check a `str`, where the validator wants a `&str`.

## Fix

The check takes the reference the place is seen through (`reference_to`, `src/evaluator/yir-build/builtins.yo`), as every builtin that borrows its argument does.

`tests/cli-cases/a-requires-reports-its-message` has such a clause (`first`). It passed because the tree emitter took the body; it runs under `YO_EMIT_VIA=yir` now.
