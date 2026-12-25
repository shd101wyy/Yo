# A loop over a list that pushes a field of each item is accepted when the function's origin parameter is named `p` and refused under any other name

**Severity:** S2 — a right program is refused with E0923, and renaming its origin parameter to `p` makes the same program compile; the verdict follows a name.

- Filed: 2026-12-25. Found by the solve lane of the loans pass while tracing why the pass refused
  `tests/origins/facts/review/r01-loop-field-text.yo` on the combined tree `9122147601`.
- A regression on develop: a build of `8bb4715883` accepts both spellings, a build of the tree at `996e1a06e8`
  (`wip/ir-families-16`, `190ae2d3e4`) refuses the second.

## Reproducer

`tests/origins/facts/review/r01-loop-field-text-renamed.yo`; `r01-loop-field-text.yo` beside it is the same program
with `p` for `q`, and is accepted.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
Tok :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(text : &(str, p), kind : i32));
names :: (fn(generic(q : Origin), ts : &ArrayList(Tok(q))) -> ArrayList(&(str, q)))({
  mut(out) := ArrayList(&str).new();
  for(ts, t => {
    out.push(t.text);
  });
  out
});
main :: (fn() -> unit)({
  a := String.from("alpha beta gamma");
  mut(ts) := ArrayList(Tok(a)).new();
  ts.push(Tok(a)(text : a.as_str(), kind : i32(1)));
  m := names(&ts);
  println(m(usize(0)));
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `ts`: the result is declared `ArrayList(&str)`, whose origin does not name `ts`, and a result points only into the places its origin lists.
   --> tmp/dd/min-q.yo:10:3
   |
10 |   out
   |   ^^^
help: build the result over a place the declared origin names, or name `ts` in the result's origin
```

`out` holds `t.text`, a `&(str, q)`: it points into what `q` names and not into the list `ts`. The program is
right, and so is its twin.

## Cause

Not traced to a line of the tree checker. What is seen:

- The verdict depends on the NAME alone. `std/collections/array-list.yo` declares the iterator as
  `ArrayListIter :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(_list : &(ArrayList(T), p), …))`.
  The hidden iterator of the `for` has the type `ArrayListIter(Tok(origin(_)), origin(p))` in the lowered body of
  `names` (a dump of the combined tree): its origin argument is printed as `p`, the binder of the DECLARATION, and
  not as the origin of the `&ts` that `into_iter` took.
- So a rule that reads an origin argument of a type by its name finds the function's own `p` when the function has
  one, and takes the item `t` for a value over `p`: accepted. Under `q` the name finds nothing, the iterator is
  taken to hold `ts` and no more, and what the loop pushes into `out` is a value "holding `ts`".
- The loans pass had the mirror of it on the same tree: with `p` its row `position 1 = 'p` on the iterator's local
  made `'ts.0 -> 'p` an N1, and with `q` it accepts `names` (relate's owner has it).

## Fix

The origin argument that a call's result type takes from a parameter of the callee (`-> ArrayListIter(T, self)`)
is the argument's origin at the call, and no binder name of the callee's or of the struct's declaration survives
into a caller's type. In the loans pass that is relate's reading of the local's type. The tree checker gets its
rule from the pass at B4 (LOAN_FACTS_PASS §8); until then `r01-loop-field-text-renamed` has a `precision` row in
`tests/origins/facts/DISAGREEMENTS.tsv`.

## Test

`tests/origins/facts/review/r01-loop-field-text-renamed.yo` (`// expect: accept`), a unit of
`scripts/yir-facts-gate.sh --only review`: it fails the gate while either side refuses it.
