# A `&str` projection in an untyped tuple, array or record literal loses its borrow

**Severity:** S1 — safe code that builds `(s.as_str(), 1)` and then grows `s` passes `yo check` and is a heap-use-after-free.

**Found:** 2026-12-22, by lane `v0293/ref-reads`, while looking for the cause of a false E0619 the borrow-checker audit reported (`r := t.0` of a `(&str, i32)`). Reproduces on the released v0.2.91 and on develop (checker of `3a4b8df9ab`).

## Reproducer

```yo ignore
mut(s) := String.from("hello, a heap string long enough");
t := (s.as_str(), i32(1));
s.push_str("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef");
println(&t.0);
```

`yo check` exits 0. Under `--sanitize address`, with `global_allocator :: System;`, the program is a heap-use-after-free. The other forms accepted before the fix:

| Form | Before |
| --- | --- |
| `(s.as_str(), i32(1))` bound, passed to a generic `(v : T)`, or nested in another tuple literal | accepted |
| `(a, b) := (s.as_str(), i32(1))` and `match((s.as_str(), i32(1)), (a, b) => …)` | accepted |
| `[s.as_str(), s.as_str()]` | accepted |
| `.{ r : s.as_str(), n : i32(3) }`: the `&str` field is NOT the last | accepted |
| `.{ r : s.as_str() }`: the `&str` field is the last | E0619: a struct whose last field is unsized is itself unsized (a tail struct), so the binding was refused, by luck |
| `(s.as_str()(a .. b), i32(1))` and `(r.*, i32(1))` with `r : &str` | accepted |

Refused already, and refused still: a literal whose type is written (`(t : Tuple(&str, i32)) = …`, `Option(Tuple(&str, i32)).Some(…)`), a component that is a binding (`r := s.as_str(); t := (r, i32(1));`), and a `Slice(T)` or `Dyn(…)` projection (E0901).

The same mistyping rejected valid programs: `r := t.0;` was E0619, `(q : &str) = t.0;` and a function returning the tuple as `Tuple(&str, i32)` were type errors, and so was a `cond` with `(s.as_str(), i32(1))` in one arm and `("b", i32(2))` in the other.

## Root cause

A call whose function returns `&T` is evaluated as the place it names, of type `T`, and becomes the reference where its position expects one (`_projection_result_as_reference`). An untyped literal's component expects nothing, so it kept the place's type. For a sized `T` that is a read of the value, a copy (or E0901). `str` has no size, so there is no value to copy: the component was typed `str`, the literal `Tuple(str, i32)`, and codegen stored the fat pointer. A `str` carries no origin, so the binding held no loan. The three literal evaluators (`values/tuple.yo`, `values/array.yo`, `values/anonymous-struct.yo`) never asked whether a component is `Sized`.

## Fix

`settle_literal_component` (`src/evaluator/utils.yo`), called by the three evaluators before the component is stored: a projection call over an unsized place reads as the reference it returns, as `r := s.as_str()` binds it, so the literal's type and its origins are those of the written type. Any other unsized component (`r.*`, an index range) is E0619; the lend of a named string's range is a component, `(&s(a .. b), i32(1))`.

## Verification

`tests/origins/unsound/literal-str-*`: 15 rows that must be rejected and one positive control run under ASan. With develop's checker eleven of the fifteen are accepted; `arm`, `copied-out`, `record-last`, `return` and the control fail with the false rejections above. `tests/origins/reference-read-rule.test.yo` reads the components at run time.
