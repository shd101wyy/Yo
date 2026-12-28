# Parallelism rules

**Status:** DECIDED 2026-09-25 by the parallelism-soundness audit
(`plans/archive/PARALLELISM_SOUNDNESS.md`); **ALL LANDED 2026-09-26.** D10, the `Send`/`Sync`
split, was added on 2026-10-06. D9 was added while
closing that plan. The audit measured D1–D8 as violated on develop `e9b159709`. Each rule's
status line names where it is enforced. A change to a rule is a new decision: record it here,
with its reason.

These rules are what makes the user-facing guarantee in `docs/en-US/THREAD_SAFETY.md` true:

> For every program that compiles without `unsafe(...)` and uses only primitives
> from `std/`, every shared cross-thread mutable access is mediated by a synchronization
> primitive. The program is data-race-free under the C11 memory model.

## D10 — `Send` is a move, `Sync` is sharing

**Status:** LANDED 2026-10-06, Generation A (plans/archive/VALUES_BY_DEFAULT.md §3.8 and decision 38 E,
feat/vbd-send-sync). This amends the marker every rule below names.

The single `Send` marker meant "may be shared across threads". It is split, as in Rust:

- **`Sync`**, today's derivation: copies of the value may be read from several threads at once.
  Plain data, atomic cells and values composed of them are `Sync`; a non-atomic cell is not.
- **`Send`**: the value may be moved to another thread. A value is `Send` iff every component is,
  and it reaches no non-atomic cell. An atomic object is `Send` iff it is `Sync`, because its
  copies share one payload; `Mutex(T)` is `Sync` for `T <: Send`.
- **Raw pointers** are neither, unless a type opts in with `impl(T, Send())` / `impl(T, Sync())`
  under the pragma (std: `Channel`, `Mutex`, `Waker`; `ImmString` and the `std/imm` nodes did too until std/imm was removed 2026-10-09 (maintainer decision); revisit later). The
  atomic-object field check is not run in a pragma'd file, where the opt-in is the audit.
- **`Dyn(Trait)`** is either only through an explicit bound. `dyn(v)` into `Dyn(Trait, Send)`
  checks `v` for `Send`, and for `Sync` too while a `Dyn`'s copies share its payload.
- **Closures**: `Sync` is structural over the captures, and a closure that borrows its captures
  is never `Send`.

What the rules below ask after the split: D1's global must be `Sync` (a global is shared), and its
reach walk runs for a `Sync` closure slot and a `Dyn(Trait, Sync)` too. D4 and D9 judge both
markers. D2 is retired (2026-10-21): no wrapper moves a non-`Send` graph; a non-`Send` value
stays on its thread.

Until V2b gives `String` and the collections unique buffers, they reach a non-atomic cell and are
not `Send`. Moving one is not safe while a copy on the sending thread shares its count.

## D1 — Module-level runtime bindings must be thread-safe

**Status:** LANDED 2026-09-26 (Phase 3): `function_reaches_non_send_global`
(`src/evaluator/effects/mutation_summary.yo`) called from the spawn-boundary capture check, and
the module-global branch of the write/inout rules in `src/evaluator/exprs/assignment.yo`,
joined by two registries (written globals, globals reached from a `Send` closure) so the error
fires on whichever site is evaluated second.

A module-level `name := value` or `(name : T) = value` binding is one static shared by every
thread of the process. In a file without the pragma:

