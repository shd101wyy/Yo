# A verify query declares every generic sort and list datatype the run walked before it

**Severity:** S3 — a performance observation: a function's queries, and so its verify cache keys, depend on which functions the same run verified first, so `yo verify <file>` and `yo verify <dir>` do not share verdicts, and adding a generic function invalidates every query walked after it.

Filed 2026-12-01 by DEFAULT_ON_VERIFICATION's S4 (§5 item 12), measured with
the `yo 0.2.81` tree binary and Z3 5.1.0.

## Reproducer

Log the scripts the solver receives (a `--solver-path` wrapper that copies
its file argument and runs z3), then verify one fixture alone and as part of
its directory:

```sh
yo verify tests/spec/fixtures/valid/decreases-lexicographic.yo --solver-path ./z3log.sh --no-cache
yo verify tests/spec/fixtures/valid --solver-path ./z3log.sh --no-cache
```

Alone, the fixture's three queries have no `declare-sort` line. In the
directory run, the same three queries each start with

```text
(declare-sort __yo_T_T_4290 0)
```

although the fixture has no generic function: the sort belongs to an
abstractly verified generic of a fixture walked earlier. The two runs give
the same function two different texts and so two different cache keys.

## Cause

`_emit` (`src/verifier/vc.yo`) copies two run-wide registries into every
query: `g_uninterpreted_sorts` (one `__yo_T_<param>_<id>` per generic type
parameter any abstract walk met) and `g_list_datatypes` (one `List_<elem>`
per element sort any walk met). Neither is cleared between functions, and
the encoder declares every entry. The per-function `ctx.datatypes` behaves
the same way within one function: an obligation declares every enum
datatype an earlier obligation of the function registered.

An unused declaration changes no verdict, but it is part of the text the key
hashes. Under DEFAULT_ON_VERIFICATION D10, `yo build` proves every module of
a package and `yo check <file>` proves one file; with this defect the two
never answer each other from the cache.

## Fix

`encode_content` (`src/verifier/encode.yo`) declares only the sorts and
datatypes the query names: those its constants, functions, axioms,
assumptions and goal mention, closed over the datatypes it keeps (a kept
datatype's field sorts and element datatypes). A datatype counts as named
when its name or one of its constructors or accessors (which all start
with the datatype's name) appears.

## Test

`tests/internal/verifier-cache-keys.test.yo`: a module's keys are computed,
a module whose walk registers a generic sort (or a list datatype) is
loaded, and the same module, moved, must give the same keys; a hand-built
query must declare only what it names.
