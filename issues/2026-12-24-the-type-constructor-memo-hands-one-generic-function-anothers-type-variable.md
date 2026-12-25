# The type-constructor memo hands one generic function another's type variable

**Severity:** S1 — the verdict on a generic function depends on unrelated code: a second generic function with the same parameter type, even one never called, leaves ITS type variable in the first one's signature, and every rule that compares type variables by identity sees two unrelated variables.

- Filed: 2026-12-24. Found by an independent review of the borrow rules (the review's hole H1); the
  programs are the reviewer's, kept as written.

## Reproducer

`tests/origins/facts/review/f03-memo-result.yo` (a result), `f03b-memo-store.yo` (a store).

```yo ignore
g :: (fn(generic(T : Type), d : &Box(Tuple(T, i32))) -> i32)(d.*.*.1); // never called
f :: (fn(generic(T : Type), d : &Box(Tuple(T, i32)), x : T, where(T <: Copy)) -> Option(T))(.Some(d.*.*.0));
```

## What happens

v0.2.92 and develop reject both programs (E0911), but only because they keep the whole argument borrowed. The
signature is wrong all the same, and a rule that reads it exactly is unsound: on the parked branch
`deref-store-root` both are a `heap-use-after-free`, and the facts pass ACCEPTS `f03-memo-result.yo` today. Its dump
of `f`'s instance shows the two variables:

```text
named 'd.0(param) 'T.0(declared) 'T#2.0(declared) 'result(result)
_1 param  d : &Box(Tuple(0 : &str, 1 : i32))      position 1 = 'T.0
_2 param  x : &str                                position 0 = 'T#2.0
```

Removing `g`, renaming its variable, or writing it after `f` makes the two one again.

## Root cause

The type-constructor memo in `src/evaluator/calls/comptime-fn.yo` (near "DEEP check one level") declines to cache
only when an argument is a `Struct` whose type arguments hold a type variable. `Tuple(T, …)` and `Option(T)` (an
enum) are cached, so `Box(Tuple(T, i32))` built for `g` is handed to `f` with `g`'s `T` inside.

## Where it closes

Two things, and only the first is this issue's fix. (1) The memo must not answer with a type that holds another
function's type variable. Open; no owner yet. (2) Until then the facts pass takes two type variables of one NAME
within one signature for one variable (`src/evaluator/loans/relate.yo`), which only adds relations and makes
`f03-memo-result.yo` an E0911 in `main` again; that change is the relate lane's.

## Test

The units `review/f03-memo-result` and `review/f03b-memo-store` of `scripts/yir-facts-gate.sh --only review` expect
E0911 of the pass; their `facts-wrong` rows in `tests/origins/facts/DISAGREEMENTS.tsv` name this file and go when
the pass agrees. A test of the memo itself (the two signatures hold one variable each) comes with its fix.
