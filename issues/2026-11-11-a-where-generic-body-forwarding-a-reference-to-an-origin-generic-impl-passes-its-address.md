# A `where`-generic body forwarding a reference to an origin-generic impl passes its address

**Severity:** S2. `via(generic(T), t : &mut T, v : &Rc(X), where(T <: Store))` whose body is `t.put(v)`, called at
`T := Slot(x)` where the impl is `impl(generic(p : Origin), Slot(p), Store(…))`, passes `yo check`, and the C
compiler rejects the specialization: the forwarded `v` is emitted as `&v`, one indirection too many. The same
`via` at a plain struct, and the same forward through a `generic(p : Origin)` function, compile and run.
Pre-existing: v0.2.76 fails the same way.

Found 2026-11-11 by the ownership / borrowing / origin audit
(`plans/backlog/OWNERSHIP_BORROWING_ORIGINS_AUDIT.md` §3 B3). Confirmed on develop `64f33c710`.

## Reproducers

`issues/repros/2026-11-11-a-where-generic-body-forwarding-a-reference-to-an-origin-generic-impl-passes-its-address.yo`
(expects accept, exit 0; replaced 2026-12-23, the first program stopped at E0623 once `.` no longer read through `Rc`):

```yo
{ assert } :: import("std/assert");
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
Pull2 :: trait(Item : Type, pull : (fn(self : &Self) -> Option(Self.Item)));
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(i32, p)));
impl(generic(p : Origin), W(p), Pull2(Item : &(i32, p), pull : (fn(self : &Self) -> Option(&(i32, p)))(.Some(self.r))));
_from :: (fn(generic(E : Type, S : Type), a : &mut Bx(E), s : &S, where(E <: Copy, S <: Pull2(Item := E))) -> unit)({
  match(
    s.pull(),
    .Some(k) => {
      a.v = k;
    },
    .None => ()
  );
});
main :: (fn() -> unit)({
  base := i32(1);
  x := i32(7);
  mut(dst) := Bx(&i32)(v : &base);
  {
    src := W(x)(r : &x);
    _from(&mut dst, &src);
  };
  assert(dst.v.* == i32(7), "read");
});
export(main);
```

```text
$ yo check repro.yo        # accepted
$ yo compile repro.yo -o t
error: incompatible pointer types passing '__yo_t_… **' (aka 'struct …_struct **') to parameter of type
'__yo_t_… *' (aka 'struct …_struct *') [-Wincompatible-pointer-types]
yo: error: compile: C compiler failed (exit 1)
```

Seen on v0.2.91 and on develop `15bbad2141` (2026-12-23). It needs no associated type: with
`T :: trait(pull : (fn(self : &Self) -> Option(i32)))`, `impl(generic(p : Origin), W(p), T(…))` and
`go :: (fn(generic(S : Type), s : &S, where(S <: T)) -> Option(i32))(s.pull())` fails the same way.

The program of 2026-11-11 passed the forwarded parameter `v : &Rc(X)` to `t.put(v)` at `T := Slot(x)`. The emitted specialization of `via`, where `__yo_t_4850…` is `Rc(X)`:

```text
static inline void __yo_fs_3057…(__yo_t_7015…* __yo_v_t, __yo_t_4850…* __yo_v_v) {
  yo_id_9632…(__yo_v_t, (&(__yo_v_v)));      // Slot(p)'s put takes `__yo_t_4850…* __yo_v_v`
}
```

- `…-pos.yo` (positive control): the same `via` and trait at `T := S`, `S` a plain struct with a plain impl; compiles
  and prints `OUT: 3`.

Second reproducer (2026-12-22, seed v0.2.91): the forwarded reference is the RECEIVER, `s : &S` in `s.get()`. The same C
error, with one parameter:

