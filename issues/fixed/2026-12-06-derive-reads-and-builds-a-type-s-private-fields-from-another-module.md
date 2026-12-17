# `derive` reads and builds a type's private fields from another module

**Severity:** S2: privacy is bypassed. `derive(T, Clone, Eq(T))` written
outside the declaring module of a type with a `_`-private field is accepted,
and the derived impls read (and for `Clone`, construct) the private field,
which written code in the same file is refused with E0405.

Found 2026-12-06 by the RF2_USER_DERIVE feasibility study (`plans/backlog/RF2_USER_DERIVE.md`
§2.4 and §9, probes `priv/main3`, `priv/main2`). The maintainer decided M-h the
same day: a `derive` outside the declaring module of a type with a private
field is E0405, for the builtin traits and for user derivations alike, landing
with REMOVE_MACROS RM-2. Reproduced with the develop-built compiler
`yo-e3d-271e3ef99` and the tree's `std` at `7ec25b60e`.

## Reproducer

`lib/counter.yo`:

```yo
Counter :: struct(name : i32, _count : i32);
make :: (fn(n : i32) -> Counter)(Counter(name : n, _count : i32(41)));
export(Counter, make);
```

`main.yo`, one directory up:

```yo
{ Counter, make } :: import("./lib/counter.yo");
{ println } :: import("std/fmt");

// `Counter` has the private field `_count`, and this file is in another directory.
derive(Counter, Clone, Eq(Counter));

main :: (fn() -> unit)({
  a := make(i32(1));
  b := a.clone();
  println(a == b);
});
export(main);
```

It compiles and prints `true`. Reading the field directly from the same
directory, `println(a._count);`, is refused:

```text
error[E0405]: Field "_count" of Counter is private to its declaring module
  --> tmp/rf2/priv/main2.yo:6:13
  |
6 |   println(a._count);
  |             ^^^^^^
```

## Cause

`derive` checked nothing about the target's fields, and the impl it
generates is not subject to E0405: the field accesses in it carry generated
tokens (`auto-generated://`), and `private_member_blocked` (`src/utils.yo`)
never blocks a compiler-generated access.

## Fix

**Fixed 2026-12-07 by REMOVE_MACROS RM-2** (branch `v0286/rm2`). `derive`
checks the target before any rule or builtin derivation runs
(`_check_derive_field_privacy`, `src/evaluator/builtins/derive.yo`): a struct
field for which `private_member_blocked` holds at the `derive`'s module is
E0405 at the target, naming the field. Tests:
`tests/member-visibility.test.yo` ("a derive of a type with a private field is
E0405 outside its directory") and the cli-case
`a-derive-of-a-type-with-a-private-field-from-another-directory-is-e0405`
(the reproducer, with a sibling module that derives beside the type).

## Fix direction (as filed)

Per M-h: at the `derive` statement, if the target has a private field and the
statement is outside the type's declaring module (and its same-directory
siblings), report E0405 naming the field, before any rule or builtin
derivation runs. It lands with RM-2's builtin `derive` entry point
(`plans/reference/REMOVE_MACROS.md`), so both derivation sources get it. The test
is the reproducer above as a cross-directory test fixture expecting E0405, and
the same `derive` inside `lib/` compiling.
