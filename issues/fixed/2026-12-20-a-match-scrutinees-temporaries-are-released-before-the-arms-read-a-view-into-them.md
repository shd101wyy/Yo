# A `match` scrutinee's temporaries are released before the arms read a view into them

**Severity:** S1 — use after free in safe code: `match(mk().first(), .Some(p) => … p …)` and
`match(String.from("x=42").split_once("4"), .Some(p) => … p.0 …)` free the temporary the payload points
into before any arm runs, so the arm reads freed memory (AddressSanitizer: heap-use-after-free; without it,
garbage or a failed assertion).

**Status:** fixed 2026-12-20 on `integ/v0291-strings2` (see Fix). Found by the `v91-strings-land` lane:
`tests/regex/regex.test.yo`'s row "String pattern methods with a Regex: starts_with / ends_with / split /
split_once" failed (exit 256) once `split_once` returned views (STD_RUST_ALIGNMENT P-3); `p.0` read the
freed `String` of the `` `x=42` `` template. The defect predates P-3: the v0.2.90 seed with its bundled std
miscompiles the reproducer below the same way.

## Reproducer

`issues/repros/2026-12-20-a-match-scrutinees-temporaries-are-released-before-the-arms-read-a-view-into-them.yo`,
built with the v0.2.90 seed (`yo compile <file> --sanitize address`):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
mk :: (fn() -> ArrayList(i64))({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(7));
  xs
});
main :: (fn() -> unit)({
  match(
    mk().first(),
    .Some(p) => println(&p.*),
    .None => println("none")
  );
});
export(main);
```

```text
==1347048==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c2ff65e1870 at pc 0x5555556cc958 bp 0x7bfff3ffecd0 sp 0x7bfff3ffecc8
READ of size 8 at 0x7c2ff65e1870 thread T1
0x7c2ff65e1870 is located 0 bytes inside of 32-byte region [0x7c2ff65e1870,0x7c2ff65e1890)
freed by thread T1 here:
```

The emitted C for `match(String.from("x=42").split_once("4"), …)` drops the `String` on the line after the
call, before the `switch`:

```c
  __yo_t_… _file____home_temp_158… = yo_id_7700…((__yo_str){ .ptr = (const uint8_t*)"x=42", .len = 4 });
  __yo_t_… _file____home_temp_117… = __yo_fs_7710…((&(_file____home_temp_158…)), (__yo_str){ .ptr = (const uint8_t*)"4", .len = 1 });
yo_id_4683…(&(_file____home_temp_158…));
  switch ((_file____home_temp_117…).tag) {
```

## Root cause

A non-place subject is a one-expression block in the evaluator: the temporaries it makes (the `String` of
`String.from("x=42")`, the list `mk()` returns) ride the subject node's deferred drops. Two codegen points
flushed them before the arms ran, both on the reasoning that "nothing reads those temporaries any more":

- the call emitter's post-call flush (`generate_call_deferred_drops` in `src/codegen/exprs/other-fn-call.yo`),
  because the subject node IS the call node, so its drops are the call's own;
- `_generate_match_expression_body` (`src/codegen/exprs/match.yo`), which flushes them once it has
  materialized the subject into its own temp (`subject_is_own_temp`; added by
  `issues/fixed/2026-10-25-a-match-scrutinee-that-reads-a-field-of-a-call-result-never-releases-the-result.md`).

That reasoning holds for a subject that owns its value, and fails for a subject whose value carries an
origin: an `Option(&T)` or a pair of `&str` views points INTO those temporaries, and the arms read through
it. The borrow checker accepts the program (Rust keeps a scrutinee's temporaries to the end of the `match`,
and so does Yo's evaluator); only the C release came early.

## Fix

`FunctionGenerationContext` gained `held_drop_carriers`: a node-list flush
(`generate_deferred_drop_expressions` in `src/codegen/exprs/drop-dup.yo`, which the post-call flush calls)
of a held carrier emits nothing. `_generate_match_expression_body` holds the subject node while it renders
the subject when the subject's type carries an origin (`type_carries_origin`), and skips its own early flush
for such a subject. The drops stay pending in `generate_match_expression`, which already releases them on
every exit edge of an arm and flushes them after the construct — the path every non-temp subject takes.

Test: `tests/match-structs.test.yo`, "a view into a scrutinee's temporary outlives the arms that read it"
(a `Drop` counter read inside the arm, an `Option(&i32)` and an `Option(&str)` into a temporary, an arm that
returns through the view, and `split_once` over a temporary `String`). Before the fix it fails at its first
assertion ("the temporary is alive while the arm reads it", exit code 6); after, it passes.
`tests/regex/regex.test.yo`'s `split_once` row passes again.
