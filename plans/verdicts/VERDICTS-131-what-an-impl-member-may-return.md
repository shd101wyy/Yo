# VERDICTS-131 — what an impl member may return where its trait writes a type variable: O7-c (design advisor Fable, 2026-12-22)

Status: **Adopted 2026-12-22 by the coordinator, under the maintainer's standing delegation to Fable.** Points 1 to 3 and 5 of §1 (the check at the impl) land in v0.2.93 with this file; point 4 (what a caller may assume) lands after it, on lane `deref-store-root`. The rule is O7-c in [`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) §2; the registry row is `REFERENCES_AND_ORIGINS.O7-c`. The issue it answers is `issues/fixed/2026-12-22-an-impls-associated-type-may-leave-out-an-origin-its-members-result-holds.md`; the E0602 of §0 is `issues/2026-12-22-a-bound-whose-trait-argument-only-results-use-refuses-an-impl-that-names-its-own-origin.md`.

The ruling follows as delivered. The lanes' scratch paths it names are outside the tree.


**2026-12-22, design adviser.** Follow-up to `BORROW-CHECKER-AUDIT-2026-12-22.md`. Two lanes met one rule from two
sides: `v0292/deref-store-root` (`5bd7a6f949`) at the call, `v0293/assoc-origin` (`61508a694f`) at the impl. Read on
`origin/develop` `7ceecd1efd` and on both lane tips. Probed with the released v0.2.91 and with lane
deref-store-root's `bin-m10` (built 20:58, two hours **before** that lane's tip, so it does not show the tip).
Programs and logs: `fable/borrow-audit/impl-origins/` (`run.sh` for v0.2.91, `runb.sh` for `bin-m10`). Nothing was
compiled or run, nothing was filed, no tree was edited.

**The question.** May an impl's member return a value holding an origin that the trait's member type, read at that
impl's type arguments, does not name?

**The answer: no.** It is O7's existing sentence ("an impl may instantiate narrower, never wider") applied after
the impl's arguments and associated types are read into the trait's member. The check was never run on those
positions. Both lanes' holes are that one gap.

## 0. Unsound acceptances met while probing (stated first)

