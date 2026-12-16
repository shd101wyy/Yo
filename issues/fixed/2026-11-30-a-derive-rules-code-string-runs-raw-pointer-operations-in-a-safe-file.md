# A derive rule's code string runs raw-pointer operations in a safe file

**Severity:** S2: a file without `pragma(Pragma.AllowUnsafe)` takes an address and dereferences it, the two operations safe code is guaranteed not to perform, by routing them through a derive rule's `.to_expr()` string. No pragma is needed for `derive_rule`.

**Status:** FIXED 2026-12-09 by REMOVE_MACROS RM-3 (`plans/reference/REMOVE_MACROS.md` §5.6), by construction: `derive_rule`, `comptime_eval` and `.to_expr()` are deleted, so no user string is parsed as `auto-generated://` code. Found 2026-11-30 by the v0.2.82 row-15 lane (VERDICTS-70 row 15), while gating `__yo_drop` to compiler-synthesized code, on develop `0eace61eb` with the v0.2.81 seed.

## Reproducer

A safe file (no pragma):

```yo
{ println } :: import("std/fmt");
_T :: trait(f : (fn(self : &Self) -> i32));
__d :: (fn(comptime(T) : Type, comptime(ctx) : DeriveContext, comptime(tp) : ComptimeList(Expr)) -> comptime(Expr))({
  src :: "{ p := addr_of(self.x); unsafe(p.*) }";
  ctx.make_impl(quote(_T(f : (self -> unquote(src.to_expr())))))
});
derive_rule(_T, __d);
P :: struct(x : i32);
derive(P, _T);
main :: (fn() -> unit)({
  println(P(x : i32(5)).f());
});
export(main);
```

`yo compile` accepts it and the program prints `5`. The same two operations written directly in the file:

```yo ignore
q := P(x : i32(5));
p := addr_of(q.x);
println(unsafe(p.*));
```

are rejected: `error: Taking an address with 'addr_of(...)' produces a raw pointer ('*(T)'), which is not available in safe code.`

## Root cause

`comptime_eval(s)` and `s.to_expr()` (`evaluate_comptime_eval`, `evaluate_comptime_string_to_expr` in `src/evaluator/builtins/type-fns.yo`) parse the user's string as `auto-generated://` code, the pseudo-path of code the compiler writes for itself. Every privilege keyed on that prefix then applies to the user's text: `is_implicitly_unsafe_capable_file` (`src/evaluator/memory-safety.yo`) admits raw pointers and `unsafe(...)`, `private_member_blocked` (`src/utils.yo`) admits private members, and the E0407 namespace check admits `__yo_` binders.

The row-15 branch parses these strings under their own pseudo-path, `COMPTIME_STRING_CODE_PATH` (`auto-generated://comptime-string`, `src/expr.yo`), and uses it to keep `__yo_drop` out of them (`is_compiler_synthesized_code`). The other gates still test the bare `auto-generated://` prefix.

## Fix direction

Have the unsafe gate, the private-member gate and the E0407 namespace check ask `is_compiler_synthesized_code` instead of the bare prefix, so a user's string carries the privileges of the file that wrote it. Before that, check which std derive rules build code from strings in a safe std file and would lose a privilege they rely on.

A test with the fix: the reproducer above as a `comptime_expect_error` in `tests/safe-code-structural-gates.test.yo` (a safe file), expecting the `addr_of` message.

## Fix

REMOVE_MACROS RM-3 deleted the two doors that parsed a user's string as `auto-generated://` code: `comptime_eval(s)` and `s.to_expr()` (with `derive_rule`, which spliced the result). `auto-generated://` code is again only code the compiler writes (a derived impl, a lowering, a synthesized drop), and `COMPTIME_STRING_CODE_PATH` is gone with them. `derive` generates the impls of a closed list of seven traits from compiler templates; any other trait is E0635 and a written `impl`, which the file's own gates check.

The reproducer no longer has a form: `derive_rule` is an unbound name. `tests/derive.test.yo` ("the quote layer and derive_rule are unbound names", a safe file) pins that `derive_rule`, `comptime_eval`, `quote` and `gensym` fail to resolve; the cli-case `the-quote-layer-and-derive-rule-are-unbound-names` pins the hint.
