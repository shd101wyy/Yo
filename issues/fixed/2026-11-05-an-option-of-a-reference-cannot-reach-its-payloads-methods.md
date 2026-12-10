# An `Option(&T)` cannot reach its payload's methods

**Severity:** S2. A function may return `Option(&T)`, and the body that builds one checks, but `unwrap()` on it fails inside the prelude. Valid programs are rejected.

**Status:** fixed 2026-12-10 (lane `v87-optref`, branch `v0287/optref`). Repros 2 and 3 were fixed by #1771 (N2g-0, `a4071e380`); repro 1 checks and runs on the v0.2.86 seed; repro 4 is fixed by this lane (see Resolution). **Found:** 2026-11-05, implementing VERDICTS-20 §3's `ParsedArgs.get_subcommand_args -> Option(&ParsedArgs)` (V5 part B, `vbd/v5-part-b-std`). Develop `ac14b5d50`.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ ArrayList } :: import("std/collections/array_list");
{ String } :: import("std/string");
P :: struct(s : String);
impl(P, len : (fn(self : &Self) -> usize)(self.s.len()));
Holder :: struct(inner : Option(Box(P)));
impl(
  Holder,
  get : (fn(self : &Self) -> Option(&P))(
    match(&self.inner, .Some(b) => .Some(&b.*), .None => .None)
  )
);
main :: (fn() -> unit)({
  h := Holder(inner : .Some(Box.new(P(s : `abc`))));
  a := h.get().unwrap().len(); // 1
  b := match(h.get(), .Some(p) => p.len(), .None => usize(0)); // 2
  c := match(h.get(), .Some(p) => p.*.len(), .None => usize(0)); // 3
});
export(main);
```

1. `h.get().unwrap()`: E0601 "Expected: `*(P)`, Actual: `&P`", raised in `std/prelude.yo`'s `Option.unwrap` (`.Some(value) => value`). Fixed by 2026-12-10: on the v0.2.86 seed the program checks and prints `9` once `get` is written `.Some(&b.*.*)` (since the deref flip, `b.*` of a `&Box(P)` binding is the `Box`).
2. `.Some(p) => p.len()`: E0610 "No method `len` on `&P`". Fixed by #1771.
3. `.Some(p) => p.*.len()`: E0610 "No method `len` on `(p.(*))`". Fixed by #1771.

## Expected

An `Option(&T)` payload is a reference with the origin of the value it was lent from (REFERENCES_AND_ORIGINS O2/O3). `unwrap` returns the `&T`, and a binding of it reaches `T`'s methods as any `&T` binding does.

## In std

`ParsedArgs.get_subcommand_args` returns `Option(&ParsedArgs)`, as VERDICTS-20 §3 specifies (flipped from an interim clone once #1771 landed). `tests/cli/arg_parser.test.yo`'s subcommand tests read the result through a `match`. Once `unwrap()` works, a test that calls `get_subcommand_args().unwrap()` is the regression test for repro 1.

## Repro 4: a generic method on the unwrapped reference (2026-12-10)

Reported by the v0.2.86 example-repos lane and checked by the v0.2.87 lane `refcollapse`. It reproduces on a
develop build at 11fb9c773 and on that lane's branch, which does not fix it. `unwrap()` now checks, but a GENERIC
method called on its result fails inside the method's body:

```yo ignore
s := `GET / HTTP/1.1`;
o := Option(&String).Some(&s);
r := o.unwrap();
n := r.len(); // checks: a non-generic method
sp := r.find(` `); // E0610 in std/string/string.yo `find`: "No method as_str on &String"
```

`xs.get(i).unwrap()` on an `ArrayList(String)` fails the same way, and so do `contains` and `starts_with`. A user
type shows it without std (`issues/repros/2026-12-10-a-generic-method-on-a-by-value-reference-receiver.yo`):

```yo ignore
P :: struct(n : i32);
impl(
  P,
  get : (fn(self : &Self) -> i32)(self.n),
  gen : (fn(generic(U : Type), self : &Self, u : &U) -> i32)(self.get())
);
r := o.unwrap_or(&p); // o : Option(&P)
r.gen(&i32(2)); // E0610 "No method get on &P", probed &&P, &&&P, &mut &&P, &P, &mut &P
```

What checks:

- the same call on `r := &p`, on `r := pass(&p)` with `pass : fn(p : &P) -> &P`, or on a `match` payload;
- a NON-generic method that calls `self.get()` on the same `r`.

What fails:

- a typed `(r : &P) = o.unwrap_or(&p)`, the same way;
- `self.n` in a generic method's body, with "Last expression in begin is not evaluated correctly".

**Root cause (narrowed, not located).** The receiver `r` holds a `&P` BY VALUE: a binding of a generic `T` result
at `T := &P`. It is not a reference binding (`variable_is_reference_binding` is false). A generic method's body is
evaluated at the call (`_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`). There `self : &Self`
is bound from that argument without the reference-binding flags that the def-time binder (`_build_def_time_body_env`)
gives a `&Self` parameter. That is the "parameter bound in three places" pitfall in `AGENTS.md`. The body then
reads `self` as a value of type `&P`, so a member lookup takes `&P` as `Self`. A non-generic method binds `self` at
definition time, so it is unaffected. The `refcollapse` lane's every-place lend rule is not the cause: the develop
build fails the same way.

The fix adds the user-type reproducer and the `String.find` form as test rows.

## Resolution (2026-12-10, lane `v87-optref`)

Repros 1–3 check and run on the v0.2.86 seed (repro 1 with `.Some(&b.*.*)`, as above). Repro 4 had its own cause.

**Root cause.** A generic method's body is evaluated at the call, against the parameter bindings
`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) makes and the argument types it records. A
receiver that is a reference VALUE (`r := o.unwrap()`, `(r : &P) = o.unwrap_or(&p)`, the call result
`xs.get(i).unwrap()`) fills the `&Self` slot as the slot's value (VERDICTS-75 row (b)), so that loop hands
`check_if_function_parameter_matches_argument` the slot `&P` as the parameter's type, where a lent place gets the
pointee `P`. That is right for the type check, but two things downstream kept the slot:

