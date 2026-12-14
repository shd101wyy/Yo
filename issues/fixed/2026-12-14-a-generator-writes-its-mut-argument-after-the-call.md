# A generator writes its `&mut` argument after the call, and the verifier proves the caller on the stale value

**Severity:** S1. A false proof: `yo verify` reports `ok` for a function whose
`ensures` is false at run time.

**Status: FIXED** (`v0289/g15b`): a call to a function whose body ends in a `gen`
expression and that has a `&mut` parameter is a `subset-error`.

Found by the second reader of G15b (`v0289/g15b` at `630789675`, finding S1-a).

## Symptom

`f`'s generator writes the caller's `x` through `buf` when its consumer runs it,
after `f` has returned; `f`'s `ensures(buf.* == i32(5))` is true at `f`'s exit.
Each consumer returns -1 at run time (`tmp/fixme.yo`, now
`tests/spec/fixtures/negative/yields-mut-param-generator.yo`):

```yo
pragma(Pragma.Verify);
f :: (
  fn(buf : &mut i32, ensures(buf.* == i32(5), yields(g, v => (v >= i32(0))))) -> (g : Impl(Iterator(Item := i32)))
)({
  buf.* = i32(5);
  gen({ buf }() => {
    buf.* = i32(-1);
    yield(i32(0));
  })
});
use_for :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(x) := i32(0);
  for(f(&mut x), v => {
    invariant(true);
  });
  x
});
use_next :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(x) := i32(0);
  _ := f(&mut x).next();
  x
});
drain :: (fn(it : Impl(Iterator(Item := i32)), ensures(true)) -> unit)({
  mut(g) := it;
  _ := g.next();
});
use_elsewhere :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(x) := i32(0);
  drain(f(&mut x));
  x
});
```

```text
$ yo verify tests/spec/fixtures/negative/yields-mut-param-generator.yo --std-path ./std   # head 630789675
  ok       fn@tests/spec/fixtures/negative/yields-mut-param-generator.yo:7 [verify] — 2 obligation(s) proved
  ok       fn@tests/spec/fixtures/negative/yields-mut-param-generator.yo:15 [verify] — 3 obligation(s) proved
  ok       fn@tests/spec/fixtures/negative/yields-mut-param-generator.yo:22 [verify] — 1 obligation(s) proved
  subset   fn@tests/spec/fixtures/negative/yields-mut-param-generator.yo:28 [verify] — cannot verify: field/method access (outside the V3 core subset)
  ok       fn@tests/spec/fixtures/negative/yields-mut-param-generator.yo:32 [verify] — 1 obligation(s) proved
```

`use_for`, `use_next` and `use_elsewhere` are `ok`. The fixture adds `h`, whose
body binds the same generator before returning it, and `use_bound`, also `ok` at
`630789675`. The last shape is not G15b's
own: with no `yields` clause on `f`, the v0.2.88 seed proves `use_elsewhere` too.

## Root cause

`_callee_call_term` (`src/verifier/vc.yo`) models a call as one step: the
arguments passed to `&mut` parameters are rebound to fresh terms, and the
callee's `ensures` is assumed about them. That is the argument's final state
only if nothing the call hands back can still write it. A function whose body
ends in a `gen` expression hands back a generator that runs at its consumer's
`next`, after the call; capturing a `&mut` parameter, it writes the argument
then. G15b's consumers (`_for_gen_term`, `_gen_next_term`) and any other
function the generator is passed to never rebind the argument again, so the
caller keeps the term the call's `ensures` pinned.

## Fix

A call to a function whose body, as written, ends in a `gen` expression
(`_callee_body_is_gen`, over `has_func_gen_body`: the body a FuncVal carries is
the contract wrapper around it whenever an `ensures` is spliced as an assert, as
`f`'s is under `verify+`, so the definition records it), or whose result is a
generator however it was made (`gen_type_info_of` of the call's type), and that
has a `&mut` parameter (`_first_mut_ref_param`), is outside the subset:
`a call to a generator function with the `&mut` parameter 'buf' (its generator
may write the argument at each `next`, after the call returns, which the walk
does not follow)`. A havoc at each `for` head and `next` would not be enough:
the generator can be passed to another function, or stored, and run there, and
the walk does not follow it. The rule is the call's, so it covers every
consumer, with or without a `yields` clause.

Test: `tests/internal/verifier-negative.test.yo` ("a call to a generator
function with a `&mut` parameter is outside the subset …") over the fixture.