- a closure bound to a `Send` closure type (a `Thread.spawn` body, a pool task, a
  `spawn_blocking` callback — anything coerced to `Impl(Fn(...), Send)` or `Impl(FnOnce(...), Send)`) may not REACH a
  module-level global whose type is not `Send`, directly or through any function it can call:
  a walk over the evaluated closure body and its statically resolved callees (memoized by
  function id and body; a verdict taken under a recursive call to a function still being walked
  is held until that walk finishes, `issues/fixed/d1-reach-memo-caches-a-verdict-taken-inside-a-call-cycle.md`);
  a body defined in std is the audited base for the globals it names, not for the
  calls it makes: its atoms are not judged, but its callees are walked like any other body's,
  because a generic std body calls the user's trait impls on the user's behalf (`xs.contains(&k)`
  runs `K`'s `Eq`, `println(&a)` its `Display`; a std body with no evaluated body to walk, a
  prelude operator's dispatcher or a comptime type constructor, is accounted by the methods its
  AST calls, resolved on the call's operand types;
  `issues/fixed/2026-11-11-the-d1-thread-reach-walk-trusts-every-std-body-including-the-user-impls-a-std-generic-calls.md`).
  A destructor is a function the thread calls wherever a value dies (a scope end, a discarded
  result, the closure's own captures when its environment dies, an element a container frees), and
  none of those is a call in the AST, so the walk accounts for them by type: every value type a
  walked body mentions (each node's type, the function's parameters, a closure's capture struct,
  a `Dyn(..., Send)` payload at `dyn(...)`) may die in it, and each `Drop` nominal that type owns,
  through fields, payloads, elements, tuple components, captures and type arguments but never a
  reference or a raw pointer, has its `drop` walked like a callee. A std `Drop` impl not
  evaluated for the instantiation (a generic one, specialized by codegen) is not walked: std's
  destructors free storage and run their elements' drops, which the type-argument step
  accounts for; a user generic `Drop` impl has the same unevaluated body and cannot be judged, so
  a value of such a type may die on another thread only when its author wrote the type's own
  `Send` claim, `unsafe(impl(generic(T : Type), where(T <: Send), X(T), Send()))` (decided
  2026-12-23): the claim answers for that one `drop` body and for nothing the walk can see, not a
  type argument's `Drop`, a field's, or a `drop` that is not generic. A type that is `Send` by
  structure alone, or that only holds a claimed one, claims nothing
  (`issues/fixed/2026-11-11-the-d1-thread-reach-walk-does-not-see-drop-so-a-value-dropped-on-another-thread-races-on-a-global.md`).
  A `cond` arm's condition and a `match` arm's guard are walked as well as the arm's body
  (`issues/fixed/2026-12-01-the-d1-thread-reach-walk-skips-cond-conditions-and-match-guards.md`). `check`,
  which drops each module's ExprInfo table when the module finishes, takes these verdicts for a
  module's functions before the table goes
  (`issues/fixed/check-cannot-see-function-bodies-from-other-modules.md`).
  A call through a local closure VALUE is followed into the closure's body (its binding keeps
  the `FuncVal`), and a `Dyn(Trait, Send)` value's vtable methods are walked at `dyn(...)`,
  where the concrete impl is known
  (`issues/fixed/d1-reach-walk-does-not-follow-closure-values-or-dyn-calls.md`). Treating every
  unresolvable call as a violation was measured and rejected: it convicts every spawn body that
  calls a captured helper closure. A non-atomic RC
  global (`ArrayList`, `HashMap`, `String`, any `ref(struct)`) therefore stays legal in a
  single-threaded program and for the main thread, but no other thread can touch it: even
  READING a field through such a handle performs reference-count traffic
  (`issues/fixed/std-html-entity-tables-are-non-atomic-globals-read-from-every-thread.md`);
- a VALUE-typed global (a `Send` scalar or struct — the one kind another thread may read) that
  is WRITTEN anywhere — assigned, the root of a field/index store, or bound to an `inout`
  parameter of a callee that may write through it (the D3 mutation-mask decision) — is a mutable
  static (`static mut`), and a `Send`-bound closure may not reach it by the first rule's walk. A
  write alone is a single-threaded global and a reach alone is a shared constant; the pair is
  the race. Each side records itself in a registry keyed by the global's declaration token and
  consults the other's, so evaluation order does not matter and the diagnostic names both
  sites. The reach side consults the writes where a thread closure's reads are PUBLISHED, not
  only where a body is walked: a memoized walk predates later writes
  (`issues/fixed/d1-thread-reach-misses-a-write-recorded-after-a-memoized-walk.md`). Rejected: "a written value global is always an error" — it rejected six flags in the
  compiler's own tree (`g_warnings_enabled`, `g_prof_enabled`, …) that no other thread touches.
  Writes through an atomic-object global are governed by D3.

The diagnostics point at the alternatives: `thread_local(name)` for per-thread state
(`plans/reference/THREAD_LOCAL_STORAGE.md`), an atomic object (`Mutex(T)`, `Arc(T)`, `Atomic*`)
for shared state, or a value with no reference inside for a constant. Pragma'd files keep
today's behaviour and carry the audit burden (std's `std/log.yo` globals are under a mutex;
`std/encoding/html.yo`'s tables are read under a lock). Rejected: "every module-level global
must be `Send`" — it rejects every single-threaded program with a global cache (an Rc-based
collection is never `Send`), the compiler's own tree included. Rationale otherwise: Rust's
`static: Sync` rule.

