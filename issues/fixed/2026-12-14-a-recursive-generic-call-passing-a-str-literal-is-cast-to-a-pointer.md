# A recursive generic call that returns a reference casts a `&str` literal argument to a pointer

**Severity:** S2. A correct program does not compile: the C compiler rejects the emitted call. It is the recursive
case of `issues/fixed/2026-12-12-a-str-argument-of-a-generic-call-that-returns-a-reference-is-cast-to-a-pointer.md`,
which `v0289/rf1bfix` fixed for the outer call only.

Found 2026-12-14 by the `v0289/rf1bfix` lane, settling a second reader's question (Q1) on
`_in_progress_specialization_type` (`src/evaluator/calls/helper.yo`). It reproduces on the `rf1bfix` stage 1 at
`d375467cb` (sha256 `23073643…e852a`).

## Reproducer

`issues/repros/2026-12-14-a-recursive-generic-call-passing-a-str-literal-is-cast-to-a-pointer.yo`:

```yo
{ assert } :: import("std/assert");
_A :: struct(total : usize);
Tot :: trait(add : (fn(self : &mut Self, k : usize) -> unit));
impl(
  _A,
  Tot(
    add : (fn(self : &mut Self, k : usize) -> unit)({
      self.total = (self.total + k);
    })
  )
);
w :: (fn(generic(H : Type), h : &mut H, name : &str, n : usize, where(H <: Tot)) -> &mut H)({
  h.add(name.len());
  if(n > usize(0), {
    w(h, "lit", n - usize(1));
  });
  h
});
main :: (fn() -> unit)({
  mut(b) := _A(total : usize(0));
  r := w(&mut b, "ab", usize(2));
  assert(r.total == usize(8), "2 + 3 + 3");
});
export(main);
```

`yo compile` with the `d375467cb` stage 1 (`-o <logs>/old-….out`):

```text
…/old-a-recursive-generic-call-passing-a-str-literal-is-cast-to-a-pointer.out.c:2309:87: error: operand of type '__yo_str' where arithmetic or pointer type is required
 2309 |     (*__yo_fs_1276195001119138613((__yo_t_1756063563084721802*)(__yo_v_h), (__yo_str*)((__yo_str){ .ptr = (const uint8_t*)"lit", .len = 3 }), (size_t)(_file____home_temp_72828643767120859592)));
6 warnings and 1 error generated.
yo: error: compile: C compiler failed (exit 1) on …/old-a-recursive-generic-call-passing-a-str-literal-is-cast-to-a-pointer.out.c
```

| Recursive call's `&str` argument | Result |
| --- | --- |
| the parameter itself, `w(h, name, …)` | compiles and runs |
| a local bound from it, `other := name; w(h, other, …)` | compiles and runs |
| a literal, `w(h, "lit", …)` | the C error above |

## Root cause

A generic instance's parameter types are set in two places. The mint (`create_specialized_function_inline`) gives a
borrow slot whose declared pointee is concrete and not a reference (`name : &str`) the declared pointee when the
argument is a reference value or a string literal; that was the 2026-12-12 fix. A call that reaches the instance
while its body is still being minted (recursion at the same instantiation) is typed instead by
`_in_progress_specialization_type`. It built every slot over the argument's type, so the literal's `comptime_str`, a
reference value, made the slot `&comptime_str`, one reference deeper than the prototype. Under the pointer ABI of a
function whose result may point into its parameters, the call site cast the argument to `__yo_str*`
(`_per_arg_cast`).

The recursive call with the parameter `name` as its argument is keyed on another type (`str`, the slot's place), so
it mints a second instance whose own recursive call matches it; that is why only a reference value reached the
in-progress signature.

## Fix

The rule is one predicate, `_ref_value_arg_takes_declared_pointee` (`src/evaluator/calls/helper.yo`), read by both
the mint and `_in_progress_specialization_type`. A forward reference's slot now has the instance's own parameter type.

## Test

`tests/unsized-places.test.yo`, "a recursive generic call returning a reference takes a &str literal as the view":
a recursive `-> &mut H` function whose recursive call passes a literal, called with a literal and with a bound
`&(str, static)`. The batch fails to compile before the fix (the C error above) and passes after it.
