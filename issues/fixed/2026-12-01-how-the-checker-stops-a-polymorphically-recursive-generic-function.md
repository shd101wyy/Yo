# How should the checker stop a polymorphically recursive generic function?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-01 by lane v83-cg3 while fixing
`issues/fixed/2026-11-11-a-self-recursive-generic-function-crashes-the-checker-with-unbounded-specialization.md`.

## The question

Yo monomorphizes: every instantiation of a generic function is minted as its own specialization when a
call first needs it, and its body is evaluated then. A recursive call at the SAME instantiation now refers
to the specialization in progress (the fix above). A recursive call at a GROWING instantiation cannot:

```yo ignore
grow :: (fn(generic(T : Type), n : usize, v : T) -> usize)(
  cond((n == usize(0)) => usize(0), true => grow(n - usize(1), Option(T).Some(v)))
);
main :: (fn() -> unit)({
  _r := grow(usize(3), i32(5));
});
```

`grow` at `T := i32` needs `grow` at `Option(i32)`, which needs `Option(Option(i32))`, and so on. Each
instantiation is new, so the mint recurses until the evaluator's stack runs out (a SIGSEGV with no
diagnostic, the crash the issue above reported for the monomorphic case). The program has no finite
monomorphization, so it must be rejected; the question is how and with what message.

## How other compilers handle it

- **Rust** type-checks `grow` (polymorphic recursion is legal in its type system) and fails during
  monomorphization: `error: reached the recursion limit while instantiating `grow::<Option<Option<…>>>``,
  with a note pointing at the function. The limit is the crate's `recursion_limit` (default 128).
- **Zig** has, to our knowledge, no dedicated instantiation limit; the only bound is the comptime branch
  quota (`@setEvalBranchQuota`, default 1000), which counts backward branches during comptime evaluation
  rather than instantiations.
- Languages with a uniform representation (Haskell with a signature, OCaml with explicit polymorphic
  annotations, Swift's runtime generics) accept polymorphic recursion because they never monomorphize; that
  route is closed to Yo, which emits one C function per instantiation.

## Options

1. **A per-function instantiation depth limit** (Rust's shape). When the mint is asked for a new
   specialization of `f` while N specializations of `f` are already in progress on the specializing stack,
   it raises a diagnosed error at the call: "reached the specialization limit (N) while instantiating
   `grow` with T = Option(Option(…(i32)))", noting the first and the last few instantiations of the chain.
   It catches mutual polymorphic recursion too (each function's own count grows), needs no analysis of how
   the type arguments change, and a comptime-value recursion that terminates (`generic(N : usize)` counting
   down) passes as long as it stays under N.
2. **A polymorphic-recursion check**: reject at the first recursive call whose type arguments strictly
   contain the in-progress instantiation's (`Option(T)` over `T`). It reports at once, without minting N
   copies, but it is a heuristic: growth through a type function, a value generic or a mutual cycle of
   different functions escapes it, so option 1 is needed behind it anyway.
3. **Both**: the check for the common direct shape (an immediate, precise message), the limit as the
   backstop.

## Recommendation

Option 1, with N = 128 (Rust's default) counted per original function on the existing
`currently_specializing_function_stack`, and no user knob until a program needs one. It is one check in
`create_specialized_function_inline` beside the in-progress guard, it is total (no shape escapes it), and
its message can name the growing instantiation, which is what a user needs to see. The mint's frames are
large at `-O0` (a 1 GiB main stack held about 20,000 nested mints in the reported crash), so 128 leaves a
wide margin. A new error code goes with it (`yo explain`, both doc languages). Option 2 can be added later
if users meet the limit's message on the direct shape and want it earlier.

## Decision 2026-12-02 (Fable, `cg3` ruling 3): option 1, N = 128, no knob

Landed by lane v83-cg3r. Option 2 is not planned. `create_specialization_at_call`
(`src/evaluator/calls/helper.yo`) keeps a stack of the call-site specializations in progress (original
function, instantiation, call token); a call that would nest the 129th specialization of one original function
is the new E1106 `E_SPECIALIZATION_DEPTH` (comptime band: an evaluation limit), at the recursive call:

```text
error[E1106]: specializing `grow` is 128 instantiations deep without reaching one already in progress
note: first: `grow` with T := i32
note: now:   `grow` with T := Option(Option(Option(…)))
help: recurse at the same `T`, or erase the growing part (`Box(Dyn(Tr))`); a compile-time count deeper than 128 belongs in a run-time parameter
```

Types print elided below depth 3. The per-level "instantiated here" notes are not added to E1106: its two notes
name the chain's ends. A chain that hit the limit fails at once wherever a probe re-enters it, so a caller that
swallows E1106 and retries does not descend the 128 levels again. `YO_DEBUG_SPECDEPTH=1` prints every call-site
specialization with its depth.

Tests: `tests/generic-instantiation-compat.test.yo`, "a recursion at a growing instantiation is E1106; a countdown
from 100 runs" (a growing value binder `up(generic(N + 1), …)`, a mutual `f`/`g` pair, a `generic(N : usize)`
countdown from 100 accepted and run), and the cli-case `a-growing-polymorphic-recursion-is-e1106` for the
rendering. The ruling's type-growing `grow` is counted the same way but does not reach depth 128 in practice: its
definition-time check nests `Option` over the abstract `T`, whose cost doubles per level, filed as
`issues/2026-12-02-a-type-nested-over-a-type-variable-costs-time-exponential-in-its-depth.md` (S2), whose fix adds
the `grow` case.

The sibling this limit does not cover, unbounded compile-time *function* recursion, is filed as
`issues/fixed/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md` (S2).
