# In an `AllowUnsafe` file, a reborrow of a reference binding registers no borrow: safe code reads a dropped value

**Severity:** S1 — memory safety: in a module with `pragma(Pragma.AllowUnsafe)` (and in every std module, which
is privileged), safe code reads a value after a write through the reference it was reborrowed from dropped it.
No `unsafe` block is involved: the pragma alone turns the check off.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` while probing rule P of `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`
  (the probes' store needs the pragma, and `r := &a.*` there registered nothing).
- Status: open. Present on develop `425e1e8ea3` and `5332db3a3a`; not part of the A4-lend fix.

## Reproducer

`issues/repros/2026-12-21-in-an-allow-unsafe-file-a-reborrow-of-a-reference-binding-registers-no-borrow.yo`:

```yo ignore
pragma(Pragma.AllowUnsafe);
mut(x) := Option(String).Some(String.from("hello, a string long enough to live on the heap"));
a := &mut x;
r := &a.*;
match(r, .Some(s) => {
  a.* = .None;          // drops the `String` `s` points at
  println(s.as_str());  // prints an empty line
}, .None => ());
```

`yo check` accepts it, and the program prints an empty line instead of the string. The same program without
the pragma is rejected:

```text
error[E0911]: Cannot write `a` here: `s` borrows `a` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `a`, the places
```

## Root cause

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) sets `place_has_deref` for
any `*` hop when the file is privileged (`is_implicitly_unsafe_capable_file`), and a place with a deref
registers no local borrow (`lb_place` is `.None`). The exemption exists for the prelude's borrowed `for`,
which binds `x := &mut ptr.*` through a raw pointer guarded by the runtime borrow flag. A reference binding's
own deref (`&a.*` with `a` a reference binding, `d_is_reference_deref` a few lines below) is not a raw pointer:
its place is `a`, which the safe rule tracks. The exemption should cover a `*` hop over a raw pointer only.
