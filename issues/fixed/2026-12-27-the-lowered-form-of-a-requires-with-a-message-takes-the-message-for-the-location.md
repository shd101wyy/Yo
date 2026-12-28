# The lowered form of a `requires` with a message takes the message for the location

**Severity:** S3: no output of a released compiler depends on it. The C printer left every body with such a clause to the tree emitter, and the LLVM printer refuses them.

Found by the C printer of lowered bodies (`YO_EMIT_VIA=auto`), on develop 3a48530357.

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("abc");
  _b := s.byte_at(usize(7));
});
export(main);
```

`YO_YIR=dump:yo_id_9106462114139038014000000` of `String.byte_at`, whose clause is `requires(index < self.len(), "String.byte_at: index out of bounds")`:

```
s7   check(requires c0, copy _3, "requires failed: index < self.len()", at static "String.byte_at: index out of bounds")
```

`YO_EMIT_REPORT=1`: `[emit] yir: left std/string/string.yo:657:9: …: form: a check's location is no SourceLocation`.

## Root cause

The guard of a clause ends in `__yo_panic(message, location?, detail?)`: the location stands there when the caller's site is reported, and the detail when the clause carries a message (`_build_staged_assert_call`). `_check_fail` (`src/evaluator/yir-build/lowered.yo`) read the second argument as the location whatever its type was, and dropped a third one. `CheckFail` had no field for the detail.

## Fix

`CheckFail.detail` is the operand of the message. The lowering tells the two arguments apart by type, as the tree emitter does. The message is evaluated only when the check fails, so one that needs statements of its own is counted as not lowered. The validator wants a string (V4), the dump prints `says <operand>`, and the C printer passes it to the function a failed check calls. The LLVM printer counts such a check as not printed.

Tests: `nth` in `tests/yir/dump/lowered/clauses.yo`; `CheckAddsNumber` in `tests/internal/yir-validator.test.yo`; `guarded` in `tests/internal/yir-printer.test.yo`.
