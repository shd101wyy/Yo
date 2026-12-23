# A reference to a holder over `static` accepts a holder of local references

**Severity:** S1: `yo check` accepts a holder of a local's reference where the slot says `&Option(&(T, static))`. The callee may keep the element as a static value, and its next read is a stack-use-after-scope in safe code.

**Found:** 2026-12-23, by lane `array-origins`, while probing the `static` store check. v0.2.91 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

`issues/repros/2026-12-23-a-reference-to-a-holder-over-static-accepts-a-holder-of-local-references.yo`, in short:

```yo ignore
keep :: (fn(s : &Option(&(T, static)), h : &mut Option(&(T, static))) -> unit)({ h.* = s.*; });
// in main, `h : Option(&(T, static))`
{
  xs := T(n : i32(7), m : i32(0));
  (z : Option(&T)) = .Some(&xs);
  keep(&z, &mut h);
};
match(h, .Some(v) => _see(v), .None => ());
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: stack-use-after-scope`.

The same slot by value, `s : Option(&(T, static))`, is E0923, so a caller can take the holder by value until this is fixed.

## What was measured

Each program was checked, and the accepted ones were compiled and run under ASan. Every accepted program has a control over a real static, which runs clean. "v0.2.93" is the build of `v0293/array-origins` at `3dc67ec5bc`.

| Where the value meets the slot                           | v0.2.91                      | v0.2.93                      |
| -------------------------------------------------------- | ---------------------------- | ---------------------------- |
| parameter `&Option(&(T, static))`                        | stack-use-after-scope        | stack-use-after-scope        |
| parameter `&mut Option(&(T, static))`                    | stack-use-after-scope        | stack-use-after-scope        |
| parameter `&ArrayList(&(T, static))`                     | stack-use-after-scope        | stack-use-after-scope        |
| parameter `Option(&Option(&(T, static)))`                | stack-use-after-scope        | stack-use-after-scope        |
| parameter `&Option(&(T, static))`, stored in a global    | not measured                 | stack-use-after-scope        |
| result `-> &Option(&(T, static))` of `o : &Option(&T)`   | not measured                 | stack-use-after-scope        |
| struct field `r : &(Option(&(T, static)), p)`            | not measured                 | stack-use-after-scope        |
| local `(r : &Option(&(T, static))) = &z`, then `h = r.*` | E0923                        | E0923                        |
| parameter `Option(&(T, static))`                         | E0923                        | not measured                 |

## Root cause

`type_spells_checked_static` (`src/types/utils.yo`) decides whether a slot takes only static values. It stops at a reference over any other origin:

```yo ignore
Rc(.Reference(_, _, tcs_o)) => is_static_origin(&tcs_o.*),
```

The comment there gives the reason: a reference over another origin borrows a place, whatever its pointee spells. That is right for the reference itself. What the pointee spells is then compared by no one: `&Option(&T)` and `&Option(&(T, static))` are compatible types, because compatibility ignores origins.

The check cannot simply walk into the pointee. `&S` for a struct `S` with a static field was checked when `S` was built, and `&HashMap(&(str, static), &T)` may hold local references in its values. What decides is the position: the slot spells `static` where the argument's own type does not.

## Fix

`static_part_check` (`src/evaluator/utils.yo`) compares the slot and the value position by position. Where the slot spells `static` below a reference or beside another origin, and the value's type does not, what the value holds must be static. It runs at arguments (against the slots the definition writes), field writes, typed declarations, module-level assignments and results. `static_member_check` does the same for the members of a type that mixes `static` with another origin.

What a lent value holds is read from where it lies: the referents of a local reference, the arguments of a projection call (`s.as_slice()`), the list of an element (`&l(i)`), and the declared type of a parameter, its type variables read as what the instance binds them to. An instance over `static` is its own (`issues/fixed/2026-12-23-a-generic-instance-checked-over-static-serves-a-call-over-a-local-reference.md`), so a body at `T := &(str, static)` may store an `x : &(T, p)` where its slot spells that `static`. A local that is bound to a static reference (`a := g`) and that nothing after the binding can give another referent counts as static, by value too.

Rows: `tests/origins/unsound/static-below-reference-*.yo`, `static-generic-parameter{,-pos}.yo`, `static-part-of-a-parameter{,-pos}.yo`, `static-origin-argument-*.yo`, `static-alone-*.yo`.

Not fixed: a part of a parameter over a type variable (`_take(m.k, h)` for `m : Pair(A, i32)`) is still read as static. That belongs to `VERDICTS-134`.

## Related

`issues/fixed/2026-12-23-a-struct-with-one-static-field-and-one-borrowed-field-accepts-only-static-values.md` is a false rejection in the same check.
