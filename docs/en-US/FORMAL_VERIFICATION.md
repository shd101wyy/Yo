# Formal Verification

Yo has a compile-time verifier in the Dafny/SPARK tradition: functions
annotated with contracts (and **unannotated** functions too) are
symbolically executed and their proof obligations are discharged by the
pinned [Z3](https://github.com/Z3Prover/z3) SMT solver. A proof
replaces runtime checks; a refutation is a compile error with a concrete
counter-example. `yo check`, `yo compile`, `yo build` and `yo verify` each
prove the modules they are pointed at, with no flag and no pragma
([Which modules are proved](#which-modules-are-proved)).

```bash
# Verify a file (or directory) — non-zero exit if anything fails
yo verify ./src/my_spec.yo

# Full detail for one function (substring match on the fn@path:line id)
yo verify ./src/my_spec.yo --explain abs

# JSON report
yo verify ./src/my_spec.yo --format json
```

## Contracts

Contracts are builtin calls in the function signature. The return value
is named by the label in `-> (name : T)` — there is no magic `result`
identifier.

```yo
abs_i32 :: (fn(x : i32, requires(x >= i32(-2147483647)), ensures(r >= i32(0))) -> (r : i32))(
  if(x < i32(0), i32(0) - x, x)
);

safe_div :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(r == (x / y))) -> (r : i32))(
  x / y
);
```

`abs_i32` needs its `requires`: `i32(0) - x` has no non-negative result at
`x = i32(-2147483648)`, and the verifier models the emitted C exactly. Drop
the precondition and `yo verify` refutes the `ensures` with
`counter-example: x = #x80000000`.

Verification is **modular** (the Dafny model):

| Site | `requires(P)` | `ensures(E)` |
| --- | --- | --- |
| The function's own file | **assumed** on entry | **proved** on every exit path |
| Any call site | **proved** under the caller's path condition | **assumed** after the call |

A caller never opens the callee's body — it reads only the signature. A
function in a module the command does not prove (std, a dependency) still
carries usable contracts at the call sites it proves; only its own body goes
unproved.

A clause means what it means where it is **declared**, at every one of those
sites. It may name the function's parameters, its result label, its
`generic(...)` binders and those of the enclosing `impl`, `Self`, and whatever
the declaring module binds. A constant or a function of the same name in the
calling module, or in the module that implements the trait, is never read
instead, and a name the declaring scope does not bind is E0401.

A function declared by `extern(...)` or `c_include(...)` has no body, so it
carries no contract: a `requires`, `ensures`, `decreases` or `assumed()` there
is E0947, because nothing would check it. The Yo function that calls the
declaration inside `unsafe(...)` states the contract, and its `ensures` is
asserted at every return.

What a call may change besides its result is its **frame**, and the frame
of a call is its `&mut` arguments. An argument passed to a `&mut`
parameter, and a list argument whose parameter the contract relates with
`old(...)`, are rebound to the callee's post-call value. Every other value
the caller owns or borrows keeps what the walk knew before the call: a
value has one owner, so a callee that is not passed it cannot reach it.
The ways around that are outside the subset: a walked body does not read a
module-level global, a call through a closure or a function value is not
walked, and a `&mut` argument must be a plain name. A value reached without
a `&mut` argument — a cell's payload, a closure's `&mut` capture, a
by-value holder whose type carries an origin — is not rebound, and that is
sound only while each stays outside the subset; bringing one in must extend
the frame to it (a by-value parameter whose type carries an origin,
`type_carries_origin`; a closure's captured places).

The rebinding describes a `&mut` argument at the callee's exit, so a call
whose result may keep that borrow is a subset error: the result's origin
names the `&mut` parameter (`-> Writer(buf)`, `-> &mut(i32, buf)`), elides
it (the union of the reference parameters), or the result holds an opaque
`Impl(...)` value. A write through the result after the call returns
reaches the argument, and the walk does not follow it. A result that keeps
only another parameter's borrow (`-> &(i32, s)`) does not stop the call
(`issues/fixed/2026-12-14-the-verifier-pins-a-mut-argument-whose-borrow-a-non-generator-result-carries-past-the-call.md`).

### Trait contracts (variance + inheritance)

A trait method may carry contracts in its signature, and an `impl`
method may declare its own for the same method. The pair is checked
against each other at impl registration:

| Obligation | Direction | Why |
| --- | --- | --- |
| `trait.requires ⇒ impl.requires` | contravariant | a dispatch caller proves only the trait's precondition, so the impl may weaken it but never strengthen |
| `impl.ensures ⇒ trait.ensures` | covariant | the trait's promise is the floor, so the impl may strengthen it but never weaken |

```yo
ClampBound :: trait(
  get : (
    fn(self : Self, i : i32, requires(i >= i32(0)), ensures(result >= i)) -> (result : i32)
  )
);

// PROVES: requires weakened to i >= -1, ensures strengthened to result == i.
get_impl :: (
  fn(self : i32, i : i32, requires(i >= i32(-1)), ensures(result == i)) -> (result : i32)
)(i);

impl(
  i32,
  ClampBound(
    get : get_impl
  )
);
```

An `impl` method written as a function literal and declaring **no**
contracts of its own **inherits** the trait method's — they are registered
onto the method value like declared ones, spelled with the method's own
parameter names and return label (the trait's i-th parameter is the method's
i-th). The method's body asserts them at run time like declared ones, on
entry and on every return, so a call through the trait, a `Dyn` or a generic
bound checks them too; its own verify task proves them against its body (a
proof that needs the inherited `requires` genuinely fails without it). A
method written as a closure literal and a trait's `?=` default inherit the
same way. A named function bound to the member does not inherit: as
`get_impl` above, it declares the contract itself, and the variance
obligations check that contract against the trait's. Binding a named
function that declares none is an error (E0633), because nothing would check
the member's contract.
The variance obligations register as a synthetic
`impl-variance@module:row:label` verify task — one assert per
implication, over the impl's parameters with the return label as one
extra symbolic value — and run through the ordinary pipeline. The impl's
predicates must use the trait's parameter and label spellings; a
mismatch is reported as an unbound name at the obligation. An impl that
strengthens the precondition is refuted with the dispatch
counter-example (`i = 0` for the twin of the example above).

### Observers: a contract about a handler's state

A trait whose contract speaks about the state behind `self` names that state
through an **observer**: a member with a `self : &Self` receiver, no `&mut`
parameter, a result and no `requires` or `ensures`, which a clause of a member
of the same trait reads. A clause of a function bounded by the trait may read
an observer, and does not make one.

```yo
Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

twice :: (fn(c : &mut i64, requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});
```

- **On a concrete receiver an observer means its body** in that type's
  `impl`: `count` on `i64` is `self.*`. `tick`'s own task proves the
  `ensures` it inherits through it (a `tick` that adds two is refuted), and
  `twice` proves its `ensures` from `tick`'s contract: the `&mut` receiver is
  a fresh term after each call, and `old(...)` reads the term before it.
- **Each implementation of an observer has a `logic` function's form**: one
  expression with a value on every path, with no loop, no assignment, no
  `return`, no `panic` and no `unsafe(...)`, that reads no module-level `mut`
  binding and calls only what a specification may call: operators, field
  reads, `logic` functions, the list reads `len`, `is_empty` and `get`,
  observers, and functions without a contract whose bodies pass the same
  check, transitively (E0637, whether or not the module is proved). That is what makes the observer
  a function of its receiver. A `&Self` member that no clause of the trait
  reads is not an observer, and its implementations are not restricted.
- **An observer runs**: a clause that reads one is asserted at run time like
  any other clause, whether the call is direct or through a generic bound.
- **Through a type variable or a trait object an observer is a function of
  the receiver**, and nothing else is known of it: equal receiver terms give
  equal values. A generic performer is proved from the members' contracts
  alone, for every implementation:

  ```yo
  twice :: (
    fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) ->
      unit
  )({
    c.tick();
    c.tick();
  });
  ```

  A performer that claims more (`+ 3` for two calls) is refuted. A
  contract-free member that no clause of its trait reads is not an observer,
  and a clause that reads it through a bound is outside the subset.

### Generic functions

A **generic** function's contracts discharge at its call sites — the
Dafny modular model again: the generic body is verified once, abstractly
(`T` is an opaque sort that is passed through; `==`, `!=` and every other
operator over `T` are outside that scope, because an instance's `Eq` need be
neither reflexive, as at `f64`, nor a function of its operands alone, as
through a shared cell), and every monomorphized call site
**proves** the generic's `requires` against the caller's path condition
and **assumes** its `ensures` over a fresh result term. Two pieces of
machinery make that work: the specialization re-keys the contract
tables onto the specialized function id, and the call site evaluates
the signature predicates at the **concrete** argument types (at the
generic's own definition the predicates cannot be evaluated — operators
over the type variable have no comptime impl — so the caller-side
evaluation is what gives the verifier typed predicate nodes).

```yo
pick :: (
  fn(generic(T : Type), flag : bool, a : T, b : T, where(T <: Eq(T)), ensures((result == a) || (result == b))) -> (result : T)
)(if(flag, a, b));

// pick's own body is checked at run time: its ensures compares two values of
// T. The caller's post-condition is proved THROUGH pick's ensures, evaluated
// at i32.
caller :: (fn(ensures((r == i32(1)) || (r == i32(2)))) -> (r : i32))(
  pick(true, i32(1), i32(2))
);
```

A caller that violates the generic's `requires` (passing `flag = false`
to a `requires(flag)` callee) is refuted at the call site with a
counter-example.

Inside the generic body, a method its bound provides is the trait's member,
the same for every instantiation. A call of one whose trait declares a
contract is proved against that contract, once: the body proves the member's
`requires` with the member's parameters bound to the arguments, rebinds each
argument the member may write (a `&mut` parameter, the receiver included) to
a fresh term, and assumes the member's `ensures` over a fresh result. No
implementation is read; each `impl` answers for its own body in its own
tasks. A call on a trait object (`&Dyn(Tr)`, `&mut Dyn(Tr)`), whose value is
opaque, is the same call:

```yo
Clock :: trait(
  now : (fn(self : &Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);

deadline :: (
  fn(generic(C : Type), clock : &C, floor : i64, where(C <: Clock), requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64)
)(clock.now(floor));

deadline_dyn :: (fn(clock : &Dyn(Clock), floor : i64, requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64))(
  clock.now(floor)
);
```

A body that claims more than the member's `ensures` gives, or calls it
outside its `requires`, is refuted in its own task, whatever the
implementation. A member whose trait declares no contract is outside the
subset at such a call, unless it is an observer (§Observers).

A generic function's clause is evaluated at the function's own types. One
that does not evaluate there (it reads a member no bound of the type
variable provides) is not dropped: the function is reported outside the
subset with the error, whatever its other clauses prove.

### Loop invariants

A `while` loop is verified through an invariant. A loop's clauses are
arguments in its head, between the condition and the body: `invariant(...)`
takes comma-separated predicates, and `decreases(M)` may follow it with one
measure:

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0), n <= i32(1000)),
    ensures(r == ((n * (n + i32(1))) / i32(2)))
  ) -> (r : i32)
)({
  mut(i) := i32(0);
  mut(acc) := i32(0);
  while(
    i < n,
    invariant(i >= i32(0), i <= n, acc == ((i * (i + i32(1))) / i32(2))),
    decreases(n - i),
    {
      i = (i + i32(1));
      acc = (acc + i);
    }
  );
  acc
});
```

The head has one shape, `while(cond, [step,] [invariant(...),]
[decreases(M),] body)`: each clause is written at most once, `invariant`
comes before `decreases`, and the body is the last argument. A clause is not
a statement: an `invariant(...)` or a loop's `decreases(...)` inside a body
is a compile error that shows the head form. A `while` with a step takes its
clauses after the step, and such a loop is a subset error for the verifier.
`yo fmt` keeps a head written on one line on one line, and writes a head
that is broken across lines with one argument per line.

The verifier proves the invariant on entry (`loop-invariant-entry`). It then
**havocs** every variable the body assigns, here `i` and `acc`: each becomes
a fresh value about which nothing is known except the invariant and the loop
condition. It walks the body once over that state and proves the invariant
again (`loop-invariant-iterate`). After the loop it knows only
`invariant && !(i < n)`. A variable the loop never assigns, such as `n`,
keeps its facts. So the invariant must state everything the post-condition
needs about the loop's variables: `i <= n` is what turns `!(i < n)` into
`i == n`.

`decreases(n - i)` adds `loop-variant-nonneg` and `loop-variant-decreases`.
Without it the loop still verifies, but its termination is not proved.

A too-weak invariant usually shows up as a **refuted** post-condition, not as
a loop error. Drop the `acc` conjunct above and the run reports:

```
    fn@sum_to.yo:7/ensures#0: REFUTED  counter-example: __yo_hv2_acc = #xffffffff, __yo_hv2_i = #x00000000, n = #x00000000
