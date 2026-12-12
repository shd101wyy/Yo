# A generic impl of `GlobalAlloc` as the declared heap emits C that does not compile

**Severity:** S2. A program that passes `yo check` fails in the C compiler. Any heap whose type is an instance of a
type function (`Counting(B)` over a backing heap, `Tlsf(N)` over a region of `N` bytes) has its `GlobalAlloc` impl
written `impl(generic(…), …)`, so `heap.Tlsf` and `heap.Debug` could not be declared at all.

Found 2026-12-12 by the VERDICTS-115 consultation (finding 1), on seed `yo 0.2.87` and a develop build after C0
Generation B part 1. Fixed on branch `v0289/c0end`.

## Reproducer

`plans/verdicts/VERDICTS-115-c0end-heap-tlsf-debug.md` probe `q2/wrap.yo`, which is the cli-case
`tests/cli-cases/global-allocator-generic-impl`'s `main.yo`: a `Counting(B)` type function, one
`impl(generic(B : Type), where(B <: GlobalAlloc), Counting(B), GlobalAlloc(…))`, and the root declares
`global_allocator :: Counting(SystemAlloc)(backing : System, …);`.

```text
$ yo compile wrap.yo -o app
app.c:1321:71: error: call to undeclared function 'yo_id_13880635713285005364000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
app.c:1322:84: error: call to undeclared function 'yo_id_13143682354109630128000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
app.c:1323:60: error: call to undeclared function 'yo_id_5467542094361114049000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
yo: error: compile: C compiler failed (exit 1) on app.c
```

The same impl written on the instantiated type (`impl(Counting(SystemAlloc), GlobalAlloc(…))`) compiles and runs.

## Root cause

`_declare_global_allocator` (`src/evaluator/exprs/initialization-assignment.yo`) recorded the three methods as the
values of `(Self <: GlobalAlloc).alloc`, `.realloc` and `.free`. A method of a generic impl defers its body to its
call, where it is specialized; the bare value names the unspecialized function, which codegen never emits, and the C
wrappers `__yo_ga_alloc`, `__yo_ga_realloc` and `__yo_ga_free` call it anyway. Calling the method from `main` did not
help: that call specializes a different function value.

## Fix

The declaration records, for each method, a function the compiler writes that calls the method through the trait:
`(fn(state : *T, size : usize, align : usize) -> ?*void)((T <: GlobalAlloc).alloc(state, size, align))` with `T` the
declared type. The call specializes the method as any call does, and codegen emits both. The E0962 check still
resolves the three members first, so a type without the impl gets the same diagnostic; an error inside a method's body
now surfaces at the declaration, as at any call. Test: the cli-case `global-allocator-generic-impl` (compiles, runs,
and counts its blocks).
