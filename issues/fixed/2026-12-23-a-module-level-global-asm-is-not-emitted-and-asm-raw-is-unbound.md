# A module-level `global_asm(...)` is dropped without a diagnostic; `raw("…")` is an unbound name; `sym` does not link into a PIE

**Severity:** S2 — a module-level `global_asm` disappears and the program fails at link time; two `asm` operand forms cannot be used

**Found**: 2026-12-23, rewriting `docs/en-US/INLINE_ASSEMBLY.md` against the
implementation. Checked with a stage 1 of develop `77d92f9f73`, x86_64 Linux.
The missing target and register validation is
`issues/asm-documented-target-and-register-validation-does-not-exist.md`.

## 1. `global_asm` at the top level of a module

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
global_asm(".globl my_answer\nmy_answer:\n  movl $42, %eax\n  ret");
extern("Yo", my_answer : (fn() -> i32));
main :: (fn() -> unit)({
  println(&unsafe(my_answer()));
});
export(main);
```

```
g.bin.c:(.text+0xce): undefined reference to `my_answer'
yo: error: compile: C compiler failed (exit 1) on ./g.bin.c
```

The generated C holds no `__asm__` for it. The same call inside `main` is
emitted at file scope and the program prints `42`. Module initialization emits
bindings only, so the bare expression is evaluated (`evaluate_global_asm`
accepts it) and never reaches `generate_global_asm`.

**Fix**: emit the module-level `global_asm` calls of every reachable module as
file-scope declarations. The top level is the natural place for the call.

## 2. `raw("…")`

```yo ignore
t := asm("movl {v}, {o}", in("v", raw("rm"), m), out("o", reg, i32));
```

```
error[E0401]: Variable "raw" not found.
```

`_evaluate_constraint` (`src/evaluator/builtins/asm.yo`) evaluates the
constraint as an expression before it tests for a call of `raw`, and the
evaluation fails. The test must come first. `_parse_operand` evaluates its first
argument the same way when no name is given.

## 3. `sym`

`asm("call {f:P}", …, sym("f", labs), …)` fails in the C compiler: clang
"invalid operand for inline asm constraint 'i'", gcc "impossible constraint in
‘asm’". The operand is emitted as `"i" (labs)`, and the address of a function is
not an immediate in a position-independent executable, which is the default.
`"s"` with the `P` modifier, or writing the symbol's name into the template,
would work in both.

## Test

No test in `tests/` uses `global_asm`, `raw` or `sym`. Add one of each to
`tests/asm.test.yo`; update §7 and §8 of `docs/{en-US,zh-CN}/INLINE_ASSEMBLY.md`
with the fix.
