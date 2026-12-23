# A `cond` or `match` whose arms name references is E0926 as an argument

**Severity:** S2 — a false rejection; binding the value first compiles (`(r : &i32) = cond(c => a, true => b); g(r)`), and so do `r := cond(…)` and the same expression as a function's result.

**Found:** 2026-12-23, by lane `v93-ref-reads`. Reproduces with v0.2.91 and with a build of `6df3f4f878`.

## Reproducer

```yo
g :: (fn(a : &i32) -> i32)(a.*);
f :: (fn(a : &i32, b : &i32, c : bool) -> i32)(g(cond(c => a, true => b)));
```

```text
error[E0926]: `a` is a reference (`&i32`): reading the value it refers to is spelled `a.*`
3 |   g(cond(c => a, true => b))
  |               ^
```

`g(match(o, .Some(v) => v, .None => a))` with `o : Option(&i32)` gives the same error at `v`.

## Root cause

A bare name at a `&U` slot is read as the reference because the argument itself is marked (`deref_exempt_mark`, `src/evaluator/calls/function.yo`); the mark covers the argument's own node, not the arms of a `cond` or `match` there. The arms are evaluated with the slot's type as the expected type, which is the referent's (`U`), so each name is a read of the value. A `:=`, a typed binding and a function's result register the arms' names as leaves of a result chain (R-TAIL); an argument does not.

A fix has to register the leaves at an argument whose slot is a reference, and keep the origins of the arms in the call's lent places.