```

The `__yo_hv<N>_<name>` bindings are the havoced loop state: values the
invariant allows but the loop never reaches. A model over them points at
the invariant, not at the code. An invariant that fails on entry or is not
preserved refutes `loop-invariant-entry` or `loop-invariant-iterate`
instead. When the missing fact sits under a quantifier or in non-linear
arithmetic, the solver answers `unknown` and the obligation is
**`unproven`** rather than refuted (the copy loop in §Verified `for` loops
does this when it calls std's `push`); the fix is the same. The
`n <= i32(1000)` bound is part of the claim: drop it and the iterate step
is refuted with an overflowing `acc`.

### Lexicographic measures

`decreases(M1, M2, ...)` is a lexicographic measure (ATS's `.<m, n>.`): each
recursive call must lower `M1`, or keep `M1` and lower `M2`, and so on.
Every component must be a non-negative integer on entry. It proves recursions
no single measure can, such as a call that lowers `i` while it resets `j`:

```yo
walk :: (fn(i : u32, j : u32, decreases(i, j)) -> u32)(
  cond(
    ((i == u32(0)) && (j == u32(0))) => u32(0),
    (j == u32(0)) => walk(i - u32(1), u32(100)),
    true => walk(i, j - u32(1))
  )
);
```

The verifier encodes the tuple as the bit-vector concatenation of its
components, so the step obligation is a single unsigned comparison. A `while`
loop's `decreases(M)` still takes one measure.

### Mutual recursion

Mutually recursive functions terminate when every member carries
`decreases(M)` and every call **between clique members** proves the
callee's measure at the actuals strictly below the caller's current
measure — one shared well-founded domain (lexicographic measures included, when every member's measure has the same components). The
cliques are derived automatically from the task set's call graph, so an
edge without a decrease (passing `n` unchanged) is refuted:

```yo
is_even :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), true, is_odd(n - i32(1)))
);
is_odd :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), false, is_even(n - i32(1)))
);
```

### Lemmas: proofs by induction

Z3 does no induction. A property of a recursive `logic` function that needs it,
such as "two lists that agree on `[0, n)` have the same members there", stays
`unknown` until you prove it once as a **lemma**, `lemma(...)`: a function that
returns `unit` and carries an `ensures` (ATS's `prfun`, Dafny's `lemma`).

```yo
member :: logic(
  (fn(xs : ArrayList(i32), n : usize, v : i32, decreases(n)) -> bool)(
    cond(
      (n == usize(0)) => false,
      true => (member(xs, n - usize(1), v) || (xs(n - usize(1)) == v))
    )
  )
);

member_frame :: lemma(
  (
    fn(
      a : ArrayList(i32),
      b : ArrayList(i32),
      n : usize,
      v : i32,
      requires(n <= a.len(), n <= b.len(), forall(i : usize, (i < n) ==> (a(i) == b(i)))),
      ensures(member(a, n, v) == member(b, n, v)),
      decreases(n)
    ) -> unit
  )(
    cond(
      (n == usize(0)) => (),
      true => member_frame(a, b, n - usize(1), v)
    )
  )
);
```

The lemma's own report proves its body by induction over `decreases`. The
recursive call proves that the measure drops and that its `requires` hold, then
assumes its `ensures`; that assumption is the induction hypothesis.

To use a lemma, call it as a ghost statement, `ghost(member_frame(xs, out,
xs.len(), v));`. The call proves the lemma's `requires` at those arguments and
assumes its `ensures` from then on. A false lemma is not proved, and a use
whose `requires` does not hold is refuted.

A lemma is a proof step. Executable code calls it only as that statement. A
lemma body and a law's proof block (§Laws) are proofs already, so they call it
bare, as the recursive call above does. A specification cannot call a lemma:
cite it in a proof before the fact is needed (§What erased code may call).

A function used in specifications is a **logic function**, `logic(...)`, and it
is total. Its body is its meaning: one expression with a value on every path,
which a use inlines, or reads through the definitional axiom when it recurses.
It has a value (a claim is a lemma), and it takes no `requires` (guard the body
with `cond(...)`, as `member` does at `n == 0`), no `ensures` (state the
property as a lemma) and no `assumed()`; each of these, and a loop, an
assignment, `panic`, `assert` or `return` in its body, is `E0930`. An index or a division in it is the logic's operation, defined
everywhere, so it owes no obligation: `member` reads unspecified elements
when `n > xs.len()`. A logic function that does not recurse claims nothing and
has no report; a recursive one owes only its termination, proved from its
body's own guards.

A lemma's body is a proof, and a proof ends normally on every path: `panic`
and an early `return` are `E0930` (an impossible case is `assert(false)`), and
each `while` in it needs `decreases(...)`. A lemma must claim something, so it
has an `ensures`. An axiom is a lemma marked `assumed()`, and its body is `()`.

A lemma returns `unit`, or what it found: a labelled ghost value, which its
`ensures` names. A use binds the value, `ghost(k := half_witness(x));`, proves
the lemma's `requires` and learns its `ensures` about `k`:

```yo
half_witness :: lemma(
  (fn(x : u32, requires((x % u32(2)) == u32(0)), ensures((k + k) == x)) -> (k : u32))(x / u32(2))
);
```

A lemma never runs, so it has no run-time fallback. An unproven function
keeps its run-time assert; an unproven lemma leaves nothing behind, so it
fails the run, as an unproven law does
([No fallback, no pass](#no-fallback-no-pass)). A proof whose path carries the
`ensures` of a lemma the run did not prove is capped at `unproven` ("rests on
the lemma …"), and the function keeps its own run-time assert. A verification
report names each form by
its id: `fn@<file>:<row>`, `lemma@<file>:<row>`, and `logic@<file>:<row>` for a
recursive logic function.

### Sequences over lists: `seq_of`

`seq_of(xs)` is an `ArrayList(T)`'s elements as a ghost Seq. `seq_append`,
`seq_len` and `seq_nth` work on it, so ATS's `append` property is one line:

```yo
append :: (
  fn(
    a : ArrayList(i32),
    b : ArrayList(i32),
    requires((a.len() + b.len()) >= a.len()),
    ensures(seq_of(r) == seq_append(seq_of(a), seq_of(b)))
  ) -> (r : ArrayList(i32))
)({ ... });
```

A list-backed Seq stays in the list domain, a contents array plus a length.
Equality between two lists, or two list-backed Seqs, is extensional: the
lengths are equal and every element below the length is equal. Z3's own `Seq`
theory leaves this goal `unknown`; over arrays it proves. Mixing a list-backed
Seq with a literal one (`seq_append(seq_of(xs), seq_unit(x))`) is a subset
error.

`ArrayList.push`'s contract states the new element and keeps the old ones.
The clause quantifies, so it is proof-only and never runs as an assert. That
is what lets a copy loop's `forall(k, (k < i) ==> (out(k) == xs(k)))`
invariant prove.

### Verified `for` loops: `produced`

A `for` over an `ArrayList` variable verifies like a `while` over a ghost
index. Its `invariant(...)` clause is written in the head, between the
source and the binder, and `produced(xs)` in it names the elements consumed
so far: `xs` cut at that index, as in Creusot. The copy loop needs no index
of its own:

```yo
{ ArrayList } :: import("std/collections/array-list");

copy :: (fn(xs : &ArrayList(i32), ensures(seq_of(r) == seq_of(xs.*))) -> (r : ArrayList(i32)))({
  mut(out) := ArrayList(i32).new();
  for(&xs.*, invariant(out == produced(xs.*)), x => {
    out.push(x.*);
  });
  out
});
```

`copy` proves: std's `push` states the element it appends and that the
old ones stay (§Sequences over lists), which is exactly what the invariant
needs.

`produced(xs).len() <= xs.len()` is an implicit invariant. `break` exits
with the state at the break. `continue` still consumes the element, so the
invariant is proved with one more element produced. The invariant is
optional: a list `for` owes no invariant, index or `decreases` obligation of
its own (an `ensures` that needs a fact about what the loop built still needs
the invariant that states it). `invariant(...)` is the one clause a `for`
takes: it owes no measure, and `decreases(...)` in its head is a compile
error. The clause is typed with the binder's names in scope, so it may name
what `x =>` binds; a name in it that the binder and the enclosing scope both
bind is E0949, and the fix is to rename one of them. The read walk `for(&xs, x => …)` verifies the
same way, the element read as `x.*`. A body that changes the list it walks,
the in-place form `for(&mut xs, x => …)`, and a `for` over a range, a map or
any iterator other than a list variable or a call to a generator (§A
generator's items: `yields`, whose `for` needs an `invariant(...)` clause) are
subset errors for now; `for` stays beside `while`, and the verifier's walk of
more sources is planned (`plans/backlog/VERIFIED_FOR_LOOPS.md`).

### Two lists: `distinct`

The list model gives each name its own list, and it does not use the
borrow rules to tell two lists apart. A body that mutates one of two list
parameters of the same type (a `&mut ArrayList(T)` beside a
`&ArrayList(T)` or a second `&mut`) is a subset error unless the requires
states `distinct` for the pair. `distinct` takes the lists, so a reference
parameter is written with its star:

```yo
{ ArrayList } :: import("std/collections/array-list");

