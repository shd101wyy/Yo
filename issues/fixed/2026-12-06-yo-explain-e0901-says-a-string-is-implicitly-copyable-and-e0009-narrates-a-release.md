# `yo explain E0901` says a plain parameter shares a `String`, and `yo explain E0009` names the release that dropped a form

**Severity:** S3: the offline explanation an agent reads to repair a diagnostic describes a copy rule the compiler no longer has. No program is miscompiled.

- Filed: 2026-12-06 by lane `docs-sweep-1205` (the user-docs sweep), which leaves `src/` untouched.
- Status: fixed (v0.3.0).
- Reproduces with a develop-built binary at `271e3ef99` (E-3d lane, v0.2.83 tree).

## Reproducer

```bash
yo explain E0901 | grep -n "implicitly copyable"
yo explain E0009 | grep -n "v0.2.79"
```

E0901's first paragraph (en-US, and the same sentence in zh-CN) says:

> (A `sink(x)` parameter always moves, even a still implicitly copyable value such as a `String` that a plain parameter shares.)

E0009's paragraph says:

> The mode words `imm(x)`, `mut(x)` and the older `inout(x)` were deleted, as was `own(x)`, now `sink(x)`. The `ref(...)` and `atomic(...)` declaration forms went with the v0.2.79 parser drop: …

## What the compiler does

A `String` is move-only, and a plain by-value parameter moves it. `tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
take :: (fn(s : String) -> usize)(s.len());
main :: (fn() -> unit)({
  s := String.from("ab");
  _a := take(s);
  _b := take(s);
});
export(main);
```

```text
error[E0901]: use of moved value: `s`
  --> tmp/fixme.yo:6:14
  |
6 |   _b := take(s);
  |              ^
help: `s` is move-only (`String` holds a move-only value in its field `_bytes` (`ArrayList(u8)`): `ArrayList(u8)` implements Drop): move it (`sink(s)`), lend it to a `&mut T` parameter, or share it: ...
```

For a non-`Copy` type, `sink(x) : T` and `x : T` both move. A `Copy` argument to a `sink` parameter is copied: the program above with `sink(x) : i32` and two calls passes `yo check`.

## Root cause

`src/diagnostics-registry.yo` (the E0901 entry, around line 530, en and zh) kept the parenthesis from before VERDICTS-70 removed implicit sharing. E0009's text names a release (`v0.2.79`). `yo explain` text describes only the current language, per `.github/instructions/documentation.instructions.md`.

## Fix

E0901 lost the parenthesis in an earlier change. E0009 lists what is not a spelling of Yo and what to write, with no release and no
"deleted". The other entries that told what a release had changed (E0401, E0613, E0614, E0621, E0634, E0913, E0915, E0917, E0920,
E0948) say the rule alone.

`tests/internal/diagnostics-registry.test.yo` ("no registry entry tells the history of its rule") reads every text of every entry,
and the cli-case `deleted-borrow-mode-words-are-e0009` prints E0009.
