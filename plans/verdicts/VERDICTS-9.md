# Fable consult #9 (2026-10-30, single Fable 5.1 agent): .yo file / directory naming

**Recommendation: kebab-case for .yo files and directories** (same reason as package names: a module path is only ever a string, never an identifier). Confidence: ~90% kebab breaks nothing; ~65% on the taste call.

## Breakage audit (origin/develop a8e93166a, yo 0.2.73, scratch project /tmp/kb with kebab file/dir/package/[modules] keys/test file): none found
- Resolution/cache keys (import.yo:167-271; manifest.yo:467 rejects only `/` in [modules] keys); C symbols (yo_id_N ids; _mangle_c_identifier_bytes index.yo:1123); emit-chunks (<base>_chunkNNN.c); build artifacts (init.yo:41-49,81 already kebab-friendly); test runner (ends_with(".test.yo"); names from test("…")); yo doc (module path names; HTML `/`→`__`); yo context; fmt; LSP; Windows. Only shell hazard: a LEADING `-` (ban leading/trailing `-`).
- Only friction: binding mirrors stem (`array_list :: import("…/array-list")`) — 2 of 203 whole-module bindings in src/std/tests; the tree destructures almost everywhere.
- Kebab FIXES today's mixed-separator import string (`import("markdown-yo/block_parser")`), where a wrong `-`/`_` guess is a hard resolve failure.

## Migration: AFTER VBD (post-v0.2.76), one PR, Generation A only (no seed dance)
~120 src + 11 std files; ~1,300 import strings (684 `std/collections/array_list`, 127 hash_map, 69 hash_set, …); known-failing.tsv rows, skills, docs (en+zh), a workflow ref, cli goldens quoting std paths; markdown-yo + downstream the same day. Waiting only because a 120-file src rename conflicts with every open VBD branch.
New `yo fix <path> --migrate module-names`: rename files/dirs with `_`/uppercase to kebab, rewrite every import string / [modules] value+key / build.yo root that resolves to them (via resolve_module_path), idempotent, prints the rename map. AGENTS.md translate-as-you-read line.
Convention text to change: .github/skills/yo-syntax/syntax-cheatsheet.md:423, docs/en-US/DESIGN.md:4337-4342 (+zh-CN).

## Enforcement: convention + warning, never an error, never fmt
yo check/compile warns once per project-local .yo file/dir name with `_` or uppercase, with the --migrate module-names hint; exempt dependencies in the store, tests/origins/corpus, issues/repros, cli-case fixtures.
