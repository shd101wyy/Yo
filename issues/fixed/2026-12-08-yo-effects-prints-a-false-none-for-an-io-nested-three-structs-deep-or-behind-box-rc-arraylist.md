# `yo effects` prints a false `(none)` for an `Io` three structs deep or behind `Box`/`Rc`/`ArrayList`, and lists no method

**Severity:** S2 — `yo effects`, the tool an agent or a sandbox reads to learn what a function can reach, says `(none)` for a function whose parameter holds an `Io`; the answer is wrong in the direction that hides authority.

Filed 2026-12-08 from VERDICTS-101 (`plans/verdicts/VERDICTS-101.md`, "`yo effects`"). Probes: the coordinator's `v101-probes/e1.yo`, `e4.yo` and `e5.yo`. Fixed by LH-5a (`plans/backlog/LEXICAL_HANDLERS.md` §8; #2409): `yo effects` walks a parameter's whole type and lists exported types' methods.

## Reproducer

`tmp/fixme.yo` (from `e4.yo`):

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
C3 :: struct(io : Io);
C2 :: struct(c : C3);
C1 :: struct(c : C2);
C0 :: struct(c : C1);
export(C0, C1, C2, C3);
d1 :: (fn(a : C2) -> unit)(());
d2 :: (fn(a : C1) -> unit)(());
d3 :: (fn(a : C0) -> unit)(());
b1 :: (fn(a : Box(C3)) -> unit)(());
b2 :: (fn(a : ArrayList(Io)) -> unit)(());
b3 :: (fn(a : &Io) -> unit)(());
b5 :: (fn(a : Rc(C3)) -> unit)(());
b8 :: (fn(a : Option(Box(C3))) -> unit)(());
export(d1, d2, d3, b1, b2, b3, b5, b8);
```

`e5.yo` (methods):

```yo ignore
Conn :: struct(fd : i32);
impl(
  Conn,
  ping : (fn(self : &Self, io : Io) -> Result(i32, i32))(.Ok(self.fd)),
  make : (fn(fd : i32) -> Self)(Conn(fd : fd))
);
export(Conn);
```

## Verbatim output

Seed `yo 0.2.85`, `yo effects` on each file (on `e4.yo` the file also carries `b6`, `b7` and `s1`, which are not reproduced above):

```text
e4.yo
  d1: a : C2 [io]
  d2: (none)
  d3: (none)
  b1: (none)
  b2: (none)
  b3: a : Io [io]
  b5: (none)
  b8: (none)
  s1: io : Io [io]

e5.yo
  (no exported functions)
```

Expected: `d2`, `d3`, `b1`, `b2`, `b5`, `b8` each report an `io` entry (the `Io` is reachable by value through the parameter); `e5.yo` lists `Conn.ping: io : Io [io]; -> Result(i32, i32) [fallible]`.

Related, from the same probes (`e1.yo`): `out : &mut H` with `where(H <: Emit)`, `&mut Impl(Emit)`, `&mut Dyn(Emit)`, `f : Impl(Fn(…))` print `(none)`; `c : &mut Ctx` with `Ctx :: struct(io : Io, sink : Box(Dyn(Emit)))` prints `c : Ctx [io]` (the handler missed, the reference dropped from the printed type); `-> Impl(Future(i32))` and `-> Impl(Iterator(Item := i32))` report nothing for the result. Those are the missing `handler`, `suspends` and `lazy` kinds that LH-5a adds; this issue's defect is the wrong `(none)` for a capability that exists.

## Root cause

Read from the source, as VERDICTS-101 records: `_effect_kinds_of_type` in `src/main.yo` (the code behind `run_effects`) stops at depth 2 and walks only the fields of structs and enums. It does not follow `Box`, `Rc`, `Arc`, `Option`, `ArrayList`, a reference or pointer target, or a type argument, and it has no visited set. Methods and trait members are not enumerated: `run_effects` lists only the module's exported top-level functions, so a module that exports a type and its methods prints `(no exported functions)`.

## Test

A cli-case under `tests/cli-cases/` (three are planned for LH-5a) that runs `yo effects` on a file holding the `e4.yo` and `e5.yo` shapes above and records the golden. It fails before the fix (every named function prints `(none)`, and `Conn` is not listed) and passes after it: each prints an `io` entry, and `Conn.ping` and `Conn.make` are listed. A cycle (`Node :: struct(next : Option(Box(Node)), io : Io)`) must terminate, which checks the visited set.