```yo
{ assert } :: import("std/assert");
W :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(i32, p)));
Get :: trait(get : (fn(self : &Self) -> i32));
impl(generic(p : Origin), W(p), Get(get : (fn(self : &Self) -> i32)(self.r.*)));
_g :: (fn(generic(S : Type), s : &S, where(S <: Get)) -> i32)(s.get());
main :: (fn() -> unit)({
  x := i32(7);
  src := W(x)(r : &x);
  assert(_g(&src) == i32(7), "read");
});
export(main);
```

`_g` at a plain struct with a plain impl compiles and runs, whether the member returns `i32`, `Option(i32)` or `Option(&i32)`,
and whether the trait takes a type argument or an associated type; over `W(p)` it fails for `i32` and for
`Option(Self.Item)`. So every generic body that reads an iterator-like source of borrows through `s : &S` is refused by
the C compiler.

The impl need not be generic over an origin: a plain impl whose trait argument is a reference is refused by the C
compiler too (`passing 'P *' to parameter of incompatible type 'P'`: here the receiver has one pointer too many against a
by-value parameter) when the caller binds that argument to a reference with an origin (`e : E` with `E := &(i32, x)`); with `Get(i32)` and `E := i32`
the same program runs.

```yo
{ assert } :: import("std/assert");
P :: struct(v : i32);
Get :: (fn(comptime(E) : Type) -> comptime(Trait))(trait(get : (fn(self : &Self) -> i32)));
impl(P, Get(&i32)(get : (fn(self : &Self) -> i32)(self.v)));
_g :: (fn(generic(S : Type, E : Type), e : E, s : &S, where(S <: Get(E))) -> i32)(s.get());
main :: (fn() -> unit)({
  x := i32(7);
  src := P(v : i32(7));
  assert(_g(&x, &src) == i32(7), "read");
});
export(main);
```

## The family (develop `64f33c710`)

| Shape | Verdict | Correct |
| --- | --- | --- |
| `where(T <: Store)` body `t.put(v)` at `T := Slot(x)`, impl `generic(p : Origin)` over `Slot(p)` | check OK, C compile fails | accept |
| the same `via` at a plain `S` with a plain impl | compiles, `OUT: 3` | accept |
| `via(generic(p : Origin), t : &mut Slot(p), v : &Rc(X))` with body `t.put(v)` | compiles, `OUT: 3` (passes `__yo_v_v`) | accept |
| `s.put(&b)` called directly on the `Slot(x)` | compiles, `OUT: 3` | accept |

## Root cause

Measured boundary: the failure needs both a `where(T <: Trait)` dispatch inside a generic body AND an impl that is
itself generic over an origin parameter. In the emitted C the callee's parameter and the forwarder's parameter
have the same type (`Rc(X)*`), and the call site still applies `&`, so the argument-lowering step judged `v` a value
the parameter must lend, not a reference passed on. Hypothesis: on the trait-dispatch route of a specialized
generic body, the impl method is specialized over `p` (its `FuncVal` comes from the generic impl), and the
argument's recorded type or the parameter slot read for the auto-borrow decision is not the one the emitted
signature uses. Not located further.

This is not the R3 family (`issues/fixed/2026-11-06-a-generic-result-at-t-reference-is-lowered-as-a-projection.md`):
no type parameter is bound to a reference here (`T := Slot(x)`), the result is `unit`, and `v`'s type is a spelled
`&Rc(X)` in both signatures.

## Expected

Accept; `OUT: 3`. A reference parameter forwarded to a reference parameter of the same type is passed as is,
whatever route resolves the callee — as the other three rows already do. (Under `plans/VALUES_BY_DEFAULT.md`
decision 42 `v : &Rc(X)` is a `&`-mode parameter; naming it as the argument of another `&` parameter passes the
same reference on.)

## Test

With the fix: the program and its positive control as cases in a trait-dispatch test (`tests/impl.test.yo`, beside
the `where(T <: Trait)` cases), each compiled and run to `OUT: 3`; add the `generic(p : Origin)` forwarder as a third
case.
