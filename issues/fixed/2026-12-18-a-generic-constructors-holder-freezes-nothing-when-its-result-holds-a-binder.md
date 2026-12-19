# A generic constructor's holder freezes nothing when its result holds a binder beside the origin

**Severity:** S1 — safe code that the checker accepts is unsound at run time: a holder of a local's
loan is returned from the function that owns the local (ASan: `stack-use-after-scope`), and a holder
of a `&mut` loan leaves its place writable while it lives.

Found 2026-12-18 by lane v91-p4r8 while bisecting
`issues/fixed/2026-12-07-a-consumed-holder-cannot-return-a-reference-with-its-origin.md`. Seen with
the v0.2.90 seed on develop bee4c4dcb.

## Reproducer

`issues/repros/2026-12-18-generic-constructor-holder-freezes-nothing.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
long :: (fn() -> String)(String.from("0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz"));
View :: (fn(comptime(V) : Type, comptime(p) : Origin) -> comptime(Type))(struct(_r : &(V, p)));
impl(generic(V : Type, p : Origin), View(V, p), get : (fn(self : &Self) -> &(V, p))(&self._r.*));
view :: (fn(generic(V : Type), r : &V) -> View(V, r))(View(V, r)(_r : r));
dangle :: (fn(t : &String) -> View(String, t))({
  s := long();
  view(&s)
});
main :: (fn() -> unit)({
  t := long();
  v := dangle(&t);
  println(`OUT: ${v.get().clone()}`);
});
export(main);
```

```
$ yo check issues/repros/2026-12-18-generic-constructor-holder-freezes-nothing.yo
check: issues/repros/2026-12-18-generic-constructor-holder-freezes-nothing.yo — evaluator OK
$ yo compile … --sanitize address && ./a.out
==3039192==ERROR: AddressSanitizer: stack-use-after-scope on address 0x77c9e9fff020
```

The same constructor written without the binder (`view(r : &String) -> View(String, r)`) is rejected:
`error[E0912]: Cannot return a value holding `s`: the origin names a local of this function, and a
result may name only origin parameters or reference-typed parameters' places.` A `&mut` twin
(`mk(m : &mut Sl(V)) -> Ent(V, m)`) accepted `e := mk(&mut s); s.a = i32(2); e.poke();`, which the
non-generic constructor rejects with E0911.

## Root cause

`_origin_carrying_roots_shallow` (`src/evaluator/utils.yo`) finds what a by-value composite call
result holds. It reads each parameter's mode twice: from the result's spelled origin (`View(V, r)`
names `r`: mode 0, the argument's own lent place) and from the generic binders the result holds
(`generic_result_binder_modes`: `V` is a type argument of the result, and `r : &V` reaches it through
its pointee: mode 2, "the pointee's holder, never the argument's own place", O-3). `_with_binder_mode`
let mode 2 win over every mode 0, on the stated assumption that a spelled 0 never co-occurs with mode
2 ("the result then holds its binders only inside references"). It does co-occur when the binder is a
type argument beside the origin. With mode 2 alone the argument `&s` contributed only what `s`
itself holds (nothing), so the holder froze no place: no E0912 at the return, no E0911 at a write.

## Fix (2026-12-18, v0.2.91)

A parameter the result's SPELLED origin names is a root at its own place as well as through its
pointee (`_call_origin_names_own_place`, read for the receiver and for each argument); an elided
result origin keeps mode 2 alone (audit C2's `replace(&mut h, v) -> T` stays unfrozen). Tests:
`tests/origins/impl-origin-result.test.yo` (`gc_dangle` is E0912; `gc_map_read_while_holder_lives`
and `gc_map_read_while_result_lives` are E0911), and `tests/origins/unsound/` with rustc twins:
`generic-ctor-holder-of-a-local-returned` (this reproducer, E0912) and
`generic-ctor-holder-freezes-its-loan` (E0911) with its `-pos` control.
