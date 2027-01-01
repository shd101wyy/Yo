# Error Diagnostics: Codes, `yo explain` and Machine-Readable Output

What the compiler prints when something is wrong: the formats it prints in, the
repairs it offers, its warnings and its error codes. Every error is a structured
diagnostic: a severity, a message, an exact source span, and, where they apply, a
code, a help line and a repair.

## The render formats

The default (human) format is rustc-shaped — one block per entry, entry 0 is
the primary error, later entries are notes:

```bash
$ yo check ./src
error[E0401]: Variable "undefined_fn_xyz" not found.
  --> src/main.yo:12:3
   |
12 |   undefined_fn_xyz();
   |   ^^^^^^^^^^^^^^^^
help: run `yo explain E0401` for more information
```

`--error-format` selects the rendering. Every command takes it, before or after
the subcommand, and the `YO_ERROR_FORMAT` environment variable sets
the same thing at lower precedence:

```bash
yo --error-format short check ./src     # one line per entry
yo --error-format json compile app.yo   # machine-readable
YO_ERROR_FORMAT=json yo build           # same, via the environment
```

- `human` (default) — the block render above.
- `short` — `path:row:col: error[CODE]: message`, grep-friendly.
- `json` — one JSON object per line and diagnostic, 0-based positions, plus the human
  render under `rendered` so a single consumer can show either. Laid out over
  several lines, one looks like this:

```json
{
  "code": "E0401",
  "severity": "error",
  "message": "Variable \"countr\" not found.",
  "span": { "file": "src/main.yo", "row": 4, "col": 11, "end_col": 17 },
  "labels": [],
  "notes": [],
  "repair": {
    "file": "src/main.yo",
    "row": 4,
    "col": 11,
    "end_col": 17,
    "replacement": "counter",
    "description": "rename to \"counter\""
  },
  "help": "did you mean \"counter\"?",
  "rendered": "error[E0401]: ..."
}
```

