# A loop over a list that pushes a field of each item is accepted when the function's origin parameter is named `p` and refused under any other name

**Severity:** S2 — a right program is refused with E0923, and renaming its origin parameter to `p` makes the same program compile; the verdict follows a name.

- Filed: 2026-12-25. Found by the solve lane of the loans pass while tracing why the pass refused
  `tests/origins/facts/review/r01-loop-field-text.yo` on the combined tree `9122147601`.
- A regression on develop: a build of `8bb4715883` accepts both spellings, a build of the tree at `996e1a06e8`
  (`wip/ir-families-16`, `190ae2d3e4`) refuses the second.

## Reproducer

The same program with `p` for `q` is accepted.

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

The regression came with #2723 (`dbdf5e259b`): a compiler with it and without #2731, #2732 and #2740 refuses `q`.

Since #2723 the fields of a type a constructor declares spell no call's origins. Each origin of a type argument is a
mark there (`t_origin_of_argument`), and a reader puts the instance's own origin in its place
(`fields_with_instance_origins`, over `origins_in_order`). `origins_in_order` did not look behind a raw pointer, and a
list keeps its elements behind one: `_ptr : Option(*(T))`. So `T` read off a `&ArrayList(Tok(q))` was `Tok(#0.0)`, the
mark itself.

- A mark nobody replaced is an elided origin: the item's text was taken to hold what the list holds, `ts`, and
  returning it was E0923. That is also why `match(ts.get(i), .Some(t) => out.push(t.text))` was refused under every
  name, and why `for(ts.iter().enumerate(), …)` was E0911 inside std.
- Read once more through the iterator's item, `&(T, p)`, the leaked `#0.0` stood for THAT type's first origin, the
  `p` of `ArrayListIter`'s impl. A function whose own parameter is `p` has a binding of that name, so its verdict was
  another one.

## Fix

`origins_in_order` and `with_origins_in_order` (`src/types/definitions.yo`) go through a raw pointer. A constructor
called with such an argument (`Option(*(Tok(q)))`) marks and restamps it as any other (`_origin_type_args`,
`_restamp_instance_origins`), and two spellings of it are compared (`_ctfe_origin_spelling_into`): the memo shares one
type for all of them (`src/evaluator/calls/comptime-fn.yo`). The value of a raw pointer still carries no origin (R0,
`type_carries_origin`).

That an impl's binder can reach a caller's type at all is a bug of its own, in the accepting direction and older than
this one: `issues/fixed/2026-12-25-a-method-results-origin-is-read-as-the-callers-own-binder-of-the-same-name.md`.

## Test

`tests/origins/unsound/element-origin-behind-a-pointer-{loop,loop-same-name,get,enumerate,two-lists}-pos.yo`
(`// expect: accept`); `loop`, `get`, `enumerate` and `two-lists` failed before the fix. `…-owned-item.yo` and
`…-owned-item-same-name.yo` are the wrong programs beside them, refused before and after.
`tests/origins/facts/review/r01-loop-field-text-renamed.yo` of the loans pass is the first one's origin.