append_all :: (
  fn(
    src : &ArrayList(i32),
    dst : &mut ArrayList(i32),
    requires(distinct(src.*, dst.*), (dst.len() + src.len()) >= dst.len()),
    ensures(dst.len() == (old(dst.len()) + src.len()))
  ) -> unit
)({
  mut(j) := usize(0);
  while(j < src.len(), invariant(j <= src.len(), dst.len() == (old(dst.len()) + j)), {
    dst.push(src(j));
    j = (j + usize(1));
  });
});
```

A call proves it from where its two arguments came from. They must be
different names, and neither may be bound from an existing list. One of
them must be a fresh `ArrayList(T).new()` local, or the caller's own
requires must state `distinct` for the pair. Passing one list as both is
a compile error before the verifier runs (`append_all(&xs, &mut xs)` is
E0910). `distinct` is legal only in a `requires`, and it is never checked
at runtime.

### A generator's items: `yields`

`yields(g, v => P)` in an `ensures` states that every item the function's
labelled result `g` returns satisfies `P`. `v` names one item; `P` reads it and
the parameters the generator captures as themselves, and anything else through
`old(...)`, which is taken once when the function is called:

```yo
below :: (
  fn(limit : &mut i32, ensures(yields(g, v => ((v >= i32(0)) && (v < old(limit.*)))))) -> (g : Impl(Iterator(Item := i32)))
)(
  gen({ limit }() => {
    mut(i) := i32(0);
    while(i < limit.*, {
      yield(i);
      i = (i + i32(1));
    });
  })
);
```

Whether or not its module is proved, the clause is an assert at each `yield`, and at the `.Err`
item a `try` yields; `--proved-checks erase` removes only a proved `ensures`
assert, never a `yields` one. The assert runs before the item is yielded, so a
clause over an item that is not `Copy` reads it through a borrow:
`yields(g, r => match(&r, .Ok(d) => (d.* <= i32(9)), .Err(_) => true))`. The
clause is checked in the generator the function's body ends in, after any
statements before it. A clause that nothing would check is E0948: one inside a
larger expression (`ensures(A && yields(...))`; write `ensures(A, yields(...))`),
one that cannot run (a `forall`, `exists` or `logic` call), and one on a body
that returns before its `gen` expression. So is a clause that reads a `&mut`
parameter without `old(...)`, or a parameter the generator does not capture as
itself: `{ n }`, `{ &n }` and `{ n : n }` capture the parameter `n`, while a
capture named `n` that holds another value (`{ n : m }`) is not the parameter
the clause is about.

In a module a command proves, the verifier proves the clause at both ends of
the item:

- **The producer** owes `P[e/v]` at each `yield(e)` — and at each `.Err` item
  a `try` yields — as an obligation named `yields#K@row:col`, `K` being the
  clause's index among the `ensures`. The item is a declared constant
  `__yo_yield_item<n>` equal to `e`, so a counter-example names it. The
  generator's body is walked in the function's state: a `yield` leaves the
  verifier's state unchanged, because the places a generator borrows are
  frozen while it lives and nothing else reaches its locals (so there is no
  `yield requires`, `plans/backlog/GENERATORS.md` §7), and a `return` in the
  generator ends it and owes nothing. `P` reads each parameter as the call
  began with it, which is what the consumer binds it to.
- **The consumer** assumes `P[x/v]` at the head of each iteration of
  `for(f(args), x => …)` over a call to the generator (or over a name that
  holds one) and in the `.Some(x)` arm of a `next`. A `for` over a generator
  needs an `invariant(...)` clause — without one it is a `subset-error` —
  because each iteration's item is a fresh constant: the loop is the havoc
  rule over the iterator it desugared to, with an implicit `break` at the
  head (the generator may run out at any item). `f(args).next()` is a fresh
  value of the `Option` datatype, so `.None` stays reachable.

Each of these is a `subset-error`, never an assumption nothing proves:

- a `yields` clause on a hand-written iterator's result (a body that does not
  end in a `gen` expression), and a `for` or a `next()` over such a result: no
  `yield` owes its clause;
- a call to a generator function with a `&mut` parameter, such as `below`
  above: its generator may write the argument at each `next`, after the call
  returns, wherever it is consumed, and the call's `ensures` describes the
  argument only at the function's exit;
- a clause carried through an adapter or a `Dyn`.

§7 of `plans/backlog/GENERATORS.md` lists the rest of that day-one boundary.

### A coroutine's steps: `accepts`, `yields`, `completes`

