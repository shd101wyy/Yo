# A closure in a `-> comptime(...)` function that names the function's type parameter emits the parameter unresolved

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler (`expected expression`, or `use of undeclared identifier`); the workaround is to build the value in a `generic(T : Type)` function body instead.

Found 2026-12-02 while probing the typed-table design
(`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §8.4). Reproduced with a `yo 0.2.82`
built on 2026-12-02 from a develop-based branch (`4c7d908a7`), against the
`std/` of develop `1a24acfbc`.

## Reproducer

A comptime function takes a type and returns a struct of function pointers.
Each entry is a closure literal that calls a trait method of the type
parameter.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
Tr :: trait(get : (fn(state : *Self) -> i32));
Table :: struct(get : (fn(ctx : ?*void) -> i32));
_table :: (fn(comptime(T) : Type, where(T <: Tr)) -> comptime(Table))(
  Table(get : ((ctx : ?*void) -> T.get((*T)(ctx.unwrap()))))
);
S :: struct(n : i32);
impl(S, Tr(get : (fn(state : *Self) -> i32)(unsafe(state.*.n))));
G := S(n : i32(7));
main :: (fn() -> unit)({
  t :: _table(S);
  n := t.get(.Some((*void)(addr_of(G))));
  println(&n);
});
export(main);
```

`yo check` reports `evaluator OK`. `yo compile`:

```text
tmp/fixme6.c:3889:76: error: expected expression
 3889 |   int32_t _file____home_temp_10737906165152367510 = (((int32_t (*)(void**))void*.__yo_v_get)((void**)(((void**)(_file____home_temp_16013110068179116730)))));
      |                                                                            ^
yo: error: compile: C compiler failed (exit 1) on tmp/fixme6.c
```

With the trait call spelled `(T <: Tr).get(...)` the emitted callee is an
undeclared type-value name instead:

```text
error: use of undeclared identifier '__yo_t_416501918364924596'
```

## Which shapes fail

| Where the closure is written | Result |
| --- | --- |
| in a `(fn(comptime(T) : Type) -> comptime(Table))` body, as above | the C error |
| in a `(fn(generic(T : Type), …) -> …)` body, bound with `table :: Table(get : …)` | compiles and runs; one `static` table per `T` (two implementors gave two tables and each dispatched to its own impl) |

## Where to look

The emitted closure body shows `T` unsubstituted in two places: the cast
`(*T)(…)` is lowered as `(void**)`, the lowering of a pointer to an unresolved
type variable, and the receiver of the trait call is printed as a type
(`void*.__yo_v_get`) where a resolved impl method's C name belongs. So the
closure literal's body reaches codegen as it was written in the comptime
function, not as the application `_table(S)` instantiated it. A
`generic(T : Type)` function is specialized per type before its body is
emitted, which is why the second row works. The root cause is not located
further than that; the closure's function entry and the `ExprInfo` of its body
under a comptime application are the place to start
(`src/evaluator/calls/comptime-fn.yo`, `src/codegen/exprs/closures.yo`).

Either outcome would be correct: emit the closure once per application of the
comptime function, or reject the closure at the definition with a diagnostic.
Invalid C is wrong either way.

## Test

None is added with this record: it was filed from a plans-only lane. The
reproducer above is the test to add with the fix (expect `7`).

## Fixed (2026-12-31, v0.2.99)

The value that `_table(S)` gives holds the right function. The C that did not compile was a second one: the literal in the body of
`_table` itself, whose `T` is a variable. The collection of the functions to emit met `_table` as the value of the callee's name
and went into its body, though `_table` runs while compiling. It passes over such a function there now, as it did at the call
(`_find_function_calls_in_node`, `src/codegen/functions/collection.yo`), and so does the
walk that collects types (`src/codegen/types/collection.yo`). A table made at module level compiled before: nothing
that runs names `_table` then.

Test: `tests/comptime-fn-nested.test.yo`, "a function literal in a compile-time function names the type parameter".