- `sarif` — the whole diagnostic group as one [SARIF](https://docs.oasis-open.org/sarif/sarif/v2.1.0/sarif-v2.1.0.html)
  2.1.0 log on stdout: codes become driver rules, positions are 1-based per
  the SARIF spec, and a mechanical repair becomes a `fixes` entry — the
  field GitHub code scanning and most CI lint pipelines ingest. Never
  colored, whatever `--color` says.

`yo test` reports its results separately: `yo test --json` prints one JSON object
per test and a closing summary, and `yo test --json-summary` adds the line
`{"passed", "failed", "total"}` to the human summary.

### Color

The human render colors its output when it is writing to a terminal: the
severity header and its carets carry the severity color (red/yellow/cyan),
the `-->` anchor and gutter carry blue, and `help:` labels magenta. `--color`
stands where `--error-format` does, with the `YO_COLOR` environment
variable at lower precedence:

```bash
yo --color always check ./src    # force color even into a pipe
yo --color never check ./src     # force plain text
YO_COLOR=always yo build         # same, via the environment
```

`auto` (the default) colors only when stderr is a terminal, `NO_COLOR` is
unset (https://no-color.org), and `TERM` is not `dumb`; an explicit
`--color always` overrides all three. `short` output stays plain — it exists
for grepping — and `json` output never carries ANSI escapes, including the
human text embedded in its `rendered` field, so a machine consumer gets
byte-identical payloads whatever `--color` says. `yo lsp` ignores the flag:
protocol frames are a data channel.

### Repairs and `yo fix`

A diagnostic carries a `repair` when exactly ONE edit fixes it; the compiler
never guesses between alternatives, so a message that names two possible fixes
carries none. The `repair` of the JSON render (0-based,
columns count characters, `col == end_col` is an insertion) is the same edit `yo fix <path>`
applies, formatting each file it rewrites and re-running until a pass changes
nothing. `yo fix --dry-run` prints the repairs without writing.

Some of the repairs the compiler computes:

| diagnostic | repair |
| --- | --- |
| E0401 name not found, one close candidate in scope | rename the token (`countr` → `counter`) |
| E0401 name not found, exported by exactly one std module | insert `{ name } :: import("std/…");` above the first non-comment line (the help names the module; two exporting modules, or a rename candidate as well, give help only) |
| E0008 a missing `;`, when the next line cannot belong to the statement | insert it at the end of the statement |
| E0917 a write to a binding without `mut` | wrap the declared name: `x := v` → `mut(x) := v`, `(x : T) = v` → `(mut(x) : T) = v`, `.Some(v)` → `.Some(mut(v))` |
| E0645 `Iterator(Item : T)`, an applied trait that fixes an associated type with another operator than `::` | write `::` |
| E0647 `(x : T) := v` or `(x : T) :: v` | `(x : T) = v`, `(comptime(x) : T) = v` |
| E0007 `{ a, b }`, `{ k : v }` as a value — a bare expression brace is a block | insert `.` before the `{` (the record `.{ … }`) |
| E0007 `.{ a } := s`, `.V(.{ x })` in a pattern — a dot on the binding side | delete the `.` |
| E0007 `.{ a; b }` — a dotted block | delete the `.` |
| E0618 a named callable passed bare into a `Dyn(Fn(...))` slot | erase the name over the pointer the slot takes: `run(f)` → `run(dyn(Box.new(f)))` (`dyn(Rc.new(f))` for an `Rc`, `dyn(&f)` for a reference; a longer value gives help only) |
| E0620 `dyn(v)` of a named plain value | box it: `dyn(v)` → `dyn(Box.new(v))` (a longer value gives help only) |
| E0628 `Trait.m(x, …)`, a requirement called off the bare trait | qualify the trait with the first argument's type: `View.view(c)` → `(C <: View).view(c)` (an uncalled read, or a member without `self`, gives help only) |
| `Module not found` for an import whose kebab-case spelling reaches exactly one module | rewrite the import string to that spelling (`./string_util.yo` → `./string-util.yo`); segment-wise `_` → `-` and lower case, no other guess. Several matches, or none for a path that breaks the naming rule, give help only |

Three errors about writes carry a help line that names the way out, and the
pages on ownership explain them: E0917, a write to a binding that is not
`mut(...)` ([SYNTAX.md](./SYNTAX.md#bindings-are-immutable-unless-declared-mutname));
E0916, a `mut(...)` global lent to a call
([Module-level places](./OWNERSHIP_AND_BORROWING.md#module-level-places)); and
E0919, a write through an `Rc` or `Arc` handle
([Writing a shared value](./SHARED_OWNERSHIP.md#writing-a-shared-value)).

### Rewrites on request

Each of these options of `yo fix` runs one rewrite and nothing else. All of them
format the files they rewrite, and take `--dry-run`:

| option | rewrite |
| --- | --- |
| `--unused-imports` | removes the imported names a file does not use ([Warnings](#warnings)) |
| `--module-names` | renames files and directories to kebab-case, and the imports with them |
| `--generic-bounds` | writes the bounds that E0634 asks for |
| `--rest-patterns` | writes `.V(..)` for `.V(_, _)` |
| `--unsafe-wraps` | writes `unsafe(...)` around a raw operation outside one (E1001) and takes away a wrap that holds none (E1002): [Memory Safety](./MEMORY_SAFETY.md#unsafe-what-goes-inside) |
| `--one-clause` | gives each condition of a `requires`, `ensures`, `invariant`, `where` or `duck` a clause of its own (E0957) |
| `--spec-baseline` | writes the `spec-baseline.tsv` of the package, which turns on the written-spec rule E0953: [Written specs](./FORMAL_VERIFICATION.md#written-specs) |

**`--module-names`** applies the naming rule for modules: a `.yo` file, a
directory and a `[modules]` key are kebab-case
([Naming convention](./SYNTAX.md#naming-convention)).

- Every `.yo` file or directory under the paths whose name holds `_` or an
  upper-case letter is renamed: `_` becomes `-`, upper case is lowered, a
  leading or trailing `-` is dropped (`array_list.yo` → `array-list.yo`,
  `_fsm.yo` → `fsm.yo`).
- Everything that resolves to a renamed file is rewritten: `import("…")` strings, the
  `[modules]` keys and values of the `yo.toml` above the paths, and the
  `root : "…"` paths of `build.yo` files. A path in a comment, a shell script or
  a string literal of a test is not.
- The renames are printed, `fix: rename old -> new`, and `[modules] old -> new`
  for a key, which is a name that downstream packages import by.
- An import that does not resolve is pointed at the one module that its
  kebab-case spelling reaches, so a package whose dependency renamed a module runs
  `yo fix . --module-names` once. Several candidates are listed and left as
  written.
- A name whose new spelling already exists (`foo_bar.yo` beside `foo-bar.yo`),
  or two names that become one, refuse the whole run before anything is written.

**`--generic-bounds`** writes, for each use that E0634 reports
([below](#generic-bounds-e0634)), the bound that provides it, when exactly one
trait does: `x + y` is `Add(T)(Output :: T)`, `x == y` `Eq(T)`, `x < y` `Ord(T)`,
`x.clone()` `Clone`, a call's `where(U <: Hash)` `Hash`. The bounds of one binder
go into one `where(T <: (A, B))` on the `fn(...)` or `impl(...)` that declares it.
`T(0)` becomes `T.from_int_literal(0)` with `T <: FromIntLiteral`, and a `T`
passed to a callee's `duck(U)` binder gives the caller a `duck(T)`. A use that no
known bound provides (a field of `T`, a numeric conversion, a method that no
trait or several traits declare) is reported and left as it is, and the run exits
non-zero. Run it again until it reports nothing: a use behind the first failure
of a body shows once that failure is gone.

**`--rest-patterns`** writes `.V(..)` for a variant pattern whose sub-patterns
are all `_` and number two or more, at any depth of a `match` arm: `.Rect(_, _)`
becomes `.Rect(..)`, so the arm still compiles when `Rect` gains a field
([Pattern Matching](./PATTERN_MATCHING.md#pattern-forms)). It leaves `.Some(_)`,
a pattern that binds or names a field, and a tuple or struct pattern. A pattern
with a comment between its parentheses is reported and left. Nothing is
evaluated, so a file that does not evaluate is rewritten too.

## Generic bounds (E0634)

A generic body is checked once, at its definition, against the bounds its
signature declares, whether or not the function is ever called: a type
variable provides only what its `where(...)` bounds declare, with their
supertraits and the blanket impls over them. An operator, a method, a field,
`T.member`, `T(...)` or a numeric conversion on a type variable, and a call
passing it where the callee requires a bound the caller's bounds do not
entail, are error E0634; so is passing a checked type variable to a callee's
`duck(...)` binder, unless the caller names it in a `duck(...)` of its own —

```text
error[E0634]: no bound of `T` provides `clone` (`T` declares no bound)
  --> main.yo:5:49
  |
5 | twice :: (fn(generic(T : Type), x : &T) -> T)(x.clone());
  |                                                 ^^^^^
help: add `where(T <: Clone)` to the signature that declares `T`, or `duck(T)` to check this use at each instantiation instead
```

Every such use in a body is reported. The check runs in `check`, `compile`, `build`, `test` and the
language server, over every module the program reaches, a dependency's
included. An integer literal of type `T` is
`T.from_int_literal(0)` under `T <: FromIntLiteral`; `T(0)` is E0634, whose
help writes it. `yo fix <path> --generic-bounds` writes the bounds it
can name. A binder whose uses only an instantiation can judge goes in a
`duck(...)` clause of the signature, and its uses are then checked at each
instantiation ([FUNCTIONS.md](./FUNCTIONS.md#generic-function)).

## Members of `Self` in a generic `impl`

A method or field of `Self` that no `impl` of the type constructor gives, for
any arguments, is an error at the definition, whether or not anything
instantiates the type: `self.no_such()` and `Self.no_such()` are E0610 and a
field that is not there is E0406, as in a function that is not generic. A
member that some `impl` gives under a `where` or for other arguments is
accepted at the definition and judged at each instance. The question is asked
once every `impl` of the program is registered, so a later `impl` or one in
another module counts.

## Warnings

`check`, `compile` and `build` also carry warning-severity diagnostics for
code that compiles but looks wrong. The first family is **unused variables**:
an initialized local whose value nothing ever reads warns once at the end of
its scope —

```text
warning: unused variable `x`
 --> src/main.yo:3:3
  |
3 |   x := i32(7);
  |   ^
help: prefix the name with `_` to silence this warning
```

Reading a variable marks it used; only assigning it does not (`x := 1; x = 2;`
still warns — the value never influenced anything). A `_` name prefix silences
the warning, parameters and module-level bindings are never warned, and
warnings never change the exit code. In the `json` render they arrive as JSON
Lines with `"severity":"warning"`, in `short` as `warning:` lines.

The second family is **unused imports**: a name that a top-level
`{ … } :: import("…")` binds and that the file never writes again —

```text
warning: unused import `B`
 --> main.yo:1:6
  |
1 | { A, B } :: import("./lib.yo");
  |      ^
help: `yo fix main.yo --unused-imports` removes it, or rename it `B : _B` to keep it
```

It is read from the text of the file, so a use in a template string, in a
contract clause, in a `test(...)` body or in a branch for another target
counts. A name that appears only after a `.` (a member, a variant) is unused. A
bound name that starts with `_` is silent, and so is a bare `import("…");`.
The files of the command are warned about, and the modules they import that
belong to their project (under its `yo.toml`).

`yo fix <path> --unused-imports` removes the names, and plain `yo fix` does the
same in a file that checks. A list left without a name becomes
`import("…");`, because loading a module registers its `impl`s and runs its
initializers. A list with a comment inside its braces is named and left as it
is.

The third family is **module names**. `check` and `compile` warn once per
`.yo` file or directory they evaluated whose name holds `_` or an upper-case
letter, when it is project-local: a `yo.toml` sits at or above it and it is not
a dependency in the content store —

```text
warning: module file name `string_util.yo` is not kebab-case
 --> src/string_util.yo:1:1
help: rename it `string-util.yo`: `yo fix . --module-names` renames every such file and directory under the project and rewrites the imports, `[modules]` entries and `build.yo` roots that reach them
```

`yo fmt` does not rename files; `yo fix <root> --module-names` does
([above](#rewrites-on-request)).

The compiler also warns of a `match` arm that several earlier arms cover
together, and of a pattern name that is also a `comptime` parameter or a
compile-time variable: such a name binds and does not compare
([Pattern Matching](./PATTERN_MATCHING.md)).

## Error codes and `yo explain`

Errors of a known family carry a stable `EXXXX` code in the header and a
`help:` tail pointing at the explainer. The code belongs to the mistake, not to
the wording: the place that raises an error names its family, so the same
underlying mistake produces the same code whichever stage reports it (an
argument of the wrong type is E0601 whether it is a function argument or a
variant payload), and rewording a message never moves its code. Errors
without a family render without a code.

Codes are allocated in bands: E00xx–E02xx syntax, E03xx–E05xx name/scope/
module resolution, E06xx–E08xx types and traits, E09xx–E10xx ownership and
async, E11xx–E12xx comptime, E13xx internal codegen, E15xx the CLI/build/
dependency toolchain. Two of those bands name failures that have no source
span. `E1301` is the internal-compiler-error wrapper — a compiler bug, to
report rather than chase in your program. Most of the E15xx family is what
`yo install` / `yo add` / `yo update` raise — the fetch, manifest and lock
failures an agent hits on a fresh clone — and the rest is about the backend:

| code | failure |
| --- | --- |
| E1501 | a dependency could not be fetched (`--offline` with nothing cached, an unreachable, missing or private repository, no `git` on `PATH`) |
| E1502 | no `yo.toml` at or above the working directory |
| E1503 | `yo.lock` disagrees with `yo.toml` (out of date, absent or unusable under `--locked`) |
| E1504 | a dependency tree (just fetched, or in the store) does not hash to what `yo.lock` records |
| E1505 | no tag of the dependency satisfies every requirement on it |
| E1506 | a package name (`[package] name`, a dependency key, `yo add --name`) outside `[A-Za-z0-9_-]+` |
| E1507 | no C compiler that reads LLVM IR, for a build through the LLVM backend ([C or LLVM IR](./INSTALL.md#c-or-llvm-ir---backend)) |
| E1508 | a target that the LLVM backend does not build for |
| E1509 | an option that only the other backend has, `--emit-llvm` with C for one |
| E1510 | a function that the LLVM backend does not compile; `--backend c` compiles it |
| E1511 | the compiler gave one value two types: a compiler bug, to report |
| E1512 | a source of `build.c_library` that is not a `.c` or `.m` file inside the package |
| E1513 | Objective-C for a target other than macOS, or without Apple's SDK |
| E1514 | `build.framework` for a target other than macOS |
| E1515 | a module that links a library made from Yo: link it to the program, or import the other module |

These render with their code and the `explain` tail like any other error, and
`--error-format json` carries the code, so an error router can branch on the
family instead of string-matching prose.

```text
$ yo explain E0401
E0401 — name not found

No binding with this name is visible at this point.

Check the spelling first. [...]

Example — this fails:
  main :: (fn() -> unit)({
    helpr();
  });
  helper :: (fn() -> unit)(());

Example — write this instead:
  [...]
```

- `yo explain --list` — every registered code with its one-line title.
- `yo explain E0401 --format json` — the full entry as JSON (for tooling).
- `yo explain E0401 --lang zh-CN` — the Chinese version of the entry; the
  `YO_LANG=zh-CN` environment variable does the same.

For a code that does not exist, `yo explain` names the nearest one that does.

## Where an error is reported

An error points at the code that caused it: the argument that does not fit its
parameter, the field a constructor call is missing. An error raised inside the
standard library, while checking a call you wrote, is reported at that call,
with the standard-library location as a note:

```text
error[E0602]: Type P does not implement required trait Display.
   --> main.yo:6:3
   |
 6 |   println(&p);
   |   ^^^^^^^
help: run `yo explain E0602` for more information

note: raised here, inside the standard library
   --> /…/std/fmt/index.yo:59:53
   |
59 | println :: (fn(generic(T : ?Sized), v : &T, where(T <: Display)) -> unit)({
   |                                                     ^^
```

## Where diagnostics surface

- `yo check`, `yo compile`, `yo build`, `yo test`, `yo install` — every CLI
  edge prints each diagnostic exactly once, in the selected format.
- `yo lsp` — the language server receives diagnostics through a structured
  channel (exact ranges, no text re-parsing), so editors get precise squiggles
  even when the error originates in an imported file.
- Runtime panics carry a location suffix: `message (at app.yo:5:3)`, the path
  relative to the file's package root. Through std's `panic`, the `assert`
  family and `Option`/`Result` `unwrap`/`expect` the site is the caller's —
  each takes `(loc : SourceLocation) ?= caller_location()`.

## C-compiler diagnostics (`--line-directives`)

With [`--backend c`](./INSTALL.md#c-or-llvm-ir---backend) a program goes through C.
Without help, a C compiler's own diagnostic points at a line of the generated
`yo.c`, a machine-generated file nobody reads. `yo compile --backend c
--line-directives` gives it a Yo location: the emitted C carries `#line` directives
that map every statement back to its `.yo` source, and restore directives that
give compiler-generated code (drops, async state machines, runtime
scaffolding) its honest C numbering:

```c
#line 42 "root:/app.yo"
  len := __yo_strlen(...);
#line 2603630 "out.c"
```

With the flag on:

- a C debugger (lldb/gdb on the compiled binary, ideally with `-g`) steps
  through `.yo` files — breakpoints on Yo lines and files work;
- C-compiler diagnostics for code that came from Yo report the `.yo`
  position, and a failed compile re-renders them as regular structured
  diagnostics in the selected `--error-format` — `error: incompatible
  pointer types` shows a `--> app.yo:12:9` anchor like any Yo error;
- a file of the project is named `root:/<path>`, one of the standard library
  `std:/<path>` and one of a package `store:/<hash>/<path>`, so the emitted C does
  not depend on where any of them is. `yo compile -g` needs no more: it gives the C
  compiler the real directories, and a debugger finds the files. When you compile
  the emitted C yourself, say where they are, either to the C compiler
  (`-fdebug-prefix-map=root:/=<project>/`, `-fdebug-prefix-map=std:/=<std>/`; `yo
  compile -g -v` prints the options it uses) or later to gdb (`set substitute-path
  root: <project>`);
- `--emit-chunks` works: each translation unit's restore directives name that
  unit's own chunk file.

The flag is off by default (it grows the emitted C and is a debugging aid);
combine it with `-g` when you want a source-level debugging session.

## Exit codes

Errors exit `1`, success exits `0` — both in every format. Machine consumers
should rely on the exit code for the outcome and on the JSON output for the
detail, not on parsing prose.
