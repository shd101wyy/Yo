# A reference returned from nine nested borrowed matches is E0912

**Severity:** S3 — a sound program is rejected. A reference out of a parameter's place, returned from the ninth or a deeper nested borrowed `match`, is E0912; at eight levels it is accepted.

**Found:** 2026-12-23, by lane `v92-binding-ranges`, while sweeping for fixed depths after `issues/fixed/2026-12-22-the-origin-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.md`.

## Reproducer

`L0 :: enum(No, Yes(v : ArrayList(i32)));`, `L1 :: enum(No, Yes(v : L0));` … `L8 :: enum(No, Yes(v : L7));`, then:

```yo ignore
get :: (fn(o : &L8) -> Option(&(i32, o)))({
  match(o, .Yes(v0) => match(v0, .Yes(v1) => /* … */ match(v7, .Yes(v8) => return(Option(&i32).Some(v8.index(usize(0)))), .No => return(Option(&i32).None)) /* … */, .No => return(Option(&i32).None)), .No => return(Option(&i32).None));
});
```

The same program at 12 levels says:

```text
error[E0912]: Cannot return a value holding `v3`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
```

## Root cause

`_origin_through_match_bindings` (`src/evaluator/utils.yo`) replaces a root that names a binding of a borrowed `match` by the roots of the scrutinee, and stops after 8 steps (`depth < u32(8)`). The root it then keeps is the arm's binding, a local, so the return check rejects. Giving up rejects, so this bound is not a soundness hole: a reference stored into an outer binding from 12 levels down still keeps the scrutinee's owner borrowed (E0911 for a write to it).

## Fix direction

Replace the bound by a list of the declarations already replaced. The bound is what ends the walk today where the name lookup finds a binding of the same name as its own scrutinee (`match(&v, .Some(v) => …)`), so a plain removal is not enough.

## Test

None yet: a row pair in `tests/origins/unsound/` at 9 levels, with a `-pos` twin that is this program.
