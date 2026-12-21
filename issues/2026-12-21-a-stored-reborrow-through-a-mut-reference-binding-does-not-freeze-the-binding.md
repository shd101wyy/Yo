# A stored reborrow through a `&mut` reference binding does not freeze the binding: a use-after-free

**Severity:** S1 — memory safety: safe code reads freed memory. A holder joined from a `&mut` reference
binding (`last = .Some(a.as_str())`, `last = .Some(&a.*)`) does not keep the binding frozen, so a write
through the binding (`a.push_str(…)`) frees what the holder points into while it is live.

- Filed: 2026-12-21, by lane `v91-fix-l-origin`: the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21` §5 probe 2,
  the plain-reference twin of the arena-handle hole
  (`issues/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.md`).
- Status: open. Older than ZIG_STYLE_ALLOCATORS.A4-lend: present on develop `425e1e8ea3` and `5332db3a3a`, and
  in the published v0.2.89 and v0.2.90 (both accept the reproducer).

## Reproducer

`issues/repros/2026-12-21-a-stored-reborrow-through-a-mut-reference-binding-does-not-freeze-the-binding.yo`:

```yo ignore
mut(x) := String.from("hello");
a := &mut x;
mut(last) := Option(&str).None;
last = .Some(a.as_str());
a.push_str("0123456789abcdef");   // reallocates `x`'s buffer while `last` points into it
match(last, .Some(r) => println(r), .None => ());
```

`yo check` accepts it. Compiled with `--sanitize address` (the push repeated 40 times):

```text
==3367782==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff63e0010 at pc 0x5555556774a5 bp 0x7bfff3ffe960 sp 0x7bfff3ffe120
READ of size 5 at 0x7c1ff63e0010 thread T1
```

The same program with `last = .Some(&a.*)` (`Option(&String)`) or `Option(&mut String)` and `&mut a.*` is
accepted, and `a.* = …` or a field write through `a` is observed through `last`. Bound with `:=` instead
(`r := a.as_str()`, `r := &a.*`), or stored in a struct literal bound with `:=`, or captured
(`{ y : &a.* }`), the write is E0911: only the `=` join loses it.

## Root cause

A `=` join grounds a root reached through a reference binding to that binding's own entries
(`_origin_ground_root`, `src/evaluator/utils.yo`): `last`'s flow set holds `a`'s entry, the place `x`. A
write through `a` is an access of the place `a` by name (`local_borrow_place_of` stops at `.*`), not of `x`,
and `a`'s own exclusive loan on `x` is the one the write goes through, so nothing conflicts. A `:=` binding of
the same value keeps a borrow of `a` itself (`bind` registers the root before grounding), which is why it is
rejected.

## Decided fix

The ruling's rule P, applied to every `&mut` reference binding (§5 probe 2): a `&mut` reference binding
whose entries a join or a capture reborrow reads in its place is pinned, from that token to the binding's
scope end, in the stored reborrow's mode. Rows in `tests/unsafe-cell.test.yo`, and the ASan pair in
`tests/origins/unsound/`.
