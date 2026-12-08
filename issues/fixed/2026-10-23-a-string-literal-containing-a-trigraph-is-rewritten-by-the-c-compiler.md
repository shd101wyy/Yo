# A string literal containing a trigraph is rewritten by the C compiler

**Severity:** S2 — silently wrong program output: `println("??=")` prints `#`,
and the length taken from the Yo literal then overruns the shorter C literal
(ASan `global-buffer-overflow`).

**Status:** FIXED (2026-12-08) by lane v86-bugs (branch `v0286/fix-trigraph-literal`): every `?` in
an emitted C string literal is `\?` (`## Fix` below). Found 2026-10-23 by the adversarial review of branch
`fix/derive-early-return-drop`. Present with the v0.2.68 seed and a
develop-built binary (`6dee22187`).

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println("what??/ is ??= this??!");
});
export(main);
```

Prints `what is # this|` instead of the literal text. Under
`--sanitize address --allocator system` the run also reports
`AddressSanitizer: global-buffer-overflow` (`'.str.1' is ascii string 'what is # this|'`).

## Root cause

The C string-literal emitters escape `"`, `\` and control bytes but not `?`,
and the driver compiles with `-std=c11`, under which clang and gcc both
replace the nine trigraphs (`??=`, `??/`, `??'`, `??(`, `??)`, `??!`, `??<`,
`??>`, `??-`) inside string literals. `??/` becomes a backslash that escapes
the next character, so a `??/` before a closing quote breaks the C.

## Fix direction

Escape `?` as `\?` in every C string-literal emitter (user strings and
`_idx_c_string_literal` in `src/codegen/utils/index.yo`); it is portable,
unlike `-fno-trigraphs`. Add a test that a literal containing each trigraph
round-trips.

## Fix

As the fix direction says: `_c_string_literal` (`src/codegen/exprs/comptime-value.yo`, the emitter
of every string literal's content, user strings, template parts, panic messages and asm templates)
and `_idx_c_string_literal` (`src/codegen/utils/index.yo`, the source paths in checked-index and
panic sites) emit each `?` as `\?`, so no two `?` are adjacent in the C and no trigraph can form.
`\?` is a C89 escape for `?`, so the bytes and the length are the Yo literal's. The C scanners that
skip over string literals (`_inside_c_string_literal` in `cond.yo` and `match.yo`, the argument
splitter in `other-fn-call.yo`, `chunk-assembly.yo`) already step over any backslash pair.

The test is `tests/string/string.test.yo`'s "String literals carry every trigraph through codegen":
the nine trigraphs, `??/` before a closing quote, and a trigraph in a template string.

## Verification

Rebased on develop `e02b4b9b1`; stage 1 of the head built by the v0.2.85 seed (`--cc clang`, rc 0).

- The reproducer under `--sanitize address --allocator system`: prints `what??/ is ??= this??!`, no
  report. The v0.2.85 seed prints `what is # this|`.
- `tests/string/string.test.yo` (stage 1): 303 passed; the v0.2.85 seed fails the new trigraph
  test. `cond-return-in-string-literal` 2, `string-multibyte-literal` 2,
  `short-circuit-str-literal-arg` 1, `fmt` 18 passed.
- Stage 1 `yo check ./src --std-path ./std` 270/270, `yo check ./std --std-path ./std` 197/197,
  `yo compile src/main.yo --skip-c-compiler` rc 0; seed `yo check ./src --std-path ./std` 270/270.
- `tests/internal/compile.test.yo` 6 passed (stage 1).
- `scripts/cli-diff-test.sh` (stage 1): PASS 554, GOLDEN-DIFF 0, SKIP 1 (network).
- Tree `yo fmt --check`, `scripts/check-issue-refs.sh`, `scripts/check-embedded-yo.sh` (12 sites,
  0 failures).