## D2 — RETIRED 2026-10-21 (was: the isolated-transfer type, its `^` constructor and its deep uniqueness walk)

**RETIRED 2026-10-21:** the type D2 governed was deleted with its `^` constructor, the
`Var.*` introspectors and the runtime uniqueness walk (`plans/archive/MACRO_AND_ISO_REMOVAL.md`
Part A, pulled forward to v0.2.68 by the maintainer). The number stays so the D-numbers cited
across the tree keep their meaning. Yo now follows Rust's thread rule: data that crosses threads
must itself be `Send`, and `Send` is derived purely structurally (D10); an `Rc` graph is
thread-local, and `Rc.try_unwrap` takes the value out of a uniquely held handle. Until V2b's
B8–B11 flips, `String` and the collections are not `Send`, so none of them crosses a thread. The
rule's last text is `git show 3d3546a21:plans/reference/PARALLELISM_RULES.md`.

## D3 — No writes through an atomic object, at every mutation site

**Status:** LANDED 2026-09-26 (Phase 1): `throw_if_write_through_atomic_root` in
`src/evaluator/exprs/assignment.yo`, called from the assignment arm and both argument-binding
sites in `src/evaluator/calls/`.

An expression whose ROOT binding is an atomic object (an `Arc`, a `Mutex`, any
`atomic(ref(...))`) may not, in a file without the pragma, be:

