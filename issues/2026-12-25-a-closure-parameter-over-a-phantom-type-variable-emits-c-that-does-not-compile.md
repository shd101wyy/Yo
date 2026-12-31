# A closure parameter over a phantom type variable emits C that does not compile

**Severity:** S2: a legal generic call passes `yo check` and its C does not compile. Making a field carry the type variable is
the way around it.

- Filed: 2026-12-25, found beside `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`), on a compiler built from `develop` after v0.2.93. The fix of that issue does not change it.

## Reproducer

```yo
Tag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : i32));
ap :: (fn(generic(A : Type), s : A, f : Impl(Fn(v : Tag(A)) -> i32)) -> i32)(f(Tag(A)(n : i32(2))));
main :: (fn() -> unit)({
  n := ap(i32(1), v => i32(2));
  n;
});
export(main);
```

```text
n.c:2210:108: error: passing '__yo_t_18279560270165613322' (aka 'struct __yo_t_18279560270165613322_struct') to parameter of incompatible type '__yo_t_4417498336968938246' (aka 'struct __yo_t_4417498336968938246_struct')
```

The same at `Fn(v : Option(Tag(A)))`, and with a named function in the closure's place. The emitted file holds both a `Tag(A)`
and a `Tag(i32)`.

## Root cause (not traced to the end)

`A` is in no field of `Tag(A)`, only in its type arguments. The body's `Tag(A)` is evaluated with `A := i32`; the closure's
parameter type comes from the slot, whose variables are collected from fields and signatures (`collect_somes_with_fn_sigs`,
`get_all_some_types`), and neither looks at the type arguments of a type inside an `Fn(...)` bound. So the closure keeps
`Tag(A)`. `_collect_type_arg_somes` (`src/evaluator/types/function.yo`) is the walk that sees such a variable, and it does not
descend into a bound.

A function literal whose written type differs, `(v : Tag(u8)) => …` where `A` is `i32`, is not refused for the same reason: the slot
is still `Tag(A)` when `_check_annotation_at_slot` (`src/evaluator/values/anonymous-function.yo`) looks at it, and an open slot is
not judged. A program that calls such a function ends in the C error above; one that never calls it is accepted.

Seen beside it on 2026-12-31: a closure literal at such a slot is not refused for `r := &xs(usize(0))`, which is E0927 in any
other body (`takes_tag((x : Tag(i32)) => { …; r := &xs(usize(0)); r.* }, i32(1))`). Not traced.

## Test

The reproducer and its `Option(Tag(A))` form, compiled and run.
