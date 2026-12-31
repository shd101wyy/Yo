# An arrow trait member that returns a future over a parameter, made by a call, is E0923

**Severity:** S2. A right program is refused.

- Filed: 2026-12-28 (v0.2.96, lane future-param). Not a regression: the v0.2.95 candidate and a build of `17a646fd6c` do the same.
- Component: `src/evaluator/values/impl.yo` (the comparison of a member's result with the trait's).

## Reproducer

`issues/repros/2026-12-28-an-arrow-member-that-returns-a-future-over-a-parameter-by-a-call-is-e0923.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
P :: struct(n : i32);
_opt :: (fn(generic(p : Origin), t : Option(&(String, p)), io : Io) -> Impl(Future(usize)))(io.async({ t }(io : Io) => match(t, .Some(x) => x.len(), .None => usize(0))));
_val :: (fn(k : &String, io : Io) -> Impl(Future(usize)))(_opt(.Some(k), io));
L :: trait(lt : (fn(self : &Self, k : &String, io : Io) -> Impl(Future(usize))));
impl(P, L(lt : ((self, k, io) -> _val(k, io))));
main :: (fn(io : Io) -> unit)({
  s := String.from("abc");
  p := P(n : i32(1));
  println(`${io.await(p.lt(&s, io))}`);
});
export(main);
```

```text
error[E0923]: Type "P" does not implement required trait "L" as written: member "lt"'s result holds the origin `t`, and the trait's member returns `Im…
```

## Root cause

Not traced. The origin `t` in the message is a parameter of `_opt`, two calls away from the member: the result of the call `_val(k, io)`
keeps a name of the callee's callee instead of the argument `k`. The same member is accepted when `_val`'s own body is
the `io.async` that captures `k`.

## Fix

Map the origin of a call's result through the arguments at each call before the member's result is compared.

## Checked again (2027-01-01, v0.2.99 batch)

Still E0923. The refusal is the comparison of an impl member's result with its
trait's (`src/evaluator/values/impl.yo`), not the tree checker or the loan-facts
pass of a body, so removing the tree checker does not change it.
