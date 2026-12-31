# An exit in the index of an element that is written leaks the values made before it

**Severity:** S2 (a value is never dropped, no diagnostic)

**Found:** 2026-12-31, by `scripts/program-fuzz.py`, seed 43. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      n := self.n;
      println(`drop ${n}`);
    })
  )
);
pick :: (fn(d : D, k : usize) -> usize)(k);
f :: (fn(v : i32) -> i32)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(0));
  xs(pick(D(n : i32(1)), if(v == i32(0), return(i32(7)), usize(0)))) = v;
  xs(usize(0))
});
main :: (fn() -> unit)({
  println(`${f(i32(0))} ${f(i32(4))}`);
});
export(main);
```

`drop 1` is printed once; it has to be printed twice. With
`YO_EMIT_VIA=yir` the body is refused, "a finding of rule V8", which is the
check of the lowered body that saw the leak. By default the old printer wrote
the function, and nothing was said. With the index in a statement of its own
(`i := pick(…); xs(i) = v;`), or in a read, both drops are there.

## Cause

`return` gets the drops of the values that a later point of its statement
moves, except in the statement that binds the variable itself: an exit in
`x := …` runs before `x` holds a value. `_m3_is_binding_statement_at`
(`src/evaluator/exprs/begin.yo`) took each `=` whose left side has the
variable's token for such a statement. The left side of `xs(pick(D(…), …)) = v`
is a place, and the token is that of the temporary `D(…)` in its index.

## Repair

An `=` binds a variable only with a name or `(name : T)` on its left.

**Tests:** `tests/exit-drop-order.test.yo`, "a value made in the index of an
element that is written".
