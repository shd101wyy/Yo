# `check` refuses a Send `Dyn` of `i32` after an import that holds `std/assert` and a `Drop` impl

**Status:** fixed in v0.2.100

**Severity:** S2: `check` refuses a valid program that `compile` accepts, and the order of two imports decides.

## Reproducer

`a.yo`:

```yo
{ assert } :: import("std/assert");
_Tick :: struct(n : i32);
impl(_Tick, Drop(drop : (fn(self : &mut Self) -> unit)(())));
```

`main.yo`:

```yo
import("./a.yo");
{ Display } :: import("std/fmt");
main :: (fn() -> unit)({
  (s : Box(Dyn(Display, Send))) = dyn(Box.new(i32(2)));
});
export(main);
```

`yo check main.yo`:

```text
error[E0906]: A Dyn(Display, Send) value may be used on another thread (it is Send), but its method 'fmt' has a body that was never evaluated (a forward reference?) — a closure that runs on another thread may only call functions w
```

`yo compile main.yo --skip-c-compiler` accepts the same program. Without the import, without the `std/assert` line or without the `Drop` impl, `check` accepts it too.

The same happens with two files in one run, `yo check a.yo b.test.yo --test-bodies`, where `b.test.yo` holds the `dyn` line in a test. It was found so: `tests/deref-owner.test.yo` checked before `tests/handle-constructors.test.yo` makes line 105 of the second one fail, and each file passes alone.

Seen with a compiler of the v0.2.99 batch tree `c644a07b0d`.

## One file is enough

```yo
{ Display } :: import("std/fmt");
_Tick :: struct(n : i32);
impl(_Tick, Drop(drop : (fn(self : &mut Self) -> unit)(())));
main :: (fn() -> unit)({
  (s : Box(Dyn(Display, Send))) = dyn(Box.new(i32(2)));
});
export(main);
```

`check` refuses it (E0906) and accepts it with the import written below the `impl`. With the `Drop` impl in a module of its own, `check` accepts `import("./tick.yo")` above the import of `std/fmt` and refuses it below. `compile --skip-c-compiler` accepts all of them.

**Workaround** (run): import or define what has the `Drop` impl before the first import that loads `std/fmt` (`std/assert` loads it too).

## Root cause

No body is left unevaluated. `function_reaches_non_send_global` (`src/evaluator/effects/mutation-summary.yo`) remembers its verdict on a function, and with it whether destructors were counted. They are counted once the program has a `Drop` impl outside std (`d1_drop_accounting_needed`), and a verdict without them is not used after that.

`check` gives each module a table of its own, asks for the verdicts of the module's functions when the module is done (`summarize_function_bodies`) and drops the table. With `std/fmt` done before the `Drop` impl is registered, the verdict on `fmt` is one without destructors. Later it is not used, the body is looked for in a table that is gone, and "was never evaluated" is what the walk says. `compile` has one table for the program, so it walks the body again.

## Fix

`summarize_function_bodies` is the last look at a module's bodies, so the verdicts it takes count destructors always
(`_counts_drops`). Such a verdict stays right: the `Drop` impl of a type stands in the module that declares the type
(E0641), so none is registered after the module is done.

## Regression test

`scripts/check-orders.py` (CI job `origins-corpus`): the modules of `tests/orders/` in orders of the files on the command line,
of the imports of one program, and of the same definitions in one file. Before the repair 7 of its 20 orders failed.