A function that returns a `coro` states what each step does with three clauses
in the `ensures` of its labelled result: `accepts(c, a => P)` (each resume's
argument), `yields(c, (a, v) => P)` (each value a resume yields) and
`completes(c, (a, r) => P)` (the result the body ends with), `a` being the
argument of the resume the step belongs to
([GENERATORS.md](./GENERATORS.md#contracts-per-step-accepts-yields-completes)).

```yo
exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000)))), yields(c, (a, v) => (v == (a * i64(2)))), completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);
```

- Each clause is an assert where its step happens, whether or not the module is proved: `accepts`
  where each resume enters, `yields` before each `yield`, `completes` before
  each `return`, at the body's end and at a failed `try`. Under `--proved-checks erase`
  a proved `yields` or `completes` assert leaves the body; an `accepts` check stays, as
  a `requires` entry guard does.
- In a module the command proves, the verifier walks the `coro` body (CV-1b): the
  first resume's argument is a fresh constant assumed to meet every `accepts`,
  each `yield(e)` owes every `yields` clause of `e` and the argument in hand and
  binds the next argument fresh, and each `return`, failed `try` and the body's
  end owe every `completes` clause. A consumer's `c.resume(a)` owes each
  `accepts` clause of `a` (a coroutine passed to another call owes them of an
  arbitrary argument), and its result carries the state's clauses from the resume
  on. A `coro` body with no clause is outside the subset, and a `resume` on a
  coroutine the function did not create stays outside it. After a completed
  coroutine, `resume` is a run-time trap that is never erased.
- The forms are E0948: a clause that is part of a larger predicate, on a
  function whose body does not end in the `coro` expression, on a
  hand-written coroutine (state its contract on `resume`), or reading a
  `&mut` argument or an owned one without `old(...)`.

### Pure functions in specs

A function with no contracts whose body the verifier can express, which
changes none of its arguments and calls no function with a contract, is
transparent: a spec may call it, and the call means its body. So `ensures(r == sq(x))` proves for `r = x * x` with
`sq :: (fn(x : i32) -> i32)(x * x)`, without restating `sq` as a `logic` function.
A recursive one is transparent only with `decreases(...)`: its own task
proves that the measure drops, so its definition terminates. Any other
function stays opaque, and the subset error names the missing property
("not spec-transparent: it changes an argument", "... its body is outside
the verifier subset (...)", "... it calls itself without decreases(...)",
"... it calls 'f', which has a contract", "... its body can panic",
"... its body has a loop").

### What erased code may call

Specifications and proofs never run. Codegen erases them, and a proved
`ensures` loses its run-time check too. So they have call rules of their own,
which the evaluator checks in every module:

| Context | Where |
| --- | --- |
| specification | a `requires`, `ensures`, `invariant` or `decreases` clause; a `logic` function body; the right-hand side of `ghost(name := e)`; an `assert` in a module the command proves; a law's clauses |
| proof | a lemma body; a `ghost(...)` statement; a law's proof block |

| Callee | from executable code | from a specification | from a proof |
| --- | --- | --- | --- |
| a `logic` function | no | yes | yes |
| a lemma | only as `ghost(lemma(args));` | no | yes |
| a function with a contract | yes | no, except in a law's clauses | no |
| a function with no contract | yes | yes: the call means its body | yes |

A function with a contract is correct only for runs that return: one that never
returns satisfies every `ensures`. Code that runs and reaches such a call never
gets past it. Erased code that assumed the `ensures` would go on from a fact no
run established, so a specification or a proof calls a `logic` function, or a
function with no contract. A law's clauses are the exception: they state a
claim about contracts, and nothing can cite a law. Each violation is `E0928`.

`ghost(...)` takes a ghost binding, `ghost(name := e)`, or a proof step,
`ghost(lemma(args))`. Anything else is `E0929`: the statement is erased, so a
step such as `ghost(xs.push(v))` would let the verifier prove a length the
program never has. A ghost binding names one value and is never assigned:
`ghost(g = e)` and `ghost(mut(g) := e)` are `E0929`, and a new value takes a new
name. A value that changes across a loop is stated by an `invariant` over the
loop's variables, or by a `logic` function of them. Inside a specification or a proof the code is already ghost, and
`ghost(...)` there is `E0929` too.

### std's trusted contracts: `assumed()`

std's `ArrayList` core operations (`new`, `with_capacity`, `push`,
`insert`, `remove`, `swap_remove`, `swap`, `drain`, `assume_init`) carry
contracts marked `assumed()`. (`get` and `pop` need none: the verifier
models them directly.) The verifier never walks those bodies.
Their contracts are trusted: every caller's proof uses them, and they run as
asserts wherever a clause is runtime-checkable. A wrong clause therefore
aborts the std test suite instead of slipping through.

This is a decision, not a gap waiting to be filled. Proving the bodies needs
a raw-buffer model (capacity, an initialized prefix, element ownership), and
that is weeks of verifier work for code that already has edge-case tests.
The bodies stay trusted until a std bug is traced to a wrong `assumed()`
clause (`issues/fixed/verified-unsafe-std-needs-a-raw-buffer-model.md`).

### What a proof rests on

A caller's proof assumes its callee's `ensures`, and a run proves only some
callees: an `assumed()` contract is trusted, a contracted body the walk cannot
enter is `runtime-checked` (its clauses are asserts at every return), a callee
may end `unproven`, and a function of a dependency (std included) is never
proved by its consumer. A contract no input can meet would prove every
obligation after a call to it. So for every contract the run does not prove,
the verifier asks the solver two satisfiability questions, and reports what
each proof used:

- **The contract probe.** For every contracted function the run does not
  prove, one query asks whether some input meets its `requires` and
  parameter refinements while some result meets its `ensures`. If none can,
  the function's outcome is `contradictory`, a failure.
- **The call probe.** After each call to a callee that did not end `ok`, one
  query asks whether the caller's path is still satisfiable with the callee's
  `ensures` added. If it is not, but was before the call, the contract
  contradicts what the caller knows. Every obligation proved on that path
  proved nothing: its verdict is `infeasible`, its function's outcome is
  `infeasible`, and the function keeps its runtime assert. A path that was
  already unsatisfiable before the call is dead code, and the probe says
  `dead-path` without failing anything. A call to a callee that ended `ok`
  needs no probe: its `ensures` is proved.
- **What `ok` rests on.** An `ok` line names the `assumed()` contracts its
  proofs used (`rests on assumed: …`) and the contracts the run did not prove
  (`rests on run-time checked: …`): those on a proved obligation's path, and,
  through each callee proved in the same run, the ones that callee's proofs
  used.

```yo
oracle :: (fn(x : i32, ensures(r > x, r < x), assumed()) -> (r : i32))(x);

bad :: (fn(x : i32, ensures(r == i32(42))) -> (r : i32))(oracle(x));
```

```text
  contradictory  fn@main.yo:0 [verify+] — its contract is unsatisfiable: no input meets its requires while a result meets its ensures, so every proof that uses it is void
  infeasible  fn@main.yo:2 [verify+]
    fn@main.yo:2/ensures#0: INFEASIBLE  proved only because the unproved contract of fn@main.yo:0 makes the path infeasible
    fn@main.yo:2/feasible@3:58: INFEASIBLE after the call to fn@main.yo:0: its unproved ensures contradict the facts the path held before the call
    rests on assumed: fn@main.yo:0
```

With a satisfiable contract, `ensures(r > x)` alone, `oracle` reports
`assumed … ; contract satisfiable`, and a caller that returns `oracle(x)`
under `ensures(r > x)` reports
`ok … — 1 obligation(s) proved; rests on assumed: fn@main.yo:0`.

The same holds without `assumed()`: give `oracle` a body the walk cannot enter
(a `for` over a range) and the contradictory contract is found the same way,
while a satisfiable one makes `oracle` `runtime-checked` and its caller
`ok … ; rests on run-time checked: fn@main.yo:0`.

### Refinement types — `refine(T, p)`

`refine(T, p)` annotates "a `T` that satisfies the predicate `p`". The
annotation evaluates to `T` — erased, zero runtime cost; values bind,
dispatch and lower exactly as the plain type — while the refinement
rides the function's signature. The predicate is a one-parameter
`logic` function; the verifier discharges it modularly — a function
**assumes** the refinement of every refined parameter at entry, and
every call site **proves** a `refine#N` obligation for the argument it
passes:

```yo
non_zero :: logic((fn(x : i32) -> bool)(x != i32(0)));

// No manual `requires` needed: the divisor obligation proves from the
// assumed refinement of `denom`.
safe_div :: (fn(num : i32, denom : refine(i32, non_zero)) -> (r : i32))(num / denom);

// The caller proves `refine#1` (x != 0) under its own requires.
caller :: (fn(x : i32, requires(x != i32(0))) -> (r : i32))(safe_div(i32(7), x));
```

A caller that cannot prove the predicate is refuted with a
counter-example (`d = 0`), while the callee stays verified — one bad
caller does not poison the callee. `refine(T)` with no predicate is a
bare alias carrying no obligation. The refinement can be spelled
inline in the parameter annotation or through a NAMED alias —
`NonZeroI32 :: refine(i32, non_zero)` then `d : NonZeroI32` (the alias
binds the refinement type itself).

**The std/spec families are real refinements.** `NonZero(T)`,
`Bounded(T, lo, hi)`, `Positive(T)`, `Even(T)`, … attach concrete
predicates by spelling the predicate ghost INSIDE the alias body — the
alias's comptime parameters are in scope at ghost creation, so each
`NonZero(i32)` evaluation creates a fully concrete predicate. Each family
and its gate declare the bound their predicate needs: `NonZero`, `Positive`,
`Negative`, `NonNegative`, `NonPositive`, `Even` and `Odd` take
`where(T <: Integer)`, and `Bounded` takes `where(T <: (Comptime, Ord(T)))`,
so `Positive(bool)` or `Positive(f64)` is E0602 at the use:

```yo
NonZero :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)(x.* != T.from_int_literal(0)))));
```

Composition — `refine(refine(T, p), q)` — acts as the conjunction: the
verifier assumes/proves every predicate in the chain (the type itself
stays nested-distinct). Values are constructed through the runtime
gates — `check_non_zero(x)` / `check_bounded(x, lo, hi)` return
`Option(Refined)` — or the trusted casts `unchecked_non_zero(x)` /
`unchecked(p, x)` (pair with `pragma(Pragma.AllowUnsafe)`). A
comptime-returning function requires all parameters comptime, so the
general wrapper spells its predicate parameter `comptime(p)`; a
comptime predicate can never be *called* at runtime, which is why the
family gates spell their predicates inline rather than taking the ghost
as a runtime value.

**Literal arguments fold — no solver involved.** When the argument of a
refined parameter is a literal (`takes_nz(i32(5))`), the `refine#N`
obligation is constant-folded at emission: the predicate over literals
(`5 != 0`) evaluates to a boolean, and the verdict is recorded without
an SMT call (the summary counts it as `folded`, never as a query).
Folding is conservative — division/remainder (whose zero divisor IS the
AoRTE obligation under proof) and shifts beyond the operand width stay
symbolic.

**Editor integration.** The LSP shows a function's contracts on hover —
requires/ensures clauses, the return label, a `logic` or `lemma` marker
for spec-only functions. Counter-examples
surface as ordinary diagnostics when a verify run refutes an
obligation; per-function verdicts are a `yo verify --explain` query, not
a hover computation (they need the solver).

## Which modules are proved

A module is either proved by the command at hand or not. One rule decides
which, with no pragma (and one whole-command opt-out, `yo compile
--no-verify`, noted below):

| Command | Proves |
| --- | --- |
| `yo check <file\|dir>` | each file it checks |
| `yo compile <entry>` | its entry file |
| `yo build` | every module of the package it builds: each module under the package root (the directory of the nearest `yo.toml`) that is not std, not a dependency, and not inside a nested package with its own `yo.toml` |
| `yo verify <path>` | what it is pointed at |

A module no command proves (std, a dependency, an imported module outside the
targets) is not proved by its consumer: its contracts are the consumer's
assumptions, and they run as asserts.

`yo compile --no-verify` is the one opt-out: it records nothing as a
verification target, so nothing is proved and every contract keeps its runtime
assert. The test runner (`yo test`) passes it to every batch compile, because
the runner checks runtime behavior; `check`, `build` and `verify` have no such
flag.

A test file (`*.test.yo`) is run, not proved: under `check`, `compile` and
`build` only its `law`, `lemma` and `logic` definitions are proved, and its
`test(...)` bodies and helper functions run. `yo verify <file>` proves
everything in the file it is pointed at.

Every proved function ends with one outcome, and the outcome alone decides
whether the run passes:

| Outcome | Meaning | Passes? |
| --- | --- | --- |
| `ok` | every obligation proved | yes |
| `runtime-checked` | a function with a contract whose body the verifier cannot enter (outside the verifiable subset): every clause is asserted at run time, and a caller that proves through it says `rests on run-time checked: <id>` | yes |
| `assumed` | an `assumed()` contract: trusted, its body never walked | yes |
| `outside-subset` | a function with no contract whose body the verifier cannot enter: nothing was promised | yes |
| `unproven` | the solver answered `unknown`: the budget ran out, or a fact the goal needs is missing | yes: the runtime check stays |
| `infeasible` | a proof holds only because a contract the run did not prove contradicts the facts at its call (§What a proof rests on) | yes: the runtime check stays |
| `solver-error` | the solver could not run or answered with an error | yes: the runtime check stays |
| `contradictory` | a contract that no input satisfies | no |
| `refuted` | the solver found a counter-example | no |
| `subset-error` | the function owes a proof that nothing checks at run time, and the verifier cannot enter its body (`cannot verify: <construct>`) | no |
| `load-error` | the function's body did not type-check when its module loaded (`the body did not load`): nothing runs it, contracted or not | no |

