# Should a type state what its private fields always keep?

**Kind:** design question

**Status:** OPEN question. Raised 2026-12-31 by the work on the prover's rules for v0.2.99 ([`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md), step KY). It takes up decision D11 of [`FORMAL_VERIFICATION`](../../plans/backlog/FORMAL_VERIFICATION.md) ("type invariants deferred"), AV10 of [`AENEAS_VERUS_ADOPTION_CANDIDATES`](../../plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md) and WY7 of [`WHILEY_WHY3_ADOPTION_CANDIDATES`](../../plans/backlog/WHILEY_WHY3_ADOPTION_CANDIDATES.md).

## The question

An `ArrayList` never holds more elements than its buffer has room for, and the size of its buffer in bytes fits a `usize`. Every method keeps this and relies on it, and no clause says it. So the prover does not know it, and this line of `std/collections/array-list.yo` runs its overflow check in every program:

```yo ignore
_buf_bytes : (fn(self : &Self) -> usize)(self._cap() * size_of(T)),
```

A `requires` can say it for one function. Then every caller owes it, up to the public methods, whose callers cannot name `_cap`. An `ensures` on the constructors says it for a list that was just made. It is lost as soon as the list is reached through a reference, a field of another struct, or an element of another list.

Should a struct be able to state it once, and what does the statement cost?

## What it could prove

From the report of `std` with the rules of v0.2.99: 4,643 checks, about 3,150 proved. Of the obligations that stay open, 1,349 were given to Lean's `bv_decide`, which knows no more than the obligation says: 1,307 are false as stated. So more search does not close them; a fact is missing. In 327 of them the report names nothing that the prover does not know. Either no clause states the fact, or the check can really fail. An invariant of private fields is that fact in these places:

| Type | Open checks that need it | Of these |
| --- | --- | --- |
| `ArrayList` | about 55 | 43 are `_buf_bytes`, once per element type |
| `HashMap` | about 25 | capacity times two, times the load factor, plus the tombstones |
| `MemoryPool` | about 15 | the limit against the capacity, the size of a chunk |

These are the lines read by hand, so an upper bound for these three types, and **nothing here is measured**. Other types were not read. What `src` would win is not known.

## What exists elsewhere

- **Verus**: a type invariant is allowed only on a type whose fields are private to the crate. It is proved at each constructor expression, after each assignment to a field and after each call that takes a `&mut`. The user asks for the fact with `use_type_invariant`. A temporary break is not supported.
- **Ada/SPARK**: `Type_Invariant` belongs to a private type and is checked at the exits of the package's public operations. Inside the package it may be broken for a while.

## The parts of a design

### 1. The clause

```yo ignore
ArrayList :: (fn(comptime(T) : Type) -> comptime(Type))(
  struct(
    _ptr : ?*T,
    _length : usize,
    _capacity : usize,
    invariant(self._length <= self._cap()),
    invariant(!size_would_overflow(T, self._cap()))
  )
);
```

- `invariant` is the word that a loop uses. A second word is not needed: both say what holds each time one comes back to a point.
- Every field it reads must be private (`_`). A public field can be written by anybody, so nobody could be held to it.
- It reads only what the value itself holds: no memory behind a raw pointer, no `Cell` or `RefCell`, no atomic, no global. Those change without a `&mut` to the value.
- It may call functions that take `&self`, such as `_cap`. Such a function, when the clause reaches it, may **not** assume the invariant. Otherwise the clause would rest on itself.
- It is an error on a type whose code gives a `&mut` to a field that the clause reads to somebody outside, by a result or by a closure's argument. A write through that reference is seen by no exit.

### 2. Who establishes it

Private means private to the module **and the files beside it** in the directory. That is the unit: all code that can write the fields. I call it the owner.

The value may be broken for a while inside the owner. It must hold wherever a value of the type goes to code that may assume it:

| Where | What is owed |
| --- | --- |
| A result, a `&mut` parameter, at each `return`, `try` and end of a function of the owner | the check |
| A call from the owner that passes the value or a reference to it, also inside a larger value | the check before the call, unless the callee is a private function that says it takes a broken value |
| A struct literal in the owner | nothing at the literal; the value is checked when it leaves |
| A derived `Clone` or `Default` | the check at its end, as for a written method: a field's own `clone` can do anything. `Eq`, `Ord`, `Hash` and `Debug` only read. A `Copy` keeps it |
| A whole value that is moved, swapped or replaced, by anybody | nothing: a whole value keeps its invariant |
| `await` and `yield` in the owner | the check of every value that the body holds and that it changed: the task may be aborted there, and then the value is dropped |
| `drop` | see below |
| A panic in the middle | nothing. A panic ends the process, in every thread, and no join returns one. Nobody sees the broken value. This is easier than in Rust |
| A generic type | per instance, as every clause is; `size_of(T)` is a number there |

