# Two `struct` or `newtype` declarations with one name and one shape, in two modules, are one type to `yo check`

**Severity:** S2 — an invalid program is accepted: a value of one module's type is passed where another module's type of the same name and shape is expected, which lets a module build another module's opaque `newtype` (a `_` field is not private across the two declarations) and break its invariant. The `struct` case then fails in the C compiler; the `newtype` case compiles and runs.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §5.4 and §9, F1, UN2; probes in `~/Workspace/Yo-wt/v0273/fable/probes-2026-12-16/fable-unison/`). All of the probes below were re-run on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`, 2026-12-17.
- Status: fixed 2026-12-17 (branch `v0291/nominal`).
- Related, not a duplicate: `issues/fixed/struct-compatibility-accepts-a-name-match-or-an-anonymous-wildcard.md` fixed the bare name match and the anonymous wildcard (two modules' `P` with different fields); the same-name, same-shape case is the one it left to the structural comparison.
- `Type.eq` answers "different" for the pair (probe `p3h`), and an `enum` pair is rejected (probe `p3i`), so the language already has an identity for these types; the flow relation does not use it.

## Reproducers

Probe `p3` (a `struct`). `v1/email.yo`:

```yo
{ String } :: import("std/string");
Email :: struct(addr : String);
export(Email);
```

`v2/email.yo`:

```yo
{ String } :: import("std/string");
Email :: struct(addr : String);
send :: (fn(e : &Email) -> usize)(e.addr.len());
export(Email, send);
```

`main.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
v1 :: import("./v1/email.yo");
v2 :: import("./v2/email.yo");

main :: (fn() -> unit)({
  e := v1.Email(addr : String.from("a@b.c"));
  println(v2.send(&e));
});
export(main);
```

`yo check main.yo --std-path ./std` passes (rc 0). `yo compile main.yo --std-path ./std -o p3` fails in the C compiler:

```text
p3.c:2458:84: error: passing '__yo_t_632021194754388830' (aka 'struct __yo_t_632021194754388830_struct') to parameter of incompatible type '__yo_t_14769282133422886639' (aka 'struct __yo_t_14769282133422886639_struct')
yo: error: compile: C compiler failed (exit 1) on p3.c
```

Probes `p3b` (the second declaration one line lower) and `p3c` (the files named `email-a.yo` and `email-b.yo`) are the same program and give the same two results, so neither the declaration position nor the file name matters.

Probe `p3j` (a `newtype`). `v1/id.yo` is `UserId :: newtype(v : u64); export(UserId);`; `v2/id.yo` is `UserId :: newtype(v : u64); raw :: (fn(id : UserId) -> u64)(id.v); export(UserId, raw);`; `main.yo` passes `v1.UserId(v : u64(7))` to `v2.raw`. `yo check` passes, `yo compile` succeeds, and the program prints `7` (run rc 0).

Probe `p3k` (forging an opaque `newtype`, the soundness case). `real/token.yo`:

```yo
/// A token that `issue` has checked: its value is never zero. The field is private.
Token :: newtype(_v : u64);
issue :: (fn(v : u64) -> Option(Token))(cond((v != u64(0)) => .Some(Token(_v : v)), true => .None));
spend :: (fn(t : Token) -> u64)(u64(100) / t._v);
export(Token, issue, spend);
```

`forge/token.yo`:

```yo
Token :: newtype(_v : u64);
forge :: (fn(v : u64) -> Token)(Token(_v : v));
export(Token, forge);
```

`main.yo`:

```yo
{ println } :: import("std/fmt");
real :: import("./real/token.yo");
{ forge } :: import("./forge/token.yo");

main :: (fn() -> unit)({
  // `real.Token` is built only by `real.issue`, which refuses zero.
  println(real.spend(forge(u64(0))));
});
export(main);
```

`yo check` passes, `yo compile` succeeds, and the program traps inside the module that owns the invariant:

```text
integer division or remainder by zero (at file:///…/p3k/real/token.yo:4:42)
run rc=134
```

Probe `p3g` is the same forge with a `struct` (`Email :: struct(_addr : String)` in `real/email.yo`, a `forge` in `forge/email.yo`, and `real.deliver(forge(String.from("no-at-sign")))`): `yo check` passes and the C compiler rejects it with the same `passing '__yo_t_…'` error as `p3`.

## Controls (these are rejected, correctly)

- `p3d`: the second `Email` has an extra field `verified : bool`. E0601 "These are two different types with the same name: the expected one is declared in …/v2/email.yo, the given one in …/v1/email.yo."
- `p3e`: the second type is named `Mail`. E0601 `Expected: "Mail"`, `Given: "Email"`.
- `p3f`: `Meters` and `Feet` in one file. E0601.
- `p3i`: two `enum Kind` declarations with one shape. E0601 with the same "two different types with the same name" text.
- `p3h`: `comptime_assert(Type.eq(v1.Email, v2.Email), …)` fails: `Type.eq` says the two are different types.

## Root cause

Read from the source, not instrumented. The struct arm of `src/types/compatibility.yo` (the lenient flow comparison; lines 961 to 988 hold the arms in question) ends, for two different declarations with equal names, in a structural comparison: equal kind flags (`ref`, atomic, `newtype`) and equal field labels with flow-compatible field types make the pair one type (the final `true => { … }` arm, which compares labels and field types and returns `ok_ne`). Two declarations in different modules are different ids, but nothing in that path consults the declaration's identity once the shapes agree. The enum arm has no such fallthrough, hence the controls. The fix of the issue named above made the shape part of the comparison; it did not make the declaration part of it.

## Fix direction

Compare a non-generic nominal `struct` or `newtype` by declaration identity (`TYPE_IDENTITY.md`'s rule, which `Type.eq` already follows), keeping the structural fallthrough only for the cases that still need it (a def-time placeholder carrying a `SomeT`, an anonymous record). The study notes that a census of what the lenient arm accepts in `src/` and `std/` was not run; run it before tightening (the arm is in the compiler's own type-checking path, so a stricter rule is checked by `yo check ./src` and `yo check ./std`).

## Test

Lands with the fix: `tests/` rows (a multi-file fixture, as the existing cross-module tests use) for `p3`, `p3j` and `p3k` expecting E0601 at `yo check`; a `tests/cli-cases/` case for the `p3k` program with an E0601 golden; and a check that `p3d`, `p3e` and `p3i` still give their current errors.

## Fix

The lenient (flow and invariant) struct arm of `src/types/compatibility.yo` now rejects two different
module-level declarations that `::` bindings both named, right after its id-equality accept and before
the structural tail: `_named_struct_decls_differ` is the identity rule's `_struct_decls_differ` (two
different `struct_decl_` ids, no type arguments, no constructor id) with both sides named. Requiring
both names keeps the one cross-declaration coercion flow has, an anonymous record into a named struct
of its shape (`plans/reference/TYPE_IDENTITY.md`, "Flow"); generic instances (type arguments or a
constructor id) and CTFE-minted ids keep the rules they had. The same declaration reached through a
re-export or another spelling of its path is one id, so it still flows. Every probe above (`p3`–`p3c`,
`p3g`, `p3j`, `p3k`) is now E0601 at `yo check` with the "two different types with the same name" text,
and the controls keep their errors.

Census before tightening (a stage 1 of the fix logging each new rejection, `check ./src`,
`check ./std` and `check ./tests --exclude tests/internal --exclude tests/cli-cases`): no rejection in
`src/` or `std/`; in `tests/` only pairs that were already errors (`tests/basic.test.yo`'s `Point1`/`Point2`,
`tests/type-soundness.test.yo`'s two `P` fixtures) and the new regression rows. No legitimate flow
relied on the structural match of two named declarations.

`plans/reference/TYPE_IDENTITY.md`'s "What flow no longer accepts" lists the rule.

Tests: `tests/type-soundness.test.yo` ("two named declarations of one name and shape are two types",
with fixtures `tests/fixtures/nominal-a.yo` and `nominal-b.yo`; the canary "one declaration through two
import paths is one type", through `tests/fixtures/nominal-reexport.yo` and a `./fixtures/../fixtures/`
path), and the cli case `tests/cli-cases/a-same-named-same-shaped-newtype-from-another-module-is-e0601`
(the `p3k` program, E0601 golden).