An `unproven`, `infeasible` or `solver-error` function's line is followed by
`(not proved: the runtime check stays)`. What has no runtime check fails unless
it is `ok`: a `law`, a `lemma`, a recursive `logic` function's termination, a
trait-variance obligation, and a clause that cannot run
([No fallback, no pass](#no-fallback-no-pass)); an `assumed()` lemma is the
exception, because it is trusted. A refuted automatic obligation
of a function with no contract keeps its guard and passes
([Automatic obligations](#automatic-obligations-aorte)).

Proving removes no runtime check. Each `requires` is asserted at entry and
each `ensures` at every exit, proved or not; a check the verifier proved
leaves the binary only when the build asks for it with `--proved-checks erase`
([Checks a proof removes](#checks-a-proof-removes---proved-checks)). A
`requires` keeps its entry check even then, because a caller the verifier
never sees (outside the subset, an exported symbol's foreign caller, a call
through a function value) proves nothing.

A clause that cannot run is proof-only and never becomes an assert: one that
quantifies, uses `==>` or a std/spec ghost collection
(`seq_*`, `seq_of`, `ms_*`, `set_*`, `str_bytes`), uses `distinct`, or calls
a `logic` function. Nothing is spliced into a `logic` function or a `lemma`,
which never run.

### No fallback, no pass

A claim in a proved module is proved or checked at run time, never neither.
A proof that has no run-time check to fall back to must succeed:

- a `law` and a `lemma`, which never run;
- the termination (`decreases`) of a recursive `logic` function, which never
  runs either;
- every written `decreases` measure, of a recursive function or of a loop:
  nothing checks termination at run time, so a measure that is not proved,
  or a body with one that the walk cannot enter, fails;
- an `ensures` clause that cannot run (above): no assert was spliced for it;
- a call's obligation for its callee's `requires` when nothing checks that
  clause at the callee's entry: the clause cannot run, or the callee is a
  `lemma`;
- an impl's contract against its trait's (the `impl-variance@` report): no
  run-time check compares them;
- a coroutine's `yields` or `completes` clause that cannot run: no check is
  spliced at its sites. Such a clause is accepted only in a module the
  command proves, which fails unless the verifier proves it at every site;
  in a module no command proves (a test file under `yo test`, a dependency)
  it is E0948, as an `accepts` clause that cannot run is anywhere.

Each fails the run when it is not `ok`: `unproven`, `infeasible`,
`solver-error`, or a body the walk cannot enter (`subset-error`). A function whose body the
walk cannot enter owes the calls in it all the same: a call there to a
callee whose `requires` nothing checks fails the function, as an `ensures`
that cannot run does. An `ensures` that cannot run fails only when it is the
clause that did not prove: a function whose unproved clause runs keeps that
clause's assert and passes with the note
`(not proved: the runtime check stays)`, and an unproved call to a
callee whose `requires` runs keeps the callee's entry assert. The report says
why instead: `(no run-time fallback: a lemma never runs, so it fails unless
proved)`, and the JSON entry carries `"no_fallback"` (`law`, `variance`,
`lemma`, `logic`, `decreases`, `ensures#N`, `yields#N`, `completes#N`, or
`requires#N@row:col` for the call at `row:col`). An `assumed()` lemma, an
axiom, is the one exception: it is trusted and counted as `assumed`.

The rule binds a run that has a solver. Without one nothing is proved, and
`check`, `compile` and `build` pass with the one line that says so
([The solver](#the-solver)); a solver-less `yo build` proves nothing and
keeps every runtime check. `--require-solver` fails such a run instead: CI
passes it to `check ./std` (the verify job) and `check ./src` (spec-src), the
two jobs that gate the spec baselines.

A run-time `ensures` is checked on every exit: on the body's value and on
each `return(...)` that leaves the function (a `return` inside a nested
function or closure literal leaves that literal and is not one of them).
A `return(...)` that `try(...)` puts in the body counts as written there.
These are all of a function's exits ([One kind of exit](#one-kind-of-exit)).
A body whose every path returns never reaches its end, so it has no value to
check: its `return`s are its only exits. A function that returns a reference
(`-> (r : &T)`, `-> (r : &mut T)`) is checked the same way: `r` is the
reference it returns, so a clause reads the value through it (`r.* > 0`), and
a clause may read the parameters the result points into.

The verifier proves the `ensures` at the same exits: at the body's value
(obligation `ensures#N`) and at each `return(v)` with `v` as the result
(`ensures#N@row:col`, the position of the `return`). A path that returns
does not continue, so the code after a branch that returns is walked only
where that branch was not taken, and a body whose every path returns owes
nothing at its end. `try(expr)` is a `match` whose failure arm returns, so
a function using it is proved the same way. Under `--proved-checks erase`, an
`ensures` clause's asserts are left out only when every exit's obligation for
it proved.

## One kind of exit

A function leaves only through its own `return`, and `try(...)` is one: its
failure arm is a `return` written in the function's body. There is no other
way out, so a caller receives exactly the value the function returned, and
the `ensures` checked (or proved) at each exit covers every value any caller
can receive. A caller's proof may rely on it.

That is why a failure is a `Result` value. The `ensures` describes the `Err`
like any other result, so a contract can say what a failure means, and a
wrong recovery is refuted with a counter-example instead of leaving the
proof:

```yo
Odd :: enum(Odd);
derive(Odd, Copy, Clone);

half :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q == (x / i32(2))), .Err(_) => ((x % i32(2)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)(
  cond(
    ((x % i32(2)) != i32(0)) => .Err(.Odd),
    true => .Ok(x / i32(2))
  )
);

// The first failure is passed on by `try`, a `return` in this body,
// so it owes this `ensures` too.
quarter :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q <= x), .Err(_) => ((x % i32(4)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)({
  a := try(half(x));
  half(a)
});
```

It is also why a handler passed as a parameter cannot end its caller: a
handler is a value whose operations are called and return
([CAPABILITIES.md](./CAPABILITIES.md#handlers)). An operation that cannot
answer returns a `Result`, and the function passes it on with `try`, through
its own `return`. A `panic` ends the process and hands no value to anyone.

## Laws: claims stated outside the code

A contract lives in the function it constrains, which means the code's author
also owns its specification. A **law** is the other half: a claim written
*about* code, in a file the implementation does not touch.

```yo
{ abs_value } :: import("./math.yo");

// LAW: doubling an absolute value over the contracted domain stays non-negative.
abs_doubles_nonneg :: law(
  fn(
    x : i64,
    requires((x > i64(-1000)) && (x < i64(1000))),
    ensures((abs_value(x) + abs_value(x)) >= i64(0))
  ) -> unit
);
```

The argument is a function **type** with contract clauses and no body. Its
`ensures` predicates are the obligations; its `requires` are assumed on entry
and are what discharge the callees' own `requires` at each call site. A law
evaluates to `unit`, so `name :: law(...)` binds unit and codegen emits nothing.

The callee may live in another file, as here: the documented `spec/`
layout keeps laws apart from the code they are about.

**A law is proved from the callee's contract, never from its body.** That is the
point, and it is also the constraint: if `abs_value` promises only
`ensures(r >= 0)`, the law above cannot be proved, because two values known only
to be non-negative can overflow when added. The upper bound in the callee's
`ensures` is what makes the claim provable. A law failing this way is usually
telling you the contract is weaker than you thought.

Rules, each of which is a compile error rather than a silent pass:

| rejected | why |
| --- | --- |
| a non-`unit` return | a law has no value; its claim belongs in `ensures(...)` |
| no `ensures(...)` | a law that claims nothing would report a vacuous pass |
| `assumed()` | it would let the claim pass without being proved |
| `decreases(...)` | a law has no recursion to measure |
| a named alias instead of a written-out `fn(...)` type | its clauses cannot be scanned, so a hidden `assumed()` would be ignored |

A law's clauses are the one specification that may call a function with a
contract (§What erased code may call). A specification cannot call a lemma, so a
law that needs one takes a **proof block**, an optional second argument over the
law's parameters:

```yo
same_members :: law(fn(
  a : &ArrayList(i32),
  b : &ArrayList(i32),
  v : i32,
  requires(a.len() == b.len(), forall(i : usize, (i < a.len()) ==> (a(i) == b(i)))),
  ensures(member(a, a.len(), v) == member(b, b.len(), v))
) -> unit, {
  member_frame(a, b, a.len(), v);
});
```

The block is a proof: the lemma is called bare, its `requires` is proved under
the law's `requires`, and its `ensures` is assumed before the law's `ensures`
are proved.

Laws are reported under their own `law@<file>:<row>:<column>` id, so two laws on
one line stay distinct:

```
  ok       law@spec/math_laws.yo:8:21 [verify+] — 3 obligation(s) proved
  refuted  law@spec/math_laws.yo:16:19 [verify+]
    law@spec/math_laws.yo:16:19/ensures#0: REFUTED  counter-example: x = #x0000000000000000
```

### The convention: a `spec/` directory the humans own

Nothing in the compiler knows what a "law file" is — this is a convention, and
it is the point of the feature. It waits on the same-file limitation above (a
law in `spec/` imports its callee, so today it reports a subset error):

1. Keep laws in `spec/`, written by the people who decide what the software must
   do. The implementation may not edit them.
2. Gate them with `yo verify ./spec`: a law fails unless it is proved, so a
   run cannot pass on a claim nobody discharged
   ([A gate for laws](#a-gate-for-laws-yo-verify-spec)).
3. Add `spec/` to CODEOWNERS if your host supports it.

Nothing runs a law, so it has no runtime assert to fall back to: a law that is
not `ok` (`unproven`, `infeasible`, `solver-error`) fails the run.

In a module the command does not prove (a dependency, an imported module
outside the targets) a law is an accepted no-op marker, so another package's
specification text never breaks its consumer's build. Note the consequence: a
law's predicates are name-resolved only where its module is proved, so a law
referring to something that does not exist is caught by the command that
proves its file (`yo check`, `yo build` or `yo verify` on it), not by a
consumer.

## A gate for laws: `yo verify ./spec`

A function passes when it reports `runtime-checked`, `assumed` or
`outside-subset` ([Which modules are proved](#which-modules-are-proved)). That
is right for adopting verification gradually, and it means a green exit code
says nothing about coverage: an agent editing the code can add `assumed()`,
drop an `ensures`, or push a body out of the subset, and the run stays green.
A law cannot go green that way. It may not be `assumed()`, and nothing runs
it, so it fails unless it is proved. Gate a `spec/` directory of laws with:

```bash
yo verify ./spec
```

A green run means every claim in it is discharged. The run also exits 1 when
the target holds no function at all (a mistyped path, a file with no
function). A run whose every function is `outside-subset`, `assumed` or
vacuous exits 0 — the lenient default keeps runtime checks — so read the
summary's `covered` count and, where the package has a baseline file, the
`unspecified` count instead.

### Reading the report

`vacuous` is not an outcome. It marks an `ok` function that generated no
obligation at all: no `ensures`, no `assert`, no divisor, shift or index
guard. Nothing was proved because nothing was asked. The report line reads
`ok … — no obligations`, the JSON entry carries `"vacuous": true`, and it
passes. Watch the summary's `(N of the ok vacuous; M of T functions covered, K inside the subset)`
counts instead (`covered` is `ok` and not vacuous).

`yo check` and `yo compile` print no line for a function that has no contract
of its own and nothing the verifier checks in its body: an `outside-subset`
function, or an `ok` with no obligation at all (a guard the verifier could not
prove is not "nothing", so it is still reported). `yo verify` lists every
function, in the text report and in `--format json`.

Every run ends with a summary line — counts for all ten outcomes (zeros
included, so it is greppable), how many of the `ok` results were
*vacuous* (they discharged no obligation at all), the `unspecified`
functions and those in the baseline (§Written specs), the `trivial`,
`unprobed` and `restated` clauses, the `transparent`, `by trait` and
`observers` counts, the guards kept for a refuted domain, the number of solver
queries with the cache hit rate, how many obligations were discharged by
constant folding (no solver), the queries the satisfiability probes sent,
and the wall time:

```
verify: 2 ok, 0 runtime-checked, 1 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error, 0 load-error (1 of the ok vacuous; 1 of 3 functions covered, 2 inside the subset; 0 unspecified, 0 in the baseline: 0 debt, 0 waived; 0 trivial, 0 unprobed, 1 restated; 0 transparent, 0 by trait, 0 observers; 0 guards kept) — 3 queries, 2 cached (66%), 1 folded, 2 probe queries (1 cached), 46 ms
```

`--format json` carries the same numbers under a `summary` object:

```json
"summary": { "total": 3, "ok": 2, "runtime-checked": 0, "assumed": 1,
             "outside-subset": 0, "unproven": 0, "infeasible": 0,
             "contradictory": 0, "refuted": 0, "solver-error": 0,
             "subset-error": 0, "load-error": 0, "vacuous": 1, "covered": 1, "inside_subset": 2,
             "trivial": 0,
             "unprobed": 0, "restated": 1, "unspecified": 0,
             "baseline_debt": 0, "baseline_waived": 0, "transparent": 0,
             "by_trait": 0, "observers": 0, "guarded": 0, "queries": 3,
             "cached": 2, "folded": 1, "probe_queries": 2,
             "probe_cached": 1, "elapsed_ms": 46 }
```

Each function entry (`functions[]`) carries `fn_id`, `mode`, `outcome`,
`vacuous`, `subset_construct`/`subset_source`, and its `obligations[]` —
one object per obligation with `name`, `verdict` (`proved` / `refuted` /
`unproven` / `solver-error` / `infeasible`, the last with an
`infeasible_by` naming the `assumed()` function), `cached`, `folded`, `goal` (the obligation
rendered as SMT-LIB — what the solver was asked), and `model` (the
counter-example bindings, `refuted` only), and `site`. An obligation that
discharges a runtime guard (`divisor-nonzero`, `shift-in-width`,
`index-in-bounds`) names it: `"site": {"module", "row", "column", "class"}`,
1-based like the guard's own `(at file:row:col)` message. Contract, loop and
assert obligations have `"site": null`. Names are unique within a function: a
guard obligation carries its position (`…/divisor-nonzero@12:9`), and a name
that repeats anyway (two calls of one callee's `requires#0`) gets `~2`, `~3`,
… in walk order. Under `--elision` the report also lists the overflow
obligations (`div-no-overflow`, `no-overflow`, `neg-no-overflow`), each with
`"elision_only": true`; they never change a function's `outcome` or `vacuous`.
Two more fields say what the proofs rest on (§What a proof rests on):
`assumes`, the sorted ids of the `assumed()` functions whose contracts the
function's proofs used, and `probes[]`, one object per probe with `name`,
`kind` (`contract-sat` / `call-feasible` / `ensures-trivial` /
`requires-sat`), `callee`, `result` (`sat` / `unsat` / `dead-path` /
`unknown` / `solver-error` / `outside-subset`; for `ensures-trivial`, `unsat`
means the clause holds for any body), `detail`, `queries` and `cached`.
`trivial` lists the function's trivial clauses (`ensures#N (<why>)`), and
`unprobed` and `restated` count its clauses of those kinds (§A trivial
`ensures`).

`--explain <pattern>` narrows the report to functions whose id matches
(a substring of the id — ids are `fn@<file>:<row>` / `law@<file>:<row>:<col>`,
so match the file path or `file:line`; a bare function NAME matches nothing,
the name is not part of the id) and forces the
detailed rendering: every obligation lists its verdict AND its goal
term, for `ok` functions too — the VC set of a verified function is
inspectable, not just the failures:

```
  ok  fn@src/my_spec.yo:12 [verify+]
    fn@src/my_spec.yo:12/refine#1: PROVED (folded)
      goal: (not (= (_ bv5 32) (_ bv0 32)))
```

### A trivial `ensures`

An `ensures` that holds for any body claims nothing about the function, and
it is `trivial`. Every written clause of a function that runs (a `logic`
function, a `lemma` and a `law` are specification and are not read this way)
is checked from the signature alone, so a body outside the subset changes
nothing:

- **By shape, with no solver:** a clause that names neither the result nor a
  `&mut` parameter is trivial. `ensures(x > 0)` on an `x : i32` parameter
  only repeats what the caller passed.
- **By the probe:** otherwise the `ensures-trivial` probe asks the solver to
  prove the clause under the `requires`, with the result and every parameter
  the function may change left free. Proved means it holds for any body:
  `ensures((r > 0) || (r <= 0))` is trivial. When the `requires` themselves
  admit no input, the function is `contradictory` instead.

A trivial clause is a warning, printed under the function's line
(`warning: ensures#0 (holds for any body): a trivial ensures claims nothing
about the function`). It fails the function, even an `ok` one, only in a
package that has a `spec-baseline.tsv` that does not name the function
(§Written specs). The probes run at the small budget, are never
escalated, and their cache keys hold no body, so only a contract edit
re-solves them.

Two more counts are reported and never fail anything: `unprobed`, a clause
the probe cannot encode (it names a value outside the subset, such as a
float), and `restated`, a clause `r == e` where `e` is, as written, the
expression the body yields. A restated clause is not trivial, but it says
nothing a reader of the body does not already have.

### Written specs

Every function with a body is specified, one of four ways:

- **by a contract:** at least one `ensures` clause that is not trivial, and
  that the solver proves or that is asserted at every return;
- **by its definition:** it has no contract and a caller's proof can read its
  body as its meaning (`transparent`: the body is in the subset with no loop
  and no panic, and changes no argument);
- **by its trait:** a trait `impl` member or a trait's default inherits the
  trait's contract (an observer's body is checked as its definition, E0637);
- **as specification:** a `logic` function, a `lemma`, a `law`.

It owes nothing when it is a test file's, `main`, a closure or a function
bound inside a body, when it has no value to state (a `unit`,
`Result(unit, E)` or `Option(unit)` result and no `&mut` parameter), or when
its result is suspended (a future, a generator, a coroutine). Any other
function is `unspecified`, a generic one included: its contract is stated
over its bounds once, on its definition. Each report's JSON carries the
function's `name`, its `module` and its `spec_class`, and the summary counts
`unspecified`, `transparent`, `by trait` and `observers`.

**The baseline file.** A package that has a `spec-baseline.tsv` beside its
`yo.toml` (std: in the std root) is under the rule: an `unspecified` function,
or one with a trivial clause, that no line of the file names fails `check`,
`compile`, `build` and `verify`. One line per function,
`<module>⇥<name>[⇥<reason>]`: the module relative to the package root, the
function's qualified name (`f`, `Type.method`), and a reason for a waiver; a
line without one is debt. A `*` name covers every function of the module,
and a module ending in `/` every module under that directory, so one line
waives a directory of test fixtures. `yo verify <path> --write-baseline`
writes the file from a run, keeping the reasons and the `*` lines it already
holds. The file may only shrink.

```text
src/parser.yo	Parser.peek
src/token.yo	is_operator_char	a byte classifier: the table is its spec
tests/	*	test programs and verifier fixtures: each states only what its test needs
```

## Automatic obligations (AoRTE)

In a module a command proves, the verifier proves things **no contract
asked for**, on every function:

- every `/` and `%`: the divisor is non-zero;
- every `<<`/`>>`: the shift amount is within the operand width.

Index bounds join them as slices enter the subset. This catches the
classic bounds/divide-by-zero bug class on completely unannotated code:

```yo
// No contract, and still a finding: y = 0 divides by zero.
divide_bugged :: (fn(x : i32, y : i32) -> (r : i32))(x / y);
```

A function with no contract (no `requires`, no `ensures`, no refined
parameter; a `decreases` is an obligation, not a contract) is not failed for it: "some caller could pass a bad value"
is not a bug in that function. Its runtime guard stays, and the report names
the site, the counter-example and the `requires` that would let the solver
prove the guard away:

```text
  ok       fn@src/math.yo:1 [verify+] — 0 obligation(s) proved; 1 guard(s) kept for a refuted domain
    fn@src/math.yo:1/divisor-nonzero@2:56: REFUTED  counter-example: y = #x00000000 (guard kept at run time; state the domain with requires(y != i32(0)))
```

A function that writes any contract has said what its callers may pass, so a
refuted automatic obligation there fails. Give `divide_bugged` a
`requires(x > i32(0))` and the same obligation is refuted:

```text
  refuted  fn@src/math.yo:1 [verify+]
    fn@src/math.yo:1/divisor-nonzero@2:78: REFUTED  counter-example: x = #x00000001, y = #x00000000
```

The same rule covers a call's `requires`. A function with no contract is not
refused for a partial operation it does not prove — the run-time check is kept
and the report names the `requires` that would prove it — and a call's
`requires` is checked at run time by the callee's entry assert, so it is kept
the same way. `drop_at` below calls `ArrayList.remove`, which requires
`idx < self.len()`, without stating the domain; the report keeps the callee's
entry assert and names the clause in the caller's own names, while a contract
on `drop_at` makes the refutation a failure:

```yo
{ ArrayList } :: import("std/collections/array-list");

drop_at :: (fn(xs : &mut ArrayList(i32), i : usize) -> unit)({
  _ := xs.remove(i);
});
```

```text
  ok       fn@src/math.yo:2 [verify+] — 0 obligation(s) proved; 1 guard(s) kept for a refuted domain
    fn@src/math.yo:2/requires#0: REFUTED  counter-example: i = #xffffffffffffffff, xs = (List_bv32_mk ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x00000000) #xffffffffffffffff) (guard kept at run time in the callee; state the domain with requires(i < xs.len()))
```

The clause must be one the callee actually checks at entry. A `requires` that
cannot run (one that calls a `logic` function, or a lemma's) has no entry
assert to keep and still fails unless proved (D17); only the clause, not the
check, is reported as a kept guard. A constant argument that violates the
clause is kept the same way (the hint names the bound value, e.g.
`requires(usize(3) < xs.len())`), and a folded goal counts as refuted here as
any other refutation does. Two rules still fail such a function when they
apply: in a package with a `spec-baseline.tsv` D11a's written-spec rule
refuses an `unspecified` function (rc 1 with a solver and rc 0 without it),
and a function that writes a contract of its own fails on the refuted call.

### Checks a proof removes: `--proved-checks`

Safe mode puts a runtime guard on every fixed-array subscript, integer
division and shift, and every contract clause that can run is asserted. By
default (`yo compile --proved-checks keep`) all of them stay, proved or not:
a check the verifier proved that still fires is a verifier bug found at run
time. `yo compile --proved-checks erase` removes the checks the proofs
discharge, in the entry file (the module `yo compile` proves): a proved guard is emitted as
the bare operation, and a proved `ensures` clause loses its asserts. The
compile reports `verify: N guard(s) elided (proved safe)` and
`verify: N ensures assert(s) erased (proved)`. One rule decides both kinds of
check. A check is removed only when all of these hold:

- the function's outcome is `ok` (every obligation proved);
- for an `ensures` clause, its obligation proved at every exit;
- no assumption on the proof's path goes unchecked at run time: a
  `requires` without an entry check (one that calls a `logic` function, or
  any `requires` of a `lemma`), a `refine` parameter, or a callee's
  `ensures` (an `assumed()` one included);
- the body was verified concretely, not as a generic body;
- for a guard, the target is 64-bit.

A clause that proved but fails one of these keeps its asserts, and the compile
adds `; M proved but kept` to its line. A `requires` entry check is never
removed.

That covers subscripts, `/` and `%`, shifts, `+ - *` and negation, in the
entry file only. An `ArrayList` subscript `xs(i)` elides too: its bounds
check lives in std's `Index` body rather than in a codegen guard, so a proved
site calls the list's `IndexUnchecked` twin (`index` without the length test)
instead (`IndexUncheckedMut` for a write). Safe code cannot call that twin
itself: it is a projection, and a projection is reached only through the
subscript. A signed `/` or `%` elides only when both of its traps are
ruled out: a zero divisor and `MIN / -1`. The overflow checks (`MIN / -1`,
`+ - *`, negation) are *elision-only* obligations, generated under `erase`.
When one is not proved, its guard simply stays; it never fails the compile or
the function's outcome. `yo verify` proves them only under `--elision`, so a
plain run's report is unchanged. Without a solver nothing is proved, so
nothing is removed. `scripts/check-guard-elision.py` checks that each removed
guard has a proof naming its site and that each removed `ensures` assert
belongs to an `ok` function.

The setting is the build's, never a source file's. In a `build.yo` it is the
artifact's `proved_checks : build.ProvedChecks.Erase` (`Keep` is the default)
on `build.executable`, `build.static_library` and `build.shared_library`, and
`yo build` passes it to the artifact's compile
([Build System](BUILD_SYSTEM.md#proved-checks)).

## The verifiable subset (current state)

Verification is defined over a subset of Yo that grows per phase; a
function using anything outside it is `runtime-checked` when its contract
can run (every clause asserted at run time), `outside-subset` when it promised
nothing, and a `subset-error` with a precise `cannot verify: <construct>`
message when it owes a proof that nothing checks at run time.

| Construct | Status |
| --- | --- |
| Integer/bool arithmetic, comparisons, logical ops, `cond`/`if` | ✅ verified |
| Let bindings (`:=`, `=`), begin blocks, calls to contracted/comptime-foldable callees | ✅ verified |
| `assert(P)` sites (proved, then assumed on the path after them), `panic` paths (a path that reaches `panic` owes no `ensures`), `old(...)` (two-state: the function-entry snapshot; body-locals are gated — no entry value) | ✅ verified |
| `match` over value enums (testers, projections, constructions); an arm's body is walked where its pattern (and guard) holds and no earlier unguarded arm's pattern does | ✅ verified (V3) |
| structs / tuples / ref enums | 🚧 in progress |
| `while` with an `invariant(...)` clause in its head (the havoc rule); a `while` with a step, `while(cond, step, …)`, is a subset error | ✅ verified (V4) |
| `decreases(M)` — a loop's measure (a clause in its head) + recursion measure | ✅ verified (V4) |
| assignments inside `cond` arms (the phi merge); `continue` as the loop body's final statement | ✅ verified (V4.1) |
| `break` (exit-path disjunction); `continue` at any statement (proved at the site); `while(true, ...)` | ✅ verified (V4.2) |
| an early `return(v)`: an exit that owes the `ensures` with `v` as the result (§Which modules are proved); a `return` in a body walked for its meaning (an inlined `logic` function, a refinement predicate, a spec-transparent callee) is outside the subset | ✅ verified |
| `Box(Dyn(...))` values (`AnyError`): opaque, passed on and matched around but never read or compared; `dyn(Box.new(e))` builds one after checking `e` | ✅ verified |
| `for` over an `ArrayList` variable, `for(xs, …)` or `for(&xs, …)`, with `produced(xs)` available in its optional `invariant(...)` clause (§Verified `for` loops); `for` over a call to a generator, which needs an `invariant(...)` clause (§A generator's items: `yields`); `for(&mut xs, …)` and `for` over ranges, maps and other iterators | ✅ verified (R2, G15b); the others are subset errors until `plans/backlog/VERIFIED_FOR_LOOPS.md` |
| `forall`/`exists`/`==>` in contracts (ghost-only; SMT quantifiers, MBQI instantiation) | ✅ verified (V5) |
| `yields(g, v => P)` on a generator (§A generator's items) | ✅ verified (G15b) |
| `accepts`, `yields`, `completes` on a coroutine (§A coroutine's steps) | ✅ verified (CV-1b): body clauses proved, `accepts` owed at each resume |
| `&mut` params — the reassignable two-state binding (`old(v)` reads the entry snapshot) | ✅ verified (V5) |
| `std/spec` ghost collections — Seq (`seq_unit`/`seq_append`/`seq_len`/`seq_nth`, SMT `Seq`), Multiset (`ms_single`/`ms_add`/`ms_count`, elem→count `Array`), Set (`set_single`/`set_add`/`set_contains`, membership `Array`), `str_bytes` (str content as `Seq(u8)`) | ✅ verified (V5) |
| Fixed-length `Array(T, N)` values — `a(i)` reads (`select`), `a(i) = v` index writes (an SSA rebind through `store`), `index-in-bounds` AoRTE obligations, and `ms_of(a)` (the array's elements as a ghost Multiset — what `permutation` specs are made of) | ✅ verified (V5 task 6) |
| `ArrayList(T)` values with an integer/bool `T` — modeled as a ghost pair (contents, len): `xs.len()`, `xs.is_empty()`, `xs(i)` reads under `index-in-bounds` (`i < xs.len()`), list-typed parameters and callee results, so `requires(i < xs.len())` and `ensures(r.len() == (a.len() + b.len()))` discharge modularly (the ATS/DML length-indexed list). Mutation through the std `assumed()` contracts (`new`/`with_capacity` ensure `len() == 0`; `push`/`insert`/`remove`/`swap_remove`/`swap`/`drain` relate `len()` to `old(len())`; a contract that never mentions `old(self)` promises the list unchanged): a method call rebinds the receiver to a fresh list term related to the old one by the callee's `ensures`, `old(...)` inside that ensures reads the pre-call state, and a loop over `push` carries the receiver in its havoc set — so `concat`'s body proves `r.len() == (a.len() + b.len())`. Which arguments a call may change is inferred from `old(<param>)` in the contract and from `&mut` parameters, and nothing else changes (§modular above, the frame). `xs.get(i).copied()` (or `.cloned()`) is the total read (`Some(select)` in bounds, `None` past the end — no obligation) and `xs.pop()` returns `Some(last)` and rebinds the receiver to length − 1 when non-empty, `None` and unchanged when empty; both are the call's own `Option(T)` datatype. The model tracks each name as its own list, so a body that mutates a list is a subset error while a second name could be the same list: a list-typed local bound from anything but `ArrayList(T).new()`/`with_capacity(n)`, or a second parameter of the mutated parameter's list type unless the requires states `distinct` for the pair (`issues/fixed/verifier-list-model-ignores-aliasing.md`, §Two lists). A contracted GENERIC fn is verified abstractly: its type parameter is an uninterpreted sort that supports only pass-through. A `logic` function with `decreases` may recurse: it becomes an uninterpreted function defined by a triggered axiom, and its own task proves the measure decreases (R2 slice 1). A `lemma` is proved by induction and used through `ghost(lemma(...))` (§Lemmas). List equality is extensional, and `seq_of(xs)` gives a list-backed Seq (§Sequences over lists). In `a ==> b`, and in a loop invariant's later conjuncts, the obligations that the walk of `b` (or of a later conjunct) emits are owed only where `a` (the earlier conjuncts) hold. Nested lists stay outside | ✅ verified (R1 slices 1–3, R2) |
| `str` and `String` values, and references to them — the byte pair (contents, len) of the list model: `s.len()`, `s.is_empty()`, a byte read `s.byte_at(i)`, `s(i)` or `s.as_bytes()(i)` under `index-in-bounds` (`i < s.len()`), `==` and `!=` over the bytes, `a + b` (the bytes of both; its `len()` is the sum), a literal (its bytes, escapes decoded), and `s.as_str()`, `s.clone()`, `String.from(s)` and `&s.*` (the same bytes). So `requires(s == "match")` gives `s.len() == 5`, and `(a.clone() + b.clone()).len()` proves `ensures(r == (a.len() + b.len()))`. `<` and the other ordering operators, and every method but these, are outside the subset unless the method carries a contract | ✅ verified (L1) |
| Ghost code (`ghost`, `logic` and `lemma` erasure) | ✅ verified (V5 task 3) |
| Trait-method contracts — INHERITANCE onto clause-less impl methods + the VARIANCE obligations (`trait.requires ⇒ impl.requires` contravariant, `impl.ensures ⇒ trait.ensures` covariant) as synthetic `impl-variance@…` tasks | ✅ verified (V6 task 1) |
| Observers in a trait's clauses (§Observers): a contract-free `&Self` member a clause reads means its body on a concrete receiver and an uninterpreted function of the receiver through a bound or a `Dyn`; each implementation is one expression that calls only what a specification may call, transitively (E0637) | ✅ verified (LH-2) |
| Contracted GENERIC functions at call sites — `requires` discharged and `ensures` assumed per monomorphized call site (the generic body itself is verified once, abstractly, in its own task) | ✅ verified (V6 task 2) |
| MUTUAL recursion — `decreases(M)` on every clique member; clique-edge calls prove the callee's measure at the actuals (cliques derived from the call graph) | ✅ verified (V6 task 4) |
| Generic bodies verified abstractly: a type parameter is an uninterpreted sort (pass-through), and a call of a bound's contracted member, or of one on a `&Dyn(Tr)`, is the trait's contract (§Generic functions) | ✅ verified (GCM-4) |
| Trait-constraint axioms (laws a bound states without a member call), `Refine` | V6 |
| `object`/heap, string mutation (`push_str`, `push_byte`, …), floats, effects, `unsafe`, FFI | outside the subset |

Integers are modeled as **exact-width two's-complement bitvectors**.
In safe code, arithmetic that would overflow aborts at runtime rather than
wrapping, so the model agrees with the program on every run that returns: a
proven `ensures` holds whenever the function returns. Proving that the
overflow trap is *never taken* is not an obligation yet.

Value enums are modeled as **SMT datatypes**: one
`declare-datatypes` block per query declares every enum the obligations
touch, with constructors and accessors mangled to module-qualified names
(they share the datatype's whole SMT namespace). A `match` lowers to a
nested `ite` over `(is-<Ctor> ...)` testers; pattern bindings become
accessor projections; `.Variant(args...)` constructions become
constructor applications.

`while` lowers to the **havoc-invariant rule**: prove the invariant on
entry; assume `invariant ∧ condition` over a havoced state (every
assigned name becomes a fresh unconstrained constant); execute the body
symbolically; prove the invariant over the resulting state; the exit
path assumes `invariant ∧ ¬condition`. A `decreases(M)` clause after
the invariant additionally proves the measure non-negative over the
havoced state and strictly decreasing across the iteration; a
`decreases(M)` clause in a function signature does the same at every
recursive self-call, which is what makes recursion verifiable at all.
The exit state is a **fresh havoc generation** — a loop that never runs
keeps its pre-state, which the body's output cannot represent, so the
exit facts are `invariant ∧ ¬condition` over unconstrained constants.
A `break` adds its own exit disjunct: a fresh boolean selects the state
snapshot taken at the break site (its full path condition included),
and everything after the loop is proved under the disjunction. A
`continue` anywhere in the body proves the invariant (and the measure
step) at the statement itself. A `while` condition is always a
runtime expression, so
`while(true, invariant(...), { ...; if(done, { break; }) })`
is the verifiable form of "loop until done"; `runtime(e)` is the
identity marker (a condition spelled `runtime(c)` walks like `c`).
`forall((k : T), P)`/`exists((k : T), P)` lower to SMT
quantifiers over the annotated binders (z3's model-based instantiation
discharges them in these small goals; explicit `:pattern` triggers are
deferred until a benchmark needs them), and `a ==> b` is boolean
implication. All three are **ghost-only** — legal in specifications and
proofs (§What erased code may call), a compile error anywhere else (they
have no runtime semantics). A `&mut` parameter is
the one REASSIGNABLE binding in the subset: the body's `=` rebinds the
current value while `old(v)` keeps reading the entry snapshot.
The exact-width bitvector model means **wraparound is real**: a spec
that lets arithmetic overflow will be honestly refuted, so fixtures
carry the bounds their arithmetic needs.
A fixed-length `Array(T, N)` value is a **BV64-indexed SMT array**:
`a(i)` reads `select(a, i)` (the index zero-extended to 64 bits), and an
index write `a(i) = v` REBINDS the name to `store(a, i, v)` — value
semantics, the same SSA discipline as every other `=`. Reads and writes
at runtime positions carry `index-in-bounds` AoRTE obligations
(`i u< N`, from the compile-time length); reads inside a quantifier body
do not — there the spec's own guards carry the bounds. `ms_of(a)` folds
the array's N elements into a ghost Multiset (elem→count), so
`permutation(s, old(s))` is `forall(x, ms_count(ms_of(s), x) ==
ms_count(ms_of(old(s)), x))` — plain array congruence once N unrolls.
The V5 exit fixture — an in-place insertion sort over `Array(i64, 8)`
proving sortedness AND the permutation through those two quantified
invariants — is `tests/spec/fixtures/valid/spec-insertion-sort.yo`.

## The solver

One pinned Z3 (see `Z3_VERSION` in `src/verifier/z3.yo`; currently
5.1.0). Every Yo release builds it from source as one self-contained `z3`
binary for each platform it publishes (static on Linux, so it runs on glibc
and musl systems alike) and publishes it next to the compiler as
`yo-v<version>-<target-triple>-z3.tar.gz`. It lives in the solver cache,
`~/.cache/yo/solvers/z3-<pin>-<target-triple>/bin/z3`
(`%LOCALAPPDATA%\yo\cache\solvers\…` on Windows, `$YO_CACHE_DIR/solvers/`
when that is set).

How it gets there:

| Command | Fetches the solver |
| --- | --- |
| `install.sh`, `install.ps1` | with the compiler (`--no-solver` / `-NoSolver` to skip) |
| `yo version install <v>` | with that version |
| `yo build` | on first need: a build whose compiles had proofs to run and found no solver at all fetches it at the end, and the next build proves (`--offline` fetches nothing) |
| `yo verify` | when it finds none |
| `yo check`, `yo compile`, `yo lsp` | never: they do not touch the network |

Resolution order: `--solver-path <path>` (`yo verify`) → `YO_Z3_PATH` →
the solver cache. A `--solver-path` that does not exist is a hard error
(`verify: solver path '…' does not exist`), never a fallback to discovery.

**Without a solver.** A missing solver, a `YO_Z3_PATH` that names no file,
and a solver that cannot run (say, a binary for another platform) are one
case. The solver is probed once per run, and `yo check`, `yo compile` and
`yo build` report it in one line for the whole run, not once per function,
file or artifact:

```text
verify: no Z3 solver found — contracts keep their runtime asserts, so nothing is proved. Run 'yo verify <file>' once to fetch Z3 5.1.0, or point YO_Z3_PATH at one.
```

Every contract then keeps its runtime assert and the command passes; a
solver-less `yo build` proves nothing. `--require-solver` (on `check`,
`compile` and `build`) or `YO_REQUIRE_SOLVER=1` turns the line into an error:
CI passes it to its two proving gates, `check ./std` and `check ./src`, while
its tree-built `yo build`s (stage 1, stage 2, the fixpoint) run without a
solver and prove nothing. Whether a solver ran, and which one,
is part of each `yo build` artifact's cache stamp: an artifact built without
the solver is rebuilt once it is installed. Verdicts are cached per-obligation
in the project, under `<project>/yo-out/verify-cache/e<EPOCH>/<key>.json`
(keyed by the sha256 of the query, the solver binary's own `--version` output,
and the run options); pass `--no-cache` to bypass. The project is the
directory of the nearest `yo.toml` at or above the file you check, compile or
verify (the root `import("dep")` resolves through), so deleting `yo-out/`
clears that project's verdicts and nothing else; a file outside any project
uses the per-user `<cache>/verify-cache/` (`yo cache path`). `YO_VERIFY_CACHE_DIR`
replaces both, which lets CI, or several worktrees of one repository, share
one directory on purpose (two worktrees otherwise do not share verdicts).
`<EPOCH>` is the cache format's epoch: a verifier change that the query text
does not capture bumps it, and the old directory is never read again. A hit
rewrites its entry, so its modification time means "last used"; `yo cache gc`
removes the global directory's old epochs and entries unused for 30 days, and
`yo cache clean` removes it whole. A verdict is always recomputable, so
nothing a sweep removes is lost but time. The query is the one the solver receives: the names
the compiler generates are numbered in order of appearance, and a query
declares only the sorts and datatypes it uses, so a function keeps its
verdicts when lines are inserted above it, when its file is named by
another path, and when it is verified alone or with other modules. Determinism comes from `:rlimit` budgets (not
wall-clock) and a fixed `:random-seed 0`, so only reproducible verdicts
are cached: `proved`, `refuted`, and an `unknown` whose rlimit ran out.
An `unknown` the wall-clock backstop cut short (a loaded machine) reads
`UNPROVEN  unknown: wall-clock timeout (…); not cached`, and the next run
asks the solver again. A cached `unknown` is printed with
`(cached; --no-cache asks the solver again)`, because the run did not ask
again. The `--version` text in the key names the Z3 release, not the
platform or the build, and two builds of one release can count rlimit
differently (allocator and architecture paths). The cache lives per user
and per machine, so this only matters if a cache is ever shared between
machines.

`--rlimit <n>` sets that budget per query (default 5000000). A query the
budget leaves `unknown` gets one automatic retry at 20× the budget before
it is reported `unproven`. Raise `--rlimit` for a large goal that ends
`UNPROVEN  unknown: rlimit exhausted (…)`; the budget is part of the cache key, so the re-run
asks the solver again.

An automatic obligation gets a twenty-fifth of that budget (200000 at the
default) and no retry. An automatic obligation
is a runtime guard's (`index-in-bounds`, `divisor-nonzero`,
`shift-in-width`, the overflow obligations) or a `refine#N` at a call, in a
function that writes no `requires`, `ensures` or refined parameter. When the
solver gives up on one, the guard stays.

```bash
yo verify ./src --solver-path /usr/bin/z3 --rlimit 20000000
```

The queries the cache does not answer run as separate solver processes, up
to `--jobs <n>` at once (default: one per hardware thread; `yo compile` uses
its own `--jobs`, `yo check` one per hardware thread). Each query is still
its own process under a deterministic budget, so the verdicts do not depend
on `--jobs`. On Windows the queries run one at a time.

### Troubleshooting

| Symptom | First move |
| --- | --- |
| `refuted` with a model | read the counter-example; it is usually the missing `requires`, or the claim is wrong |
| a counter-example with an extreme value (`#x80000000`, `#xffffffff`) | the arithmetic overflows: the claim needs a range `requires`, not more proof |
| a model over `__yo_hv…` names, or `unproven` on an `ensures` after a loop | the loop invariant is too weak (§Loop invariants) |
| `UNPROVEN  unknown: rlimit exhausted (…)` | check that the facts are there first, then raise `--rlimit` |
| `UNPROVEN  unknown: wall-clock timeout (…)` | the machine was loaded: re-run (it was not cached); a goal that keeps timing out needs a smaller claim |
| a law, or a caller, cannot prove though the code is right | the callee's `ensures` is weaker than the claim needs: strengthen the contract |
| `ok … — no obligations` | vacuous: add the `ensures` you meant |
| `cannot verify: <construct>` | the body is outside the subset and what it owes has no runtime check: restructure the body, or state the claim as a clause that can run (the function is then `runtime-checked`) |

## Try it

The repository's own battery is a working example — every function
there proves, and each negative fixture next to it has a deliberately
bugged twin that must refute:

```bash
yo verify ./tests/spec/verify-straight-line.test.yo
```

`yo check` proves each file it checks, and `yo build` every module of the
package it builds ([Which modules are proved](#which-modules-are-proved)): a
refuted obligation fails them with its counter-example. To run `yo verify`
over a source root as a step of the build DAG, declare a verification step in
`build.yo` — see
[BUILD_SYSTEM.md § Verification steps](BUILD_SYSTEM.md#verification-steps).

## Checking a Lean proof: `yo kernel check`

`yo` contains a proof kernel for the type theory of Lean 4: a small program that
checks a finished proof and trusts nothing that produced it. It reads the file
[`lean4export`](https://github.com/leanprover/lean4export) writes (format 3.2,
from Lean v4.38 on). It never reads Yo source, and no Yo contract is proved with
it.

```bash
yo kernel check Nat.ndjson
yo kernel check Nat.ndjson --axioms propext,Classical.choice,Quot.sound
```

The exit code is the verdict:

| Code | Verdict | Meaning |
| --- | --- | --- |
| 0 | accepted | every declaration in the file holds |
| 1 | refused | a declaration, or the file, breaks a rule; the line and the name are printed |
| 2 | not judged | the kernel stopped at a limit of its own, or does not know the format |

An accepted file rests on the axioms it states, and the report lists them. With
`--axioms` any other axiom is refused. A declaration marked `unsafe` or
`partial` is skipped and counted, and nothing may refer to it.

The natural number operations (`Nat.add`, `Nat.mul`, …) are computed on big
numbers only after the definition in the file has been shown to be that
operation. A file that defines `Nat.add` as something else is checked as it
stands.
