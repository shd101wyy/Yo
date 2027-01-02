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

## Root cause

The slot's variables were collected from fields and signatures. `A` of `Tag(A)` is in no field, only in the type argument, so the walk did not
see it, and the closure kept `Tag(A)`.

## Fix

`somes_and_type_args` (`src/evaluator/types/function.yo`) also reads the type arguments, a variable inside one included (`Tag(Option(A))`).
`collect_somes_with_fn_sigs` and the resolution of a wrapper's variables use it.

Seen beside it on 2026-12-31: a closure literal at such a slot is not refused for `r := &xs(usize(0))`, which is E0927 in any
other body (`takes_tag((x : Tag(i32)) => { …; r := &xs(usize(0)); r.* }, i32(1))`). Not traced.

## Test

`tests/closure-parameter-binders.test.yo`.