- the parameter binding: `self` bound at `&P` as a borrow parameter, so it stored `&&P` and read as a `&P` value;
- the recorded argument type `&P`, from which the specialization takes `Self` (`create_specialized_function_inline`'s
  receiver-argument rule; `YO_DEBUG_WARM=1` printed `[specself] … src=a-recv-arg self=&P`) and its parameter types.

So the body's member lookups ran one reference too deep (E0610 "No method get on &P", "No method as_str on
&String" inside `String.find`), and `(x : Self) = P(...)` reported `Expected: &P`. This is the "parameter bound in
three places" pitfall in `AGENTS.md`, at the call-time binder. A non-generic method is unaffected because its body
is evaluated at definition time. A reference BINDING (`r := &p`, a `&T` parameter, a match payload) is lent as a
place and never took the slot-value path; neither did the qualified `P.gen(r, &u)`.

**Fix.** The loop names the slot-value case (`p_slot_value`) and passes it on: the parameter binds over the
pointee, as a lent place's does, and the argument is recorded with the referent's type, so `r.gen(u)` specializes
as `p.gen(u)` does. The method-call arm's `Self` hand-off (`ctx.pending_method_self_type`, `calls/function.yo`)
agrees with it: a receiver whose type is a reference takes the type R-PROBE found the method on
(`ReceiverMethodResult.probe_self`: `P` for `P`'s methods, `&P` for a reference impl's), where it took the
receiver's `&P`.

**Tests.** `tests/ref-payload-binding.test.yo`: "a generic method on a reference held by value" (the std-free
repro `issues/repros/2026-12-10-a-generic-method-on-a-by-value-reference-receiver.yo`, the typed `unwrap_or`
binding, `unwrap()`'s result bound and used directly, a generic body reading a field) and "generic `String`
methods on `xs.get(i).unwrap()`" (`find`, `contains`, `starts_with`, and `find` on a binding of the reference).
Both fail on develop `3882a2ec3` with the E0610s above.

**Not this bug.** On a reference binding that holds a reference (`pp := &p; rr := &pp`, read type `&P`), `rr.get()`
is E0610 at the call on develop as well: R-PROBE reads through one reference, and `rr.*.get()` is the spelling
(`tests/impl-ref.test.yo` (vii-d)).
