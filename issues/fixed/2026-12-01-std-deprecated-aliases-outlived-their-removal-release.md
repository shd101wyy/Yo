# std still exports the module-prefix aliases marked "DEPRECATED, removed in v0.2.32"

**Severity:** S3: nine std modules publish about 45 alias functions whose doc comments say they were removed in v0.2.32. `yo doc` lists them, they still compile, and they go against the "no backward-compatibility scaffolding" rule.

**Status:** FIXED on `v0283/aliases`. Every alias block, its `export(...)`
entries and the module-header sentence naming it are deleted, with no
forwarder; each use site is rewritten to the current name. Before that the
line read: OPEN, found by the AGENT_KNOWLEDGE_CONSOLIDATION K7 audit
(`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` §7), fix scheduled
separately.
**Found:** 2026-12-01, during K7's grep audit of the std doc comments, on
develop `a4083b16a`.

## Reproducer

`tmp/fixme.yo`:

```yo
base64 :: import("std/encoding/base64");
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  mut(data) := ArrayList(u8).new();
  data.push(u8(65));
  _s := base64.base64_encode(&data); // DEPRECATED, "removed in v0.2.32"
});
export(main);
```

With the tree binary of develop `a4083b16a` (`yo 0.2.81`),
`yo check tmp/fixme.yo --std-path ./std` prints:

```text
check: tmp/fixme.yo — evaluator OK
```

and exits 0. Expected: an error, because `base64_encode` should not resolve.
After the fix the same command exits 1 with
`error[E0403]: Module field "base64_encode" not found in module type`.

## Root cause

The 2026-09-11 encoding sweep (D2, module-prefix stutter) renamed the
functions and kept each old name as a one-line alias "for one release", in
a block headed `DEPRECATED module-prefix aliases (D2) — REMOVED IN v0.2.32`.
The deletion never happened. The aliases and their `export(...)` entries
are still in:

- `std/encoding/base64.yo` (6: `base64_encode`, `base64_encode_url`,
  `base64_decode`, `base64_decode_url`, `base64_decode_exn`,
  `base64_decode_url_exn`)
- `std/encoding/csv.yo` (5), `std/encoding/hex.yo` (3),
  `std/encoding/html.yo` (2), `std/encoding/percent.yo` (3),
  `std/encoding/toml.yo` (2), `std/encoding/utf16.yo` (3)
- `std/encoding/json.yo` (the 12 `json_*` aliases and `json_parse_result`,
  D13)
- `std/string/string.yo`: the eight `parse_*() -> Option(T)` spellings that
  `s.parse(T)` replaced (D12). The module's `## Stability` section says
  freezing waits on their deletion.

A related overlap is not an alias: `std/process/command.yo` still exports
the bespoke `write_stdin` / `read_stdout_to_end` / `read_stderr_to_end`
beside the `take_*` pipe handles. Its Stability section says removing them
is breaking and has not happened.

## Fix

Delete every alias block, its `export(...)` entries, and the module-header
prose that mentions it (the `json_parse_result` sentence in `json.yo`'s
Stability section, and the `string/index.yo` and `string/string.yo`
Stability notes). Before deleting, run `git grep` over `src/`, `std/`,
`tests/`, `docs/` and the example projects for each name. Each module then
re-states its Stability without the pending deletion.

Test: `tests/cli-cases/a-removed-std-alias-is-unbound` runs `yo check` on the
reproducer above (E0403) and on `` `42`.parse_u64() `` (E0610, no such method).
It fails before the deletion (rc 0) and passes after.

## Resolution

- Deleted the alias blocks from `std/encoding/{base64,csv,hex,html,percent,
  toml,utf16,json}.yo` (the encoding modules also lose their `DEPRECATED`
  banner), plus `json_parse_result` and its `export` entry.
- Deleted the eight `String.parse_*() -> Option(T)` methods from
  `std/string/string.yo` (`parse_bool`, `parse_f64`, `parse_i64_radix`,
  `parse_u64_radix`, `parse_i32`, `parse_i64`, `parse_u32`, `parse_u64`).
  `parse_bool` and `parse_f64` live on as the private helpers `_parse_bool`
  and `_parse_f64` behind `bool` and `f64`'s `FromString`; the others reduce to
  `s.parse(T)` and `parse_{i64,u64}_radix_res`.
- Rewrote every use: `src/` (`resolver.yo`, `main.yo`, the evaluator and
  codegen index parsers, `comptime-data.yo`'s `json.parse_string` /
  `toml.parse`), `std/` (`toml.yo`, `http.yo`) and `tests/`. An `Option`
  consumer reads `s.parse(T).ok()`; a site that already took `.unwrap_or(d)`
  reads `s.parse(T).unwrap_or(d)`.
- The tests of the aliases themselves (each encoding test's "alias delegates"
  assertion, the "deprecated parse_* still agree" test) are deleted; the
  string-parse tests now cover `s.parse(T)`.
- Not an alias, left open: `std/process/command.yo`'s `write_stdin` /
  `read_stdout_to_end` / `read_stderr_to_end` beside the `take_*` pipe handles.

