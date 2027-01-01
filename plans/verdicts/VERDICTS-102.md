# VERDICTS-102: the path trait's method (STD_RUST_ALIGNMENT P-2, the fs/path group)

Status: adopted by the coordinator on 2026-12-09, trait name `ToPath` included. Landed with STD_RUST_ALIGNMENT P-2's fs/path PR (lane `p2fs`, v0.2.87); §6's text is applied in `plans/backlog/STD_RUST_ALIGNMENT.md` (§3.3, §4's class-D row, §5's P-2 row, §5.1's fs/path row). The two defects of §5 are filed as `issues/fixed/2026-12-09-an-annotated-str-local-at-a-generic-ref-p-slot-emits-invalid-c.md` and `issues/fixed/2026-12-09-exists-inside-assert-is-read-as-the-quantifier.md`. The probes (`v102-probes/`) stay in the coordinator's directory, not in this repository.

Fable 5.2, 2026-12-09. Measured on origin/develop `e76065f5b` with the v0.2.85 seed (`SEED_VERSION` today). Probes:
`~/Workspace/Yo-wt/v0273/fable/v102-probes/` (`std/` is develop's std; `std-proto/` is the same std with this
verdict's shape applied to `Path.join`/`push`, `File.open`/`open_with`, `read_to_string`, `exists` and `rename`, by
`proto.py`; `std-proto2/path.yo` adds `Path.new(&str)` and the exact trait text of §1).

## 1. Verdict

**The method is `to_path : (fn(self : &Self) -> Path)`: borrowed receiver, owned result. The trait is named for it,
`ToPath`.** `str`, `String` and `Path` implement it. It lives in `std/path.yo`, after the lane's retype of `Path.new`:

```yo
/// A value that names a filesystem path. `to_path` builds the owned `Path`: a parse for text,
/// a clone for a `Path`.
ToPath :: trait(
  to_path : (fn(self : &Self) -> Path)
);
impl(str, ToPath(to_path : (fn(self : &Self) -> Path)(Path.new(self))));
impl(String, ToPath(to_path : (fn(self : &Self) -> Path)(Path.new(self.as_str()))));
impl(Path, ToPath(to_path : (fn(self : &Self) -> Path)(self.clone())));
export(ToPath);
```

(That text checks in `std-proto2/path.yo`, runs clean under ASan in probe `t1`, and passes the seed's `yo fmt --check`.)

A path parameter is `generic(P : ?Sized), path : &P, where(P <: ToPath)`, the form §3.3 already adopted. **Every
generic function is a one-expression facade over a non-generic worker that takes the owned `Path`:**

```yo ignore
read_to_string :: (fn(generic(P : ?Sized), path : &P, io : Io, where(P <: ToPath)) -> Impl(Future(Result(String, IoError))))(
  _read_to_string(path.to_path(), io)
);
_read_to_string :: (fn(path_owned : Path, io : Io) -> Impl(Future(Result(String, IoError))))({
  io.async(e => { … }) // today's body without its first line, `path_owned := path.clone();`
});
rename :: (fn(generic(P : ?Sized, Q : ?Sized), from : &P, to : &Q, io : Io, where(P <: ToPath, Q <: ToPath)) -> Impl(Future(Result(unit, IoError))))(
  _rename(from.to_path(), to.to_path(), io)
);
```

Which std signatures take what:

| Where | Signature after the lane |
| --- | --- |
| `Path.new` | `(fn(path_str : &str) -> Self)`: text, §3.3's rule. Not generic |
| `Path.join`, `Path.push` | `other : &P, where(P <: ToPath)` (was `Display`); the body is `self._join_path(other.to_path())` |
| `Path.with_extension`, `with_file_name`, `split_paths` | `&str`: text, not a path |
| `Path.starts_with`, `ends_with`, `strip_prefix`, `relative_to` | unchanged, `&Self`: they only read the other path (§3, "comparisons") |
| `std/fs`: the 34 public functions that take `&Path` today (`File.open`, `open_with`, `open_opts`, `open_opts_with`, `read_to_string`, `read`, `write_string`, `write`, `append_file`, `exists`, `try_exists`, `set_permissions`, `copy`, `is_file`, `is_dir`, `canonicalize`, `create_dir`, `create_dir_all`, `remove_dir`, `remove_file`, `rename`, `hard_link`, `symlink`, `read_link`, `file_type`, `read_dir`, `metadata`, `symlink_metadata`, `TempDir.new_in`, `TempFile.new_in`, `walk`, `walk_with`, `remove_dir_all`, `watch`) | facade `path : &P, where(P <: ToPath)` over a private worker taking `Path`; the four two-path functions take `P` and `Q`. Results stay owned `Path` |
| `fs.write_string`, `append_file` (the data), `fs.glob` (the pattern) | `&str` |
| `std/glob`: `glob_match`, `Glob.new`, `Glob.matches` | `&str`: a glob matches text |
| the 25 `_str` and 11 `_cstr` twins (36 on this tip; the plan's "32" is older) | deleted. A C string is `Path.from_cstr(c)` at the call |
| the same rule outside the group: `env.set_current_dir`, `UnixListener.bind`, `UnixStream.connect` (`&Path` today), `Command.current_dir` (`&str` today) | `&P, where(P <: ToPath)`; every existing call still compiles. In this PR or a rider |

**Confidence: 85%** for the method (name, receiver, result) and the facade rule; **70%** for naming the trait `ToPath`
and not `AsPath` (§2.3). If the coordinator keeps the adopted name, nothing else here changes: the method is still
`to_path`.

## 2. Reasons

### 2.1 Every consumer needs an owned `Path`, so an owned result costs nothing

- Every fs function that does the work itself begins by copying the path out of the borrow, because the path must
  outlive the call inside the future: `path_owned := path.clone();` (31 lines in `std/fs`), or `path.to_string()` in
  three (`File.open_with`, `open_opts_with`, `walk_with`). `to_path()` on a `Path` is that same clone, moved into the
  facade. On text it is the parse the caller writes today as `Path.new(...)`.
- `join` and `push` own the other path's segments in their result. Today they render the argument and parse it again
  (`Path.new(other.to_string())`), for a `Path` argument too.
- Measured against today's dominant tree spelling, `exists(Path.new(dir.clone()), e)` (a `String` clone, a parse, a
  `Path` clone inside): `exists(&dir, e)` is one parse. A `&Path` argument costs what it costs today, except in the
  three functions that render without cloning, which gain one `Path` clone beside an `openat` or a directory walk.

### 2.2 The facade is what keeps the gate honest

The seed checks an uninstantiated generic body only in part. `yo check` on a file that defines but never calls the
function (probes `g1*`, `g2*`, `u_lib_bad`):

| Wrong body | Reported without an instantiation? |
| --- | --- |
| an unbound worker name | yes, E0401 |
| a missing argument | yes, E0603 |
| `&P` passed where the worker takes `Path` | no |
| a declared `Impl(Future(usize))` over a worker that returns `Impl(Future(bool))` | no (a plain `-> usize` over `path.to_path()` is reported, E0601) |
| a misspelled bound method (`path.to_pth()`), or `to_string` on a `P` bounded only by the path trait | no |
| an error inside an `io.async` body (an extern call without `unsafe(...)`) | no; it is reported at the first call, "in `first_byte` with P = str, instantiated here" |

So moving today's bodies (10 to 80 lines of raw-pointer async code each) under `generic(P)` would re-create exactly
what rejected `AsRef(str)`. With the facade, the deferred text is one expression per function, and the worker is an
ordinary body every gate evaluates. The lane adds `tests/fs/to-path.test.yo`, which calls every facade once with a
literal and three of them at all of `str`, `String` and `Path` (the "probe test file per std family" option of
`issues/questions/2026-11-17-…-escape-every-std-gate.md`). The facade also keeps a `&str` out of `io.async` captures,
which the seed lowers to invalid C (`issues/fixed/2026-12-07-an-io-async-body-that-captures-a-str-reference-emits-invalid-c.md`).
Under GENERIC_CONTRACT_MODEL the body is already clean: its one use of `P` is the bound's method.

No non-generic form keeps the literal call: `path : &Impl(ToPath)` rejects a `str` (E0602, probe `i1`);
`path : &Dyn(ToPath)` needs `dyn(&x)` at every call (E0601, probe `i2`); an enum parameter needs a constructor.

### 2.3 The name

`as_` is a free view everywhere in Yo's std (`as_str`, `as_bytes`, `as_slice`, `as_ref`, `as_mut`); `to_` allocates;
`yo-design` says "with Rust's discipline". The conversion allocates, so the method is `to_path`, which is also Rust's
own name for it (`Path::to_path_buf`, with Yo's `Path` being Rust's `PathBuf`). Every conversion trait in Yo and in
Rust is named for its method (`FromStr`/`from_str`, `IntoIterator`/`into_iter`, `ToString`, `ToOwned`), and Rust's
bound for "anything that names an address", whose conversion is not free either, is `ToSocketAddrs`. §3.3's own
argument against `AsRef(Path)` ("it cannot be the free view") is an argument against `As` altogether. `AsPath` appears
only in plan and issue text (no `src/`, `std/`, `pack/` or `docs/` line), so the rename is four plan edits (§6), and
`AsPath` stays free for a real view if Yo ever has an unsized path.

### 2.4 Call sites and LLM authorship

Verified on `std-proto` (probe `r1`: check, run, and ASan with `--allocator system`, all clean):
`exists("/tmp/x", io)`, `exists(s.as_str(), io)`, `exists(&s, io)`, `exists(&p, io)`, a `String` or `Path` temporary,
a forwarded `&str`/`&String`/`&Path` parameter, `File.open("/tmp/x", .Read, io)`, `rename(&p, "/tmp/y", io)`,
`dir.join("a").join(&name).join(Path.new(…))`, and a user's own `where(P <: ToPath)` function. `yo check` on the
whole of `std-proto` passes 197/197: **every existing call, which passes `&path` or a `Path.new(...)` temporary,
compiles unchanged.** A bare named `p` is E0914 with "lend `p` with `&p`", as today; a non-path is E0602 naming the
trait.

What the pack teaches is one line: *lend whatever names the path* — `fs.read_to_string("a.toml", io)`, `(&name, io)`,
`(&path, io)`; `Path.new("src").join("main.yo")`. That is the line a Rust-trained model writes first.

## 3. Options rejected

- **(a) `as_path(self : &Self) -> &Path`.** `str` cannot implement it: a `&Path` to a `Path` built in the method is
  E0912 (probe `a1`), and there is no unsized path to view. A trait only `Path` implements deletes no twin.
- **(c) A borrowed-or-owned result.** It is expressible: `enum(Borrowed(p : &Path), Owned(p : Path))` returned from
  `self : &Self` checks and runs on the seed (probe `c1`). It is rejected on weight. fs and `join`/`push` take the
  owned arm anyway; only the four comparisons would use the borrowed one. The cost is a public enum with a reference
  payload and two arms in every user's path-generic function.
- **(d) No trait; `&Path` everywhere, callers write `Path.new(s)`.** Zero generic bodies, and it is the tree's habit
  (the 36 twins have 6 calls in the whole tree, all in tests). But then the first line a model writes, `fs.read_to_string("a.toml", io)`,
  is always E0601. §3.3 keeps text non-generic because the literal fits a `&str`; here the literal would never fit.
  The facade buys the Rust shape for about 40 one-expression bodies, not 290 real ones. (d) is the fallback if the
  facades misbehave in the full battery.
- **(e) `&str` only.** `Path` is what `join`, `read_dir`, `canonicalize` and `DirEntry.path()` produce; every such
  call would become `p.to_string().as_str()`.
- **By-value `P <: Into(Path)`.** It consumes a named `String` or `Path` argument; Rust's fs does not.
- **The comparisons as `ToPath`** (`p.starts_with("/usr")`, as Rust). Not in this lane: a `Path` argument would be
  cloned to be compared. Additive later if models trip on it; until then E0601 says `&Path`.
- **A `String`-less trait** (one spelling, `s.as_str()`). `&name` is what Rust code writes, and a `String` temporary
  (a template, a call's result) is the commonest computed path; both need the `String` impl.

## 4. Migration recipe

One PR, v0.2.87. **No seed split, no Generation A/B, no compiler builtin, no new `yo fix` repair.** The seed's
synthesized test batch names `std/env` only (checked in v0.2.85's and develop's `src/main.yo`), and nothing in `src/`
writes `Path.new` or an fs call into generated source.

1. `std/path.yo`: the trait and impls of §1; `Path.new(&str)`; `join`/`push`; `with_*`; `split_paths`.
2. `std/fs/*`: split each of the 34 into facade and worker (std's own bodies that already own a `Path` call the
   worker); delete the 36 twins and their names from the four export lists and `std/fs/index.yo`.
3. `std/glob`, `fs.glob`: `&str`. The four functions outside the group (§1's last row).
4. Call sites of `Path.new`: 1,166 calls on 1,063 lines of `src/`, `std/` and `tests/` on this tip (lines: 366
   `src` / 78 std / 265 `tests/internal` / 354 `tests`), classified by `v102-probes/census.py`. Textual first, then
   `check` rounds:

   | Argument today | Calls | Becomes |
   | --- | --- | --- |
   | `place.clone()` | 467 | `place.as_str()` |
   | `` `lit` `` with no `${` | 188 | `"lit"`. Required, not style: the seed's `yo test` batch prints a template as a `String` (`issues/2026-12-07-a-template-literal-that-fits-a-str-parameter-…`) |
   | `&place` | 161 | `place.as_str()`: S-0's E0601 repair, which `yo fix` applies |
   | `String.from("lit")`, `String.new()` | 73 | `"lit"`, `""` |
   | `String.from(expr)` | 42 | `expr` when it is a `str`, else `expr.as_str()` |
   | a bare name | 23 | `name.as_str()` for a `String`; unchanged for a `&str` |
   | a template with `${`, a call's result, `x.to_string()` | 206 | `e.as_str()`; or, where `Path.new(e)` is itself the argument of a `ToPath` slot, drop the wrapper and pass `e` |
   | a literal | 6 | unchanged |

   The rewrite stays minimal: `Path.new(x.as_str())` everywhere is valid. Dropping `Path.new` wrappers at `ToPath`
   slots across `src/` is cosmetic (the parse happens either way) and is not part of the PR.
5. The 6 twin calls (`tests/process/command.test.yo` 2, `tests/fs/file.test.yo` 3, `tests/fs/walker.test.yo` 1);
   `join`/`push` callers that passed a non-path `Display` value, if `check` finds any.
6. `src/diagnostics.yo`, `rust_std_name_hint`: a row for `AsRef` ("for a path parameter: `ToPath` from `std/path`,
   `generic(P : ?Sized), path : &P, where(P <: ToPath)`; `path.to_path()` is the owned `Path`"). This is the only
   `src/` logic change.
7. The pack, `yo-design`'s class-D row, both `docs/` languages, `std/fs/file.yo`'s module example, the plan (§6).
8. Gates: `check ./src`, `check ./std`, `yo build --std-path ./std` and `yo compile src/main.yo --skip-c-compiler`
   (async bodies moved); `tests/path.test.yo`, the seven `tests/fs/*.test.yo`, the new `to-path` test,
   `tests/process/command.test.yo`, `tests/glob/glob.test.yo`; `scripts/cli-diff-test.sh` and `check-embedded-yo.sh` (programs in
   string literals and fixtures call `Path.new`).

## 5. Found while probing (not filed: this advisor does not edit the repository)

- **A `&str`-annotated local at a `?Sized` generic `&P` slot emits invalid C** (S2 by the README's scale; v0.2.85
  seed; not tried on a develop-built binary). `(rs : &str) = s.as_str(); show(rs)` with
  `show :: (fn(generic(P : ?Sized), v : &P, where(P <: Display)) -> String)`: "operand of type '__yo_str' where
  arithmetic or pointer type is required". The unannotated `rs := s.as_str()` and a forwarded `&str` parameter are
  fine. Probes `p6` (fails), `p7`, `p5` (pass). It is not this trait's: `Path.join` and `HashMap.get` have the slot
  today. The lane should file it and avoid the annotated form in the sweep.
- **`exists(...)` inside `assert(...)` in an ordinary function is read as the quantifier** ("quantifier binder must be
  (name : Type)", or E0610 behind a `!`), on develop's std too; binding the result first works (probes `x1`, `x2`).
  `tests/internal/fetch.test.yo:482` has the same shape inside a `test(...)` and passes. `assert(io.await(exists("a", io)), …)`
  is a line a model will write once fs takes literals; to triage as a bug or a documented limit.

## 6. Text to paste

**§5.1, the fs/path row.** Replace the Release cell's clause "v0.2.87; `AsPath`'s method is an open choice, decided
before its PR" with:

> v0.2.87; decided (VERDICTS-102): the trait is `ToPath`, `to_path : (fn(self : &Self) -> Path)`, on `str`, `String` and `Path`; each of the 34 public `&Path` functions of `std/fs` is a one-expression generic facade over a non-generic worker that takes the owned `Path`; `Path.new(s : &str)`; existing `&path` and `Path.new(...)` arguments compile unchanged; no seed split and no new `yo fix` repair

In the same row: the group label `fs/path (`AsPath`)` becomes `fs/path (`ToPath`)`; "the 32 `_str`/`_cstr` twins
deleted; `Path.join`/`push` lose `where(P <: Display)`" becomes "the 36 `_str`/`_cstr` twins deleted (25 + 11);
`Path.join`/`push` take `where(P <: ToPath)`".

**§3.3, last bullet.** Replace from "and **`AsPath`** for `fs`:" to the end of the bullet with:

> and **`ToPath`** for path parameters (VERDICTS-102): `generic(P : ?Sized), path : &P, where(P <: ToPath)`, with `ToPath :: trait(to_path : (fn(self : &Self) -> Path))` implemented by `str`, `String` and `Path`. `Path` is a parsed struct (`_prefix`, `_segments`), so no `&Path` can be lent from a `&str` (E0912) and the conversion allocates: the method is `to_path` (Rust's `to_path_buf`) and the trait is named for it, as `ToString` and `ToSocketAddrs` are; this plan's first name, `AsPath`, would promise `AsRef`'s free view. The owned result costs nothing: an fs function owns the path across its future (today's `path.clone()`) and `join`/`push` own its segments. A generic path function is a one-expression facade over a non-generic worker that takes the `Path` (`read_to_string(path, io)` is `_read_to_string(path.to_path(), io)`), so the only body no std gate evaluates before an instantiation is that expression, and `tests/fs/to-path.test.yo` instantiates each. It deletes the 36 `_str`/`_cstr` twins in `std/fs` (`open_str`, `read_to_string_str`, `exists_str`, …) and the `where(P <: Display)` parameters that stand in for it today (`Path.join`, `Path.push`), which accept any printable value. The comparisons (`starts_with`, `ends_with`, `strip_prefix`, `relative_to`) keep `&Path`: they only read, and a conversion would clone a `Path` argument to compare it.

**§4, the class-D row.** Replace with:

> | `Path` (one owned, parsed type); a path parameter is `&P` with `P <: ToPath` (`to_path() -> Path`) | `Path`/`PathBuf`/`AsRef<Path>` | No unsized path view, so the conversion allocates and is named `to_`; `Path` is what Rust calls `PathBuf` |

**§5, the P-2 row:** "`Borrow`, `AsPath`" becomes "`Borrow`, `ToPath`".
