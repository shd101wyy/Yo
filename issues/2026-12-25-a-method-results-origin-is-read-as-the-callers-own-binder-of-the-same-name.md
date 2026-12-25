# A method result's origin, named by the impl's binder, is read as the caller's own origin parameter of the same name

**Severity:** S1 — `yo check` accepts a safe function that stores a loan of one parameter into a result declared over another origin, when the caller's origin parameter has the name the impl gave its own. The result outlives what it points into: heap-use-after-free under ASan. `p` is the name std's impls and most code use.

**Found:** 2026-12-25, by lane `v94-iterator-origin-binder`, while looking for the accepting direction of
`issues/fixed/2026-12-25-a-loop-over-a-list-is-judged-by-the-name-of-the-functions-origin-parameter.md`. It predates that
regression: v0.2.93 and develop `a8d06cbef0` both accept it.

## Reproducer

`issues/repros/2026-12-25-a-method-results-origin-is-read-as-the-callers-own-binder-of-the-same-name.yo`, in short:

```yo ignore
Src :: (fn(comptime(k) : Origin) -> comptime(Type))(struct(list : &(ArrayList(Own), k), at : usize));
impl(generic(p : Origin), Src(p), view : (fn(self : &Self) -> View(p))(…));

items :: (fn(generic(p : Origin), ts : &ArrayList(Own), other : &(Own, p)) -> ArrayList(&(Own, p)))({
  mut(out) := ArrayList(&(Own)).new();
  out.push(other);
  mut(s) := Src(ts)(list : ts, at : usize(0));
  out.push(s.view().item); // accepted: a loan of `ts`, in a result over `p`
  out
});
```

`main` calls it with a list that ends before the result is read. With `generic(q : Origin)` in `items`, and nothing
else changed, it is refused as it should be:

```text
error[E0923]: Cannot return a value holding `ts`: the result is declared `ArrayList(&Own)`, whose origin does not name `ts`, and a result points only into the places its origin lists.
```

### Every shape probed

Each was checked under `p` (accepted) and under `q` (E0923), and each `p` program was compiled and run under
ASan: heap-use-after-free in all nine.

- a method's result: `s.view().item`, `v := s.view(); v.item`, `s.pair().1` (a tuple), the payload of `s.opt()`;
- an iterator whose `Item` is `View(p)`: `for(s, v => …)`, the payload of `s.next()`;
- through an adapter: `s.enumerate()`, `s.skip(…)`, and std's own `for(ts.iter().enumerate(), e => out.push(e.1))`.

Refused under both names, correctly: `for(ts, t => out.push(t))`, `it.next()` returned whole, `ts.into_iter()` returned
as `ArrayListIter(Own, p)`, and the same loop over a `Deque` and over `HashMap.values()`.

The right programs (a `Src(p)` parameter whose view is returned over `p`, eight shapes) are accepted under both names.

## Root cause

`elide_callee_origin_names` (`src/evaluator/utils.yo`) elides the callee's scope from a call's result type: the names
of its parameters and its own origin binders. It leaves out the binders of the IMPL the method belongs to, so
`s.view()` has the type `View(p)` in the caller. A field read then resolves the field's origin through that type
(`_origin_field_into`, `_origin_bound_names_into`): `p` is bound in the caller, as its own origin parameter, which is
the caller's storage and gives no root. Under any other name `p` is bound to nothing, and the value holds what the
receiver holds.

Through an adapter the same name arrives by another way: an associated type (`Item : &(T, p)`) read out of the impl
registry keeps the origins its impl named (`_find_associated_type_in_impls`, and the registration
`try_match_generic_impl` makes), and becomes the adapter's `A`.

The refusing direction, a caller's LOCAL of that name, is
`issues/2026-11-09-a-callers-local-named-like-an-impls-origin-breaks-the-methods-result.md`.

## Fix direction

Name hygiene, no new rule: a binder that no argument determined never reaches the caller's type under its spelling.
Where the declared result or the impl's associated type names an impl binder, that origin is elided, as the callee's
own are; the origins that came in with a type argument (`T := Tok(p)`) are the caller's and stay.
