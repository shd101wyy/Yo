# std still exports the module-prefix aliases marked "DEPRECATED, removed in v0.2.32"

**Severity:** S3: nine std modules publish about 45 alias functions whose doc comments say they were removed in v0.2.32. `yo doc` lists them, they still compile, and they go against the "no backward-compatibility scaffolding" rule.

**Status:** OPEN. The fix is a deletion, which the coordinator schedules
separately. The AGENT_KNOWLEDGE_CONSOLIDATION K7 audit found it and did not
delete anything (`plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md` §7).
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

and exits 0. Expected: E0401. `base64_encode` should not resolve, and its
help line should name `base64.encode`.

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

Test: a cli-case that runs `yo check` on the reproducer above and expects
E0401 naming `base64.encode`. It fails today (rc 0) and passes after the
deletion.
