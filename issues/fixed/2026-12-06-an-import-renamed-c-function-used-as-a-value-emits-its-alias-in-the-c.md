# An import-renamed C function used as a value emits its alias in the C

**Severity:** S2 — a C function bound through a libc module (`std/libc/...`) under a new name, then used as a value (a record field, a function argument), is emitted under the new name, so the C compile fails with `error: '<alias>' undeclared` on a valid program.

**Fixed:** 2026-12-25, v0.2.94: a compile-time name of a C function is emitted as the C name its type carries
(`_codegen_name_of_variables`, `src/codegen/utils/index.yo`). Test: `tests/c-function-value.test.yo` ("a compile-time name
of a C function is the function").

Found 2026-12-06 (lane v85-zsa, ZIG_STYLE_ALLOCATORS A1) while writing `std/sys/pages.yo`: its first draft bound `mmap` under a rename, and the emitted C did not compile. The module keeps the plain names. Reproduced on v0.2.84 and on the batch-1 union's stage 1 (`integ/v0285-b1` `8341f8109`).

## Reproducer

`issues/repros/2026-12-06-an-import-renamed-c-function-used-as-a-value-emits-its-alias-in-the-c.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ malloc : c_malloc } :: import("std/libc/stdlib");
_F :: struct(f : (fn(size : usize) -> ?*void));
main :: (fn() -> unit)({
  b := _F(f : c_malloc); // the renamed C function as a value
  p := unsafe(b.f(usize(16)));
  consume(p);
});
export(main);
```

```text
$ yo compile repro.yo -o repro
/tmp/repro.c:2216:115: error: 'c_malloc' undeclared (first use in this function); did you mean 'calloc'?
/tmp/repro.c:2216:115: note: each undeclared identifier is reported only once for each function it appears in
yo: error: compile: C compiler failed (exit 1) on /tmp/repro.c
```

The record literal is emitted as `.__yo_v_f = c_malloc`. Three neighbours compile and run:

- a direct call through the alias, `c_malloc(usize(16))`;
- the same rename off the `c_include` expression itself,
  `{ malloc : c_malloc } :: c_include("<stdlib.h>", malloc : (fn(size : usize) -> ?*void))`, used as a value;
- a renamed Yo function (`{ double_it : twice } :: import("./libm")`) used as a value.

## Root cause

An extern-C function's C name is carried on its type (`FuncMeta.extern_name`), and a call site uses the function entry's `c_name`, which is why the direct call is right. A function VALUE goes through `_codegen_name_of_variables` (`src/codegen/utils/index.yo`): it finds `is_extern_c_fn` from the type but then emits the binding's own name (`c_symbol := if(is_extern_c_glob, extern_c_global_c_name(variable.*.name), variable.*.name)`), not the type's `extern_name`. That is right only while the binding keeps the C name.

The alias registry does not cover this case. `_record_extern_c_alias` (`src/evaluator/exprs/destructuring-assignment.yo`) records a rename when the right-hand side is a `c_include(...)` module value (`is_extern_c_module_id(sid)`) and the label is a declared global. `:: import("std/libc/stdlib")` hands over the imported module's own struct, so no alias is recorded for `c_malloc`: `extern_c_global_matches` is false, the binding is not `is_extern_c_glob`, and the name as spelled reaches the C. The registry exists for globals, whose C name "lived only in the variable name" (`plans/reference/C_INCLUDE_EXTERN_MODULE_VALUE.md` §3.4); a function's does not.

A renamed C **global** has the same fault (2026-12-24, on 0.2.92): `{ INT_MAX : biggest } :: import("std/libc/limits"); m := biggest;` emits `__yo_v_biggest`, undeclared, because no alias is recorded for an imported module's member.

A fix emits an extern-C function value under its `FuncMeta.extern_name` (or records the alias for a rename off an imported module too), and adds a row to `tests/c-include-module-value.test.yo` that fails today.