**`drop`.** A destructor is a call that no one writes. A local of the owner may be broken when it is dropped: `HashMap._resize` empties the fields of the new table so that its drop frees nothing. Either the owner's code owes the check before each such drop, or `drop` may not assume the invariant. The second is simpler and safer, and it costs `_free_elements` and `_buf_bytes` their proofs when a destructor calls them.

### 3. `unsafe` and raw pointers

The prover assumes nothing of `unsafe` today: a raw write may change every place whose address was ever given away. This has two sides.

- **In the owner** the rule stays as it is. After a raw write to an element, the length behind `&mut self` is unknown to the prover, so the check at the exit is not proved, and runs. That is right, and it is a cost for `push` (see 4).
- **Outside the owner** an `unsafe` write could change `_length` through an address made from a cast. No check runs there. So the entry fact rests on a sentence that the language must say: *`unsafe` code writes no private field of a type it does not own.* Rust says the same of its own private fields. But this is the first proof in Yo that would rest on what `unsafe` code outside keeps, and the report must say so: `proved, given the invariant of ArrayList`.

### 4. At run time

It is checked like every other clause: at the exits of the table, in every build, until it is proved. The cost is new. `ArrayList.push` gets two comparisons at its end. The owner's exits are the hot paths of `std`, and what this costs is not measured. A clause that cannot run (one that speaks of all elements) is counted `unchecked` and **gives no fact**: nothing may be assumed that no check and no proof establishes.

### 5. What it does to KE

A proved check at an exit is erased, as any other. A check that was proved **from** an invariant is erased only when the program has the exit checks: each of them runs or is proved. Both are decided in the same build, so there is no way to lose one of the two. Checks of a dependency's owner run in the dependency's code, which is compiled in the same program.

The sentence about `unsafe` in part 3 becomes load-bearing here. Without KE a wrong assumption costs a misleading line in a report. With KE it removes a check. A switch that keeps the checks that rest on an invariant is cheap, since the report already names them.

### 6. A contradiction

A clause that no value satisfies makes every function that takes the type provable. That is harmless when the program runs: no such value ever leaves a constructor, since the check stops the program there. It is a mistake all the same. The declaration should owe one value that satisfies it (WY7), or the report should say `contradictory`, as it does for a `requires`.

## Options

1. **Nothing.** Write the fact in `requires` and `ensures` where it pays. Each clause then speaks of private fields in a public signature. The checks of the table stay.
2. **A private check by hand.** `if(self._length > self._cap(), __yo_panic("…"))` at the start of a method. The prover uses it today, with no new rule. It moves the check, and wins only where one check replaces several.
3. **The invariant, checked at the owner's exits and assumed at its entries**, as above.
4. **An invariant that is believed** (`assumed()`). No cost at run time, and a wrong clause gives wrong proofs. It goes against the rule that nothing unchecked is a fact.

## Recommendation

**Option 3, not before KE has landed, and after one measurement that can stop it.** Option 4 never.

1. **Measure first** (one or two days, no language change). In a private build of the prover, give the bodies of `ArrayList`, `HashMap` and `MemoryPool` the fact at their entry, without any check. Count what `std` and `src` win. Put the exit checks by hand into `ArrayList.push`, `pop` and `HashMap.insert`, and measure the time of the compiler and of the containers' benchmarks. Go on if it wins at least 100 checks of `std` or 1 percent of the open checks of `src`, and costs less than 1 percent of time.
2. **Then the clause**, for structs, with the restrictions of part 1. `drop` does not assume it. The report names it in every proof that uses it, and the manual says the sentence about `unsafe`.
3. **`std` states three**: `ArrayList`, `HashMap`, `MemoryPool`.

If the measurement says no, option 2 is worth trying in `_buf_bytes` alone: one check instead of 43 proofs is no gain, but the callers that compare the length with the capacity could share it.

Confidence: 80 percent in option 3 over option 4 and in the rule for `drop`; 60 percent that the measurement passes.

What would change it: a decision that proofs may not rest on anything about `unsafe`. Then the entry fact has to be checked at each entry from outside the owner, and option 2 is the honest form of that.