| Program | v0.2.91 | `bin-m10` | What it is |
| --- | --- | --- | --- |
| `assoc-spelled-neg.yo` (mine) | **accepts** | **accepts** | a free function `_from(a : &mut Bx(E), s : &S, where(S <: Pull2(Item := E)))` stores an item; the item's root `x` dies with the inner block; `dst.v` is read after. A use after scope, by reading. Same class as the lane's row `generic-lend-bound-item` (there a method and a by-value iterator; here a free function, a `&S` argument and a user trait). The lane's tip may reject it: **not verified** |
| `own6.yo` (lane) | **accepts** | E0923, in `_from`'s body | side A's hole |
| `assoc-static.yo` (lane B's reproducer) | **accepts** | not run | side B's hole. I reproduced the acceptance, not the sanitizer run |

One false rejection that bears on the ruling: `spelled-pos.yo`. It is own6 with the impl written the way the rule
asks, `impl(generic(p : Origin), W(p), Pull(&(i32, p))(…))`. The generic call is **E0602 on v0.2.91 and on
`bin-m10`** ("this impl ties the argument's origin to `W`'s own; the bound asks for any origin at each call"). That
is O7-b's wall, applied to a trait argument that `pull` uses only in its result. The associated-type twin
(`assoc-spelled-pos.yo`) is accepted. So today a source that lends what it holds works through a bound only as an
associated type. §4 says what to do about it.

## 1. The rule (text for `REFERENCES_AND_ORIGINS.md`, under O7, as O7-c)

> **O7-c. A trait argument and an associated type belong to the impl, not to a call.**
>
> 1. **Reading.** An impl member is checked against the trait's member read at the impl: `Self`, the trait's
>    type arguments and every associated type of the entry are substituted, in whatever order the entry writes
>    them. The two signatures are then compared position by position as O7 says: each origin of the impl's
>    result is within the trait's at that position; a parameter position is equal.
> 2. **What a substituted position names.** An origin that arrived by that substitution is an origin of the impl
>    header: an origin parameter of the impl, the origins inside one of its type parameters, or `static`. It is
>    never the place lent to `self` or to another parameter of the member. Only a reference the trait's member
>    writes itself (`-> &T`, `-> Option(&(T, self))`) has a per-call origin (O2).
> 3. **Elision in an impl header.** The header is read like a signature. `Self` and the trait's arguments are
>    its inputs; the associated types are its outputs.
>    - An elided reference in a trait argument (`Pull(&i32)`) is a fresh origin parameter of the impl, one per
>      `&` written, that occurs nowhere else (O2's rule for a reference nested in a parameter; O7-b's "free"
>      origin; Rust's `impl<'a> Pull<&'a i32> for P`). It is rigid while the members are checked.
>    - An elided reference in an associated type (`Item : &i32`) names the union of the origins the inputs
>      carry (O2's rule for a result). On a type that carries none, that is `static`.
>    - An impl the compiler writes (a generator, a coroutine, a closure, a future) is an impl like any other:
>      its associated types name the origins the generated type carries.
> 4. **What a caller may assume.** Through a bound, a result position typed by a type variable or an associated
>    type (`E`, `I.Item`, `Option(E)`, `Self.Item`) holds the origins of what that variable stands for, and
>    nothing of the call: not the receiver's place, not another argument's. At a call of a generic function the
>    variable's origins are unified from the arguments and from the trait arguments and associated types of the
>    impls that satisfy its bounds, exactly where a member uses the variable in a parameter or under a `&mut` or
>    a cell (O3-3), by subset where it is used in results only.
> 5. **The diagnostic** is E0923 at the member: "the trait's `pull` returns `Option(E)`, and for this impl `E` is
>    `&i32`, which names no origin of a call; this member returns a borrow of `self`." Help: name what the result
>    borrows from in the header (`impl(generic(p : Origin), W(p), Tr(Item : &(i32, p), …))`), or return a value;
>    a member that lends its receiver's own storage needs a trait whose member writes the reference.

Why "inputs fresh, outputs the union of the inputs" and not a new rule: it is O2's table, used for one more kind
of signature. It keeps O7-b as written. It makes point 4 a theorem: whatever an impl's associated type holds, it
holds at most what `Self` and the trait's arguments hold, so a caller that reads `I.Item` at its instance is never
told less than the truth.

Checked against Rust, which is the oracle here (holders, calls): `impl Pull<&i32> for P` with
`fn pull(&self) -> Option<&i32> { Some(&self.v) }` is a lifetime mismatch with the trait; `type Item = &i32` is
refused outright. Rust is stricter on the associated type (it has no elision there). Yo's reading rejects every
program Rust rejects for this reason and accepts `Item : &i32` only where it is sound. I did not run the Rust
twins today (*from memory*).

Note for the writer of an impl: an elided result in the MEMBER (`-> Option(&i32)`) is O2's union of the member's
reference parameters, so it names `self`. It is then wider than a trait position that names `p` or `static`, and
E0923 follows even when the body returns a `static`. The member spells its result, as in Rust. std already does:
std's borrowing iterators write `Item : &(T, p)` (29 lines by `git grep`), and `ArrayListIter`, the one I opened,
writes `-> Option(&(T, p))` too.

## 2. A wall or new surface?

Two halves, and they are different.

- **Points 1 to 3 and 5 are a wall** in the sense of the audit's step A1. They only reject. They close two S1s.
  They need no new machinery: v0.2.91 already compares a member's result with its own declaration
  (`mut-item-reborrow.yo` is E0923, "the result is declared … whose origin does not name `self`"), and lane B's
  `f47f720ec7` already compares the member with the trait position by position. Land now.
- **Point 4 is precision.** It accepts programs v0.2.91 refuses: `pull-pos.yo` (E0923 today) and the body of
  own7's `from_iter` (E0912 today). I allow it now, for two reasons. It is not a new kind of holder or sink: the
  free-function form is already accepted (`pullf-pos.yo` accepts on v0.2.91), so this makes two lowerings of one
  call form agree, which is the audit's class S. And the lane's S1 (a method that does not relate its arguments at
  the call) cannot be fixed without deciding it. It is sound **only after** the wall: see §5.

## 3. The seven programs

| Program | v0.2.91 | `bin-m10` | Under the rule |
| --- | --- | --- | --- |
| `own1` (`Item : &i32`, lends `self.v`) | E0911 at the caller's write | not run | **E0923 at the impl** (`Item` on `P` is `&(i32, static)`) |
| `own2` (`Item : Option(&i32)`) | E0911 at the caller | not run | E0923 at the impl |
| `own4` (`Cur(&i32)`, result `Option(E)`) | E0911 at the caller | not run | E0923 at the impl (the argument's origin is free and rigid) |
| `own6` (`Pull(&i32)`, stored by `_from`) | **accepts** | E0923 in `_from`'s body | E0923 at the impl; `_from`'s body is accepted |
| `own7` (`Iterator(Item : &i32)`, stored by `from_iter`) | E0912 in `from_iter`'s body | not run | E0923 at the impl; `from_iter`'s body is accepted |
| `pull-pos` (method) | E0923 in `from_pull` (false) | not run | **accepted** |
| `pullf-pos` (free function) | accepts | not run | accepted |

I give up none of them. All five `own` programs are refused, each at the impl, and `pull-pos` is accepted. The
expected code of the rows for own1, own2, own4 and own7 changes: today they are refused later and for a weaker
reason.

That weaker reason matters. v0.2.91 refuses own1, own2 and own4 only because it reads a generic call's result as
borrowing the argument (`k` "borrows `src`"). That is the lane's alternative, "keep the argument's own place". It
is sound and it is what refuses `pull-pos` and every generic body that stores an item. I rule against it as the
end state: a `collect`, a `from_iter` and an `extend` through a bound are the reason the bound exists.

What a generic body may assume, in one line each:

- `s.pull()` typed `E` or `Option(E)` through `S <: Pull(E)`: it holds `E`'s origins. Storing it into an `E`-typed
  place is a store of `E` into `E`. It does not borrow `s`.
- `i.next()` typed `Option(I.Item)`, or `Option(E)` through `I <: Iterator(Item := E)`: the same, for `I.Item` or
  `E`. It does not borrow `i`, so storing it through `self` is not a store of a local.
- A result the trait writes as a reference (`xs.index(i) -> &Self.Output`, `r.deref() -> &Target`): unchanged, it
  borrows the receiver (O2).
- What the body may **not** assume: that `E`'s origins are unrelated to `S`'s. The call decides that.

At the call `h.from_pull(&z)` with `z : Bx(&T)` over `xs`: `E` is under `&mut` in `self`, so `h`'s flow set is
written back with what `z`'s instance spells for the trait argument, `{xs}`. `h` then holds `xs` and not `z`,
which is why `pull-pos` is accepted and `assoc-spelled-neg` must be E0911.

## 4. `Dyn`, default members, supertraits, blanket impls, function types

- **`Dyn(Trait)`.** Nothing new at the call: the table's entry is the impl's member, which the rule checked, and
  O7 already says a `Dyn` call maps from the trait's member. The `dyn(v)` coercion is a bound: the instance's
  trait arguments and associated types unify with the `Dyn` type's, exactly. An origin named by an associated
  type of a `Dyn` type is within the `Dyn`'s own origin (O4), so with none written it is `static`. An elided
  reference in a `Dyn`'s trait argument stays O7-b's.
- **A bound's associated-type equation** (`where(I <: Iterator(Item := &i32))`). An associated type cannot vary
  per call of a member, so O7-b's "fresh at each call" does not fit it. The elided origin is a fresh origin of
  the signature that writes the bound, rigid in the body (O2's row for a reference nested in a parameter), and
  the call unifies it with the instance's.
- **Default members.** A default body is a generic body over `Self`: point 4 holds inside it, and it cannot lend
  `self` into a `Self.Item` position (a store of a place into a variable that names none, E0923 in the default
  body). An impl that inherits the member has nothing to compare. An impl that overrides it is checked by
  points 1 to 3.
- **Supertraits.** Each trait's impl is its own entry and is checked on its own. One hazard to pin with a row:
  the associated-type registry is keyed by (type, label) and takes the first match
  (`BORROW_CHECKER_COMPLETENESS.md` P7 says so). The substitution of point 1 must take `Item` from the entry
  being checked, not from the registry, or a sub-trait and a super-trait with one label read each other's.
- **Blanket impls.** Points 1 to 3 hold with `Self` a type variable: "an origin of the header" then includes the
  origins inside each type parameter, one class per parameter. `impl(generic(T, p : Origin), &(T, p), Tr(Item :
  &(T, p)))` is the spelled form; with every `&` elided, `Self`'s reference is a fresh origin and `Item` is the
  union of the inputs, which names it. Coherence is untouched: origins stay out of trait identity (O1).
- **`Fn`-family slots** (`f : Impl(Fn() -> E)`, `pull-pos`'s `from_fn`). The result of a `Fn` type is to the
  closure what an associated type is to an impl. Where the slot writes a type variable, a closure that fills it
  returns only what `E` names: an origin its captures hold, never the closure's own place (a by-value capture's
  storage) and never a per-call parameter's origin. Where the slot writes a reference (`Fn(x : &T) -> &U`), O2's
  per-call rule stays.
- **A call through a function value or pointer.** No definition is there to read, so the type is the contract:
  the result holds the union of the reference-holding arguments unless the type spells less. The lane's "falls
  back to the wider type match where only a function type is known" is right.
- **O7-b and a trait argument used in results only.** O7-b's wall is about a member that TAKES the argument and
  may keep it. `pull` only returns it. Recommended follow-up, not part of this ruling's gate: a bound whose trait
  argument is a type variable of the signature, used by the trait's members in results only, is satisfied by an
  impl that names a header origin there, and the origins unify at the call (rows: `spelled-pos` accepts,
  `spelled-neg` E0911). Until it lands, E0923's help for a trait-argument position must say that a source that
  lends what it holds goes through an associated type.

## 5. The order

1. **Lane `assoc-origin` first.** It owns the impl side. To its `f47f720ec7` it adds: trait arguments read in as
   well as associated types; the two elision readings of point 3; compiler-written impls naming their type's
   origins; the diagnostic. Its five pending rows (`o7-own-field-as-…`) and own1, own2, own4, own6, own7 become
   E0923 at the impl. Gate: those rows; `check ./std` and `check ./src` with every refused impl respelled in the
   same PR; `check-origin-sinks.sh` plain and `--totality`.
2. **Lane `deref-store-root` second, rebased on it.** It owns the call side: point 4. It drops what `bin-m10`
   does to own6 (E0923 in `_from`'s body). Gate: its `generic-lend-*` rows, `pull-pos` and `pullf-pos` accepted,
   `assoc-spelled-neg` E0911, `assoc-spelled-pos` accepted, and own1, own2, own4 **still rejected**.
3. Optional third: the O7-b follow-up of §4.

**The order is not a preference.** If the call side lands first, a generic result stops borrowing its argument
while the impls that lend `self` are still accepted. own1, own2 and own4, refused today, would then be accepted:
three new holes. The lane's tip is "not to be merged as it is", and this is the reason to keep it so.

## 6. The count that would change the ruling

The rule itself is forced: without it either own6 is accepted or `pull-pos` is refused. A count can change how it
lands, and one count can change point 3.

- **Refused and respellable** (the result's origin is one the header can name; the fix is `generic(p : Origin)`
  and two spellings): any number. They are fixed in lane B's PR. Above about 30 in `tests/`, add a line to the
  release notes and nothing else: an S1 fix waits for nothing.
- **Refused because the member lends `self`'s own storage** (a lending iterator behind `Iterator`, a `Pull` over
  an owned buffer): each is unsound today for a generic caller that stores, so each is rewritten (yield an owned
  value, or the member leaves the trait and becomes a method of the type). **More than about five in std's
  exported surface, or one that the borrowed `for`, `gen` or `coro` lowering itself produces, changes the plan**:
  the wall then lands for trait arguments first, and for associated types together with a lending trait (P7's
  step 0 brought forward), not before it.
- **Compiler-written impls refused** (the lane's log shows a `gen` whose `next` is `-> Option(&Dyn(Display))`):
  that is point 3's last bullet not built yet, a task for lane B, not evidence against the rule.
- **Many existing impls on origin-carrying types that elide `Item` and return what `Self` holds**: none changes
  the ruling, because point 3 already reads that `Item` as the union of `Self`'s origins. If instead most elided
  `Item`s sit on types with no origin and return a `static`, nothing changes either.

I looked at the lane's preliminary output (`ic/std.txt`, `ic/src.txt`, made with a lane binary and its own draft
rule, not this one). It shows one distinct E0923 text, a result "declared `Option(&(str, p))`" that "holds origin
`q`" of `self`, repeated through the import chain. One impl, with two origin parameters. I did not classify it;
it may be a real mismatch or the draft rule folding `self`'s two origins into one.

## 7. Rows this ruling asks for

In `tests/origins/unsound/`, each with its `-pos` twin, from `fable/borrow-audit/impl-origins/`:

- own1, own2, own4, own6, own7 with `// expect: E0923` (lane B has five of these shapes pending).
- `assoc-static` (lane B's reproducer), E0923, and the same with `Item` written after `next`.
- `assoc-spelled-neg` E0911 and `assoc-spelled-pos` accepted: the free-function, `&S`, `Item := E` form.
- `spelled-neg` and `spelled-pos`: E0602 today; E0911 and accepted after the O7-b follow-up.
- A header that elides both: `impl(generic(p : Origin), W(p), Iterator(Item : &i32, next : … -> Option(&(i32,
  p))))` accepted, and its caller's write of the root while an item is live E0911.
- A `static` result at an elided trait argument: accepted when the member spells `-> Option(&(i32, static))`.
- The pass-through: `Tr(E)` with `id(self : &Self, x : E) -> E`, `impl(P, Tr(&i32))` whose `id` spells
  `-> &(i32, x)`: accepted.
- A sub-trait and a super-trait that both declare `Item`, one lending impl: E0923 names the right entry.
- A closure that returns a borrow of its own by-value capture at `Impl(Fn() -> E)`: rejected.
- `mut-item-reborrow` stays E0923.

## 8. Not run, not verified

- No sanitizer run. "Use after scope" for `assoc-spelled-neg` is by reading.
- The lane tips themselves. `bin-m10` predates `5bd7a6f949`; lane B has no `yo` binary in its logs. So the
  lanes' present verdicts on these programs are unknown to me except own6 and the spelled pair on `bin-m10`.
- The Rust twins of own1 to own7: from memory.
- The `Dyn`, default-member, supertrait, blanket-impl and `Fn`-slot paragraphs are rulings by the rule, not
  probed. The registry hazard under "Supertraits" is read from the plan, not reproduced.
- The static, pass-through and both-elided rows of §7 were not run on any binary.
- Whether the compiler's synthesized impls spell their `Item` origins today: read from one log line only.
