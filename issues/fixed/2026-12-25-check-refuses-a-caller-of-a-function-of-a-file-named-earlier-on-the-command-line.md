# `check` refuses a caller of a function of a file named earlier on the command line

**Severity:** S2 — `yo check lib.yo main.yo`, and so `yo check <dir>`, refuses a valid `main.yo` that `yo check
main.yo` accepts: a call that lends a place under an `Arc` to a `&mut` parameter the callee only reads, and a
thread closure that calls a function of `lib.yo` at all (E0602). No invalid program was accepted: a missing
summary is read as "may write" and as "unknown body".

**Status:** FIXED 2026-12-25 on `v0294/entry-module-summaries`. Regression test: the cli case
`check-an-entry-module-imported-by-a-later-file-keeps-its-summaries` (the accepted programs in both orders, the
refused ones with `lib.yo` first); `check-a-caller-is-refused-for-what-a-function-of-a-later-file-does` holds the
refused ones in the other order, which v0.2.93 already judged right.

**Found:** 2026-12-25 by the `ir-spine` lane: under `check ./std` the YIR builder left five bodies of
`std/fs/file.yo` and `std/fs/dir.yo` unlowered that it lowers when `std/fs/walker.yo` is checked alone.

## Reproducer

```yo
// lib.yo
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");
Counter :: struct(n : i32);
read_n :: (fn(c : &mut Counter) -> i32)(c.n);
g_items := RefCell(ArrayList(i32)).new(ArrayList(i32).new());
fill :: (fn() -> unit)({
  g_items.with_mut(l => l.push(i32(1)));
});
seven :: (fn() -> i32)(i32(7));
export(Counter, read_n, fill, seven);
```

```yo
// reads.yo
{ Counter, read_n } :: import("./lib.yo");
main :: (fn() -> unit)({
  a := Arc.new(Counter(n : i32(4)));
  _n := read_n(&mut a.*);
});
export(main);
```

```yo
// calls.yo
{ Thread } :: import("std/thread");
{ seven } :: import("./lib.yo");
main :: (fn() -> unit)({
  t := Thread(i32).spawn((io : Io) => seven());
  _n := t.join();
});
export(main);
```

With v0.2.93, `yo check reads.yo`, `yo check reads.yo lib.yo`, `yo check calls.yo` and `yo check calls.yo lib.yo`
pass. With `lib.yo` first:

```text
$ yo check lib.yo reads.yo
error: Cannot pass a mut argument rooted in atomic object 'a' (type Arc(Counter)) outside `unsafe(...)`: the callee may write through that mut parameter. […]
  --> reads.yo:5:22
check: 1/2 file(s) passed

$ yo check lib.yo calls.yo
error[E0602]: This closure runs on another thread (it is bound to a Send closure type) but calls 'seven', which has a body that was never evaluated (a forward reference?) — a closure that runs on another thread may only call functions whose bodies are known.
  --> calls.yo:5:36
check: 1/2 file(s) passed
```

A program that must be refused is refused in both orders, but with `lib.yo` first the reason is the unknown body,
not what the callee does: a thread closure calling `fill` gets "has a body that was never evaluated" in place of
"references the module-level global 'g_items' (type RefCell(ArrayList(i32))), which is not Sync".

## Root cause

`check` gives each module its own ExprInfo table and drops it when the module is done. Before the table goes,
`_summarize_module_bodies` (src/module-manager.yo) summarizes the module's function bodies: the parameter mutation
mask (`function_param_mutation_mask`) and the reach of module-level values that are not `Sync`
(`function_reaches_non_send_global`), which later modules read by function id.

The functions it offers are the impl members the module registered, the specializations it minted, and its
definitions, which it takes from the module's finished walk: `finished_walk_for(abs)`, with `abs` the `file://`
key. A demand-loaded module's walk is kept under that key. An entry module's walk is kept under the path as typed
on the command line, because `begin_module_walk` takes the key from the first statement's token. So for an entry
the lookup found no walk and no definition was summarized (`YO_DEBUG_BODY_SUMMARY=1` shows the entry `lib.yo` with
its impl members and specializations only).

Nothing reads an entry's summaries while it is the only file. In a `check` of several files the entry is put into
the module cache, a later file imports it from there without evaluating it again, and each question about one of
its definitions finds neither a memo nor a body in the asking module's table. Both analyses answer that case
conservatively: the mask is `all`, the reach is "a body that was never evaluated".

## Fix

`module_walk_key` (src/evaluator/context.yo) is the one place that says under which key a module's walk is kept.
`begin_module_walk` takes its key from it, and the three callers that summarize a module (a demand load, the
entry, the prelude) ask it for the key of the statements they evaluated instead of spelling one.

The table of finished walks keeps its keys as they are. Keying it by the canonical path would also make the
lookups by import-graph key hit for an entry module (`_reader_rebindable` in the invalidator reads an importer
that way and today finds no walk for an entry), which changes what `--watch` and the LSP re-evaluate; that is
not part of this fix.
