# A fixed-origin impl called through a spelled bound is passed the address of its reference argument

**Severity:** S3 — latent: the emitted C does not compile (a `T**` passed for a `T*`), and since #2215's O7-b fix
the only program that reaches it is E0602 (the fixed-origin reading against a spelled bound is reserved for
COROUTINES Q4). It blocks Q4.

Filed 2026-12-02 by lane v83-coro-s1 (GitHub #2215), seen while running
`tests/origins/unsound/o7b-fixed-origin-impl-spelled-bound.yo` under ASan with the v0.2.82 seed, which still accepts
it.

## Reproducer

`tests/origins/unsound/o7b-fixed-origin-impl-spelled-bound.yo`, compiled with a binary that predates the O7-b check
(the v0.2.82 seed): `yo compile <file> --optimize 2 --sanitize address --allocator system`. The relevant part:

```yo ignore
impl(
  generic(p : Origin),
  Keep(p),
  Resume(&(ArrayList(i64), p))(
    Yield : usize,
    Return : unit,
    resume : (fn(self : &mut Self, arg : &(ArrayList(i64), p)) -> Step(usize, unit))({
      self.kept = .Some(arg);
      .Yielded(arg.len())
    })
  )
);
drive :: (fn(generic(C : Type, q : Origin), c : &mut C, b : &(ArrayList(i64), q), where(C <: Resume(&(ArrayList(i64), q))(Yield := usize, Return := unit))) -> unit)({
  match(c.resume(b), .Yielded(n) => println(`b has ${n}`), .Complete(_) => ());
});
```

## The verbatim error

```text
note: passing argument to parameter '__yo_v_arg' here
 1175 | static inline __yo_t_2696585321399612079 yo_id_13658185321486328993000000(__yo_t_17406515521419483603* __yo_v_self, __yo_t_15359004435073377219* __yo_v_arg);
1 error generated.
yo: error: compile: C compiler failed (exit 1) on tmp/asan/seed-sb.c
```

The call site is `yo_id_13658185321486328993000000(__yo_v_c, (&(__yo_v_b)))`: `b`, already a reference, is passed by
address.

## Root cause (not isolated)

Narrowing: the same `drive` over an impl whose argument origin is elided (`impl(Count, Resume(&ArrayList(i64))(…))`)
compiles and runs, and the fixed-origin impl called on a concrete receiver (`c : &mut Keep(q)`, `c.resume(b)`)
compiles and runs. So only the generic-bound dispatch to a member whose parameter spells the impl's origin
(`arg : &(ArrayList(i64), p)`) re-lends the argument. Unverified guess: the call's parameter mode is read from a slot that, with `p`
unresolved at the bound, is not recognised as the reference type the argument already has.

## Test

None runnable today: the program is E0602 since #2215's fix. When Q4 lands the fixed-origin reading, the row
`o7b-fixed-origin-impl-spelled-bound` turns into the positive control that covers this.
