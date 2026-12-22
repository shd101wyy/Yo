# A call's `&T` result written as a tuple element is emitted as its referent, and the tuple does not hold its loan

**Severity:** S2 — a valid program passes `yo check` and its C does not compile: `(first(x), n)` at a `Tuple(&Foo, usize)` parameter, with `first` returning `&Foo`, initializes the pointer field with `*first(x)`.

- Filed: 2026-12-22, found by the lane `v0292/arg-exclusive-calls` beside its task.
- Affects: v0.2.91 (run). Status: open, not traced.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Foo :: struct(s : ArrayList(i32));
P :: struct(xs : ArrayList(Foo));
mk :: (fn(v : i32) -> ArrayList(Foo))({
  mut(a) := ArrayList(i32).new();
  a.push(v);
  mut(l) := ArrayList(Foo).new();
  l.push(Foo(s : a));
  l
});
first :: (fn(x : &P) -> &Foo)(&x.xs(usize(0)));
pairf :: (fn(t : Tuple(&Foo, usize)) -> i32)(t.0.s(usize(0)));
go :: (fn(x : &mut P) -> i32)(pairf((first(x), usize(3))));
main :: (fn() -> unit)({
  mut(p) := P(xs : mk(i32(41)));
  println(go(&mut p).to_string());
});
export(main);
```

## Observed

`yo check` accepts it. The C compiler does not:

```text
error: initializing 'const __yo_t_17864590100749243475 *' … with an expression of incompatible type '__yo_t_17864590100749243475' …; take the address with &
  … = (__yo_t_12128236269810321423){ ._0 = (*yo_id_11570798349806500806000000((__yo_t_17070981813554895431*)(__yo_v_x))), ._1 = 3ULL };
```

Expected: it prints 41. These neighbours are right:

- `(&x.xs(usize(0)), usize(3))`, the lend written in the tuple;
- the same value in a struct, `Pr(x)(f : first(x), n : usize(3))` with `f : &(Foo, p)`, which prints 41.

Without an expected type, `t := (first(x), usize(3));` is E0901, "use of moved value": the element is read as a copy of
the `Foo`.

## A second half, hidden by the first

The tuple is not recorded as holding `first(x)`'s loan. `pairf((first(x), count(&mut x.*)))`, where `count` clears
`x.xs`, passes `yo check`, while the struct constructor's twin is E0910. Today the C compiler stops that program.
**A fix of the emission alone turns it into a use after free (S1), so both halves land together.**

## Fix

The tuple literal should treat an element as the struct constructor treats a field: at a reference slot, or with no
expected type, a projection call's result is the reference. The tuple then holds the element's loan, and a later element
is checked against it. Tests: the reproducer; the inferred `t := (first(x), usize(3))`; and the E0910 twin, marked and bare.
