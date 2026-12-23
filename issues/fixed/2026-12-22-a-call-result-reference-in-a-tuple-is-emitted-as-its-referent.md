# A call's `&T` result written as a tuple element is emitted as its referent, and the tuple does not hold its loan

**Severity:** S2 — a valid program passes `yo check` and its C does not compile: `(first(x), n)` at a `Tuple(&Foo, usize)` parameter, with `first` returning `&Foo`, initializes the pointer field with `*first(x)`.

- Filed: 2026-12-22, found by the lane `v0292/arg-exclusive-calls` beside its task.
- Affects: v0.2.91 (run). Fixed: 2026-12-23, v0.2.93.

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

## Root cause

The element is typed `&Foo`: at a slot of reference type the call is read as the reference it returns. In C such a call is the place the reference points to, `(*first(x))`, and whoever takes it as a reference takes that place's address. A parameter does, because the call records the argument as a lend (`expr_info_set_converted_runtime_type`). A tuple element was not recorded, so the place was stored in the pointer. The array literal had no lend position at all. A `&mut T` result was E0901 besides: the literal asked for its value to be moved out of the list it points into.

The second half was `issues/fixed/2026-12-23-a-later-element-of-a-literal-can-change-what-an-earlier-element-borrows.md`, which landed first.

## Fix

`settle_literal_component` (`src/evaluator/utils.yo`) records a call's reference at a reference slot as a lend, and the literal transfers nothing for it. The tuple and array emitters share `literal_element_operand` (`src/codegen/exprs/other-fn-call.yo`).

The inferred form, `t := (first(x), usize(3))`, is not changed here. What it should mean is a design question with its own answer: `issues/questions/2026-12-23-does-an-inferred-tuple-of-a-call-result-reference-hold-the-reference.md`.

## Tests

`tests/origins/unsound/typed-literal-*.yo`: five rows that must be rejected, and the control `typed-literal-pos.yo`, compiled and run under ASan: an argument, a typed local, a result, an array, an `Option` payload, a nested tuple, a `&mut` element and a task.
