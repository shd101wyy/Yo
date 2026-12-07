A `where` bound with a positional argument on a trait value is diagnosed as an `impl` without a receiver, and `yo check` sometimes passes it

**Severity:** S3: diagnostics only. The message names the wrong thing, and `yo check` reports "evaluator OK" for a file that `yo compile` rejects. No wrong code: the spelling never compiles.

Found 2026-12-06 (lane v85-fixes) while probing whether an operator `impl` on a primitive
operand runs its body through a generic body
(`issues/fixed/2026-12-05-an-operator-impl-on-a-primitive-receiver-is-lowered-as-the-c-operator-not-its-body.md`).
It reproduces with the v0.2.84 seed and with a stage 1 built from develop `43210cd42`.

## Reproducer

`tmp/fixme.yo`:

```yo
g :: (fn(generic(T : Type), x : T, where(T <: Neg(T))) -> T)(x);
export(g);
```

```text
$ yo check tmp/fixme.yo
error: Receiver type is undefined when implementing trait.
Please use "impl" to specify the receiver type explicitly.
  --> tmp/fixme.yo:1:47
  |
1 | g :: (fn(generic(T : Type), x : T, where(T <: Neg(T))) -> T)(x);
  |                                               ^^^
yo: error: check: 1 file(s) failed evaluator coverage
```

`Neg` is a trait value with an associated type (`Neg :: trait(Output : Type, neg : …)`). A
bound names its associated types by label, which is accepted:

```yo
g :: (fn(generic(T : Type), x : T, where(T <: Neg(Output := T))) -> T)(x);
export(g);
```

So the positional spelling is not the language's (`docs/en-US/TRAITS.md` and
`docs/en-US/FUNCTIONS.md` write `Iterator(Item := A)`, `Source(Item := Self.Item)`), and
rejecting it is right. Two things are wrong.

**1. The message describes an `impl`.** Nothing here implements a trait; the user wrote a
bound, and the repair is the label.

**2. `yo check` passes a file that `yo compile` rejects.** This file, named
`genneg-prelude.yo`:

```yo
// The prelude's unary operator reached through a generic body (the control).
{ println } :: import("std/fmt");
negate :: (fn(generic(T : Type), x : T, where(T <: Neg(T))) -> T)(-x);
main :: (fn() -> unit)({
  (a : i32) = i32(7);
  println(`${negate(a)}`);
});
export(main);
```

```text
$ yo check genneg-prelude.yo
check: genneg-prelude.yo — evaluator OK            # rc 0
$ yo compile genneg-prelude.yo -o gp
error: Receiver type is undefined when implementing trait.
  --> genneg-prelude.yo:3:52                        # rc 1
```

The same text under another name (`zz-control.yo`), or without its first line under the
original name, is rejected by `check` as well. Which files `check` passes therefore depends on
the file's name and line positions, not on its content.

Of the prelude's operator traits only `Neg` and `BitNot` take this path: `Add`, `Sub`, `Shl`,
`Shr`, `Mul`, `Div`, `Rem`, `BitAnd`, `BitOr`, `BitXor`, `Eq` and `Ord` are trait constructor
functions, so `Add(T)` there is a call.

## Cause

The bound's right-hand side is evaluated as a call whose callee is a trait value. In
`src/evaluator/calls/function.yo` (the `Rc(.TraitT(…))` arm of the call evaluator, about line
14200) a trait call goes to `try_to_specialize_trait_type` only when some argument is spelled
`X := v`; otherwise it goes to `try_to_implement_trait_with_arguments_by_trait_type`
(`src/evaluator/calls/trait-type.yo:261`), which binds the arguments to the trait's fields as
an `impl` entry does and demands a receiver (`trait-type.yo`, "Validate that ReceiverType is
set"), which gives the message. A bound is a type position and never has one.

Not established: why `check` reports the error for one file name and not another. A file's
stem and a definition's row and column enter its ids (`stable_func_id`,
`struct_decl_<module stem>_…_r<row>c<col>` in `src/utils.yo`), so the two files are evaluated
in different orders; which order hides the raise was not traced.

## Fix direction

A trait call in a bound's right-hand side is a specialization, never an implementation: give it
the labelled form's treatment when its positional arguments are types, or reject it there with
a message that names the label (`write \`Neg(Output := T)\``). Both programs above then get the
same diagnostic from `check` and from `compile`. The test is the two programs, in `tests/`:
one diagnostic each, naming the label, under either file name.