- the target of `=`, whether a field (`a.*.n = v`) or an index (`a.*(0) = v`) — always;
- an argument bound to an `inout(...)` parameter (`bump2(a.*)`), or the receiver of a method
  whose `self` is `inout(self)` (`a.*.bump()`), **when the callee may write through that
  parameter**. `inout` is also Yo's plain by-reference receiver (`Display`, `Hash`,
  `Sender.clone`), so the decision comes from the callee's per-parameter mutation mask
  (`src/evaluator/effects/mutation_summary.yo`: a field/index store, an RC decrement, a
  mutating callee, or anything unresolvable — a MAY-analysis), taken after the specialized
  callee is known. The mask decides for every callee, wherever it is defined: a prelude or std
  mutator (`Option.take`, `ArrayList.push`) writing a place under an `Arc` is the same race as a
  user function doing it, so a callee is not trusted for living in a pragma'd file
  (`issues/fixed/2026-10-15-d3-trusts-every-mutator-defined-in-a-pragma-file-so-std-writes-through-an-arc.md`,
  #1397). std's own internal writes are exempt where they happen, at the pragma'd CALLER
  (`d3_record_inout_place`); `std/sync`'s handles take `self : Self` or `self : &Self`, so none
  reaches this check. The same mask decides D1's `&mut` argument rooted in a module-level global.

`Mutex.with_lock`'s `inout(v)` is a PARAMETER root, not an atomic root, so writes through `v`
stay legal; a local copy `c := a.*` is a value, so `c.bump()` stays legal; `${a.*.n}` and a
read-only `inout(self)` method through an `Arc` stay legal. The diagnostic is the Phase O one,
with "the callee may write through that inout parameter" on the call forms.

## D4 — A closure type is `Send` iff its capture struct is, wherever the question is asked

**Status:** LANDED 2026-09-26 (Phase 4, in the Phase 6 PR): every where-clause path
(`validate_where_constraints_for_call`, and `validate_concrete_type_constraints` /
`apply_single_trait_constraint` / `parse_where_clause_constraints` in
`src/evaluator/types/function.yo`) judges a closure-typed bound by its values. Its last sentence
("a bare `fn` pointer stays `Send`") was superseded by D9.

Rust's auto-trait rule, applied uniformly: at the spawn boundary (already), and when a
`where(T <: Send)` / `where(T <: Acyclic)` is discharged with `T` instantiated from a closure
type (`arc(f)`, `Channel(typeof(f))`, a generic `g(f)`). A bare `fn` pointer is `Acyclic`;
whether it is `Send` is D9's question.

## D9 — A function value is `Send` iff what it captures is and what its code reaches is

**Status:** LANDED 2026-09-26 (closing `plans/archive/PARALLELISM_SOUNDNESS.md`):
`function_value_marker` (`src/evaluator/utils/closure.yo`), reached from `trait_checking.yo`
and `types/function.yo` through `call_function_value_marker` (`src/evaluator/context.yo`).

D1 walks the code a closure LITERAL runs when the literal is created in a `Send` slot. Nothing
walked the code of a function that reached another thread any other way. A named function
passed to `Thread.spawn`; a closure bound first to a plain local, then handed to `arc`, a
`where(T <: Send)` binder or an `Impl(Fn, Send)` parameter; a function stored in a struct and
read back on the thread: each of these ran code that raced on a non-`Send` global, with no
diagnostic (`issues/fixed/function-values-bypass-the-d1-reach-walk.md`). A function type
cannot answer the question, because two functions of one signature share the type and a
closure that captures nothing still runs code.

The rule: **a function value holds `Send` iff its captured state does (D4) and its code reaches
no thread-affine module global (D1's walk). `Acyclic` is D4 alone.** The value decides wherever
the value is known:

- **An argument to an `Impl(..., Send)` parameter:** the argument's value, both call paths,
  before the type-level check.
- **A `where(T <: Send)` binder bound to a function type:** the callee's parameters bound to
  that type, then the closures created against a closure's `Impl(Fn...)` SomeT (a registry
  keyed by the SomeT's id, which a specialization's fresh binder aliases).
- **A variable captured by a `Send` closure:** the captured value.
- **A declared `(f : Impl(Fn(...), Send)) = v` binding:** `v`. A declared marker is not
  re-judged later, so the binding is where a value takes on the promise.
- **`dyn(v)` into `Dyn(Fn(...), Send)`:** `v`. The payload the Dyn shares must also be
  atomically counted, whatever the trait: every copy of a `Dyn(Trait, Send)` retains and
  releases one `data` object from its own thread. `dyn(v)` of a value type boxes it with `arc`
  for a `Send` target (`box` otherwise), a non-atomic reference payload (`dyn(box(v))`) is an
  error, and a Dyn's dup/drop calls the retain/release slots of its vtable, which the payload
  type fills (`issues/fixed/a-send-dyn-shares-a-non-atomic-box-across-threads.md`).

A closure is walked when it is CREATED, with its defining env, in every slot, not only a `Send`
one. The verdict is memoized by function id, so a later judgement that has only the closure's
type reads the verdict taken where the closure's local callees resolve.

Where no value is known, the type decides: a bare `fn(...)` type is **not `Send`**. That covers
a struct field, a collection element, a `Channel(fn() -> unit)` payload, a parameter of bare
`fn` type forwarded on, and a plain local `f := count`, which records no value for a later
capture to judge. Wrap a named function in a capture-free closure instead: `f := () => count()` for a plain local,
`dyn(() => count())`, or `arc(() => count())`. The declared binding `(f : Impl(Fn(...), Send)) = count` is E0601 for a named
function, and `arc(count)` is rejected too, until named functions get their own item types after
decision 43 (`issues/retired/2026-10-17-how-a-named-function-value-carries-send.md`, decided 2026-10-18). This is Swift's rule for plain function types, and it is what closes
the struct route: a function inside a struct lost its identity where it was stored. A closure
`Impl(Fn(...))` type with no value found is judged by what it declares, as before.
`Impl(Fn(...), Send)` is the function type that carries the obligation, discharged where the
value was converted into it.

Within a walked body, a function used as a VALUE (passed along, bound to a local, read from a
module field) is walked as if called: whatever receives it may call it, and that call has no
compile-time callee.

Rejected:

- **"Every function value must be reach-free."** It rejects every single-threaded callback over
  a global, a compiler dispatch table included.
- **A runtime affinity trap on thread-affine globals** (Swift's dynamic isolation checks). It
  is sound, but the compiler would no longer be the gate.

## D5 — `std/sync` primitives trap, never UB

**Status:** LANDED 2026-09-26 (Phase 5): owner records in `Mutex(T)`, `RawMutex` and `Once`
(`std/sync/{mutex,condvar,once}.yo`); the pool's submission lock is process-wide (`std/thread.yo`).

Every lock records its owner thread (`__yo_thread_self()`). In every primitive, on every
platform, the following are a panic with a message naming the API, never undefined behaviour
and never a platform-dependent difference:

- `unlock` by a thread that does not hold the lock;
- `lock` by the thread that already holds it (self-relock);
- `Cond.wait_with(m)` / `wait_timeout_with(m)` without holding `m`, or holding it more than
  once;
- `Once.call_once` / `OnceLock.get_or_init` re-entered from its own initializer.

Recursion on a Windows `CRITICAL_SECTION` is masked by the owner check so that observable
behaviour is identical to POSIX.

## D6 — Calling a runtime extern by name is a safe-mode violation unless the calling file has the pragma

**Status:** LANDED 2026-09-26 (Phase 4): the `gate_is_extern_runtime` check in
`evaluate_function_call` (`src/evaluator/calls/function.yo`), beside the extern-"c" `unsafe(...)`
gate.

Naming or importing an extern (its type flows through `std`'s wrappers) stays legal. CALLING a
runtime extern — any `extern` whose language is not `"c"`, i.e. the `__yo_*` entry points
`std/sys/externs.yo` exports — BY NAME (the callee is a bare identifier, as a destructured import
binds it, or a field of a module value) outside `unsafe(...)` is an error (E1001), as an
extern `"c"` call is; this closes the re-export route
(`issues/fixed/safe-code-reaches-pragmad-runtime-externs-through-std-sys-externs.md`).

A dot-access callee stays legal: `io.await`, `io.async`, `io.spawn` are extern-bound FIELDS of
the `Io` value, std's sanctioned async surface. Rejected: "every extern call" — it rejects every
async program for exactly that reason. Compiler-synthesized code (`auto-generated://`) is exempt,
as for the `unsafe(...)` gate.

## D7 — A loop never observes `live_wakers == 0` while a post it will receive is in flight

**Status:** LANDED 2026-09-26 (Phase 6): `__yo_waker_consume_release`, the loop's `visitors`
count and `__yo_async_loop_quiesce` in `src/codegen/async/runtime_core.yo`.

The foreign `Waker` release decrements the owner's `live_wakers` in the OWNER's drain, after the
post has been consumed, never on the releasing thread before the post; the drain checks for a
pending release both before and after it marks the token off the inbox, so a release that lost
the `queued` race is still consumed. And because a poster's notify necessarily happens after it
unlocks the owner (the Linux notify takes that lock), every thread that touches a FOREIGN loop —
a poster, a `blocking_end` — registers itself in the loop's `visitors` count while the loop is
provably alive, and the loop's thread waits for that count to drain before tearing the loop
down. Together this keeps a spawned thread's loop alive until every cross-thread message
addressed to it has been processed and every foreign thread is done touching it.

"Provably alive" is decided by the ORDER of the writes. A foreign release registers its visit
before it publishes `release_pending`: once the flag is visible, a drain already working on the
token (a wake the same thread posted earlier) may consume the release at its second check and
exit, so a visit registered after the store can land on the freed `_Thread_local` loop
(amended 2026-10-09,
`issues/fixed/a-foreign-waker-release-registers-its-visit-after-publishing-the-release.md`).

The thread the program body runs on is the exception: `main` ends without waiting for a detached
thread that still holds a waker. Its loop therefore has static storage, not thread-local, and the
thread-exit release closes the loop under its lock before the last drain of the inbox. A post that
finds the loop closed links nothing (amended 2026-12-28,
`issues/fixed/2026-12-28-a-waker-released-after-the-main-thread-ended-writes-into-its-freed-loop.md`;
test: `tests/async/wake-after-main.test.yo`).

## D8 — Closures may not capture second-class bindings

**Status:** LANDED 2026-09-26 (Phase 4): the rule already existed in
`_check_anon_fn_captures` (`src/evaluator/values/anonymous_function.yo`); what landed is that its
rejection is flagged on the flow-violation channel (`_raise_capture_rejection`), so the enclosing
definition re-raises it instead of its definition-time trial swallowing it.

A closure that captures an `inout(...)` or `ref(...)` parameter, or any control-bound value, is
a compile error at the capture token. This is `plans/reference/MEMORY_SAFETY.md` Phase B's rule
restated as an evaluator check; it is what makes `Mutex.with_lock`'s `inout(v)` unable to
escape the critical section. Before the fix the check fired inside the enclosing closure's
trial evaluation, which swallowed it: `yo check` was green and codegen died on the hollowed
body (`issues/fixed/a-closure-capturing-an-inout-lock-body-parameter-passes-check.md`).
