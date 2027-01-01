# A check is reported `proved` over a callee that copies a `&mut` out of memory, and it fails at run time

**Severity:** S1 (a false "proved"). No program changes, because a proved check still runs. From
PROOF_KERNEL's step KE (`--proved-checks erase`) it would be erased.

**Found:** 2027-01-01, by the prover lane, while it wrote down why another rule is sound. In the released v0.2.98. v0.2.97 has the same lines in its source and was not run. Batch 2 of v0.2.99 met it in more programs, because it walks callees that only make a pointer.

## Reproducer

```yo
Holder :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(usize, p)));
hold :: (fn(generic(p : Origin), r : &mut(usize, p)) -> Holder(p))(Holder(p)(r : &mut r.*));
Keeper :: struct(_p : *void);
keep :: (fn(generic(p : Origin), h : &mut Holder(p)) -> Keeper)(unsafe(Keeper(_p : (*void)(addr_of(h.*)))));
sets :: (fn(k : &Keeper, n : usize) -> unit)({
  if(n > usize(0), {
    recur(k, n - usize(1));
    return(());
  });
  h := unsafe(__yo_ptr_read((*Holder(static))(k._p)));
  h.r.* = usize(9);
});
one :: (fn(ensures(r == usize(1))) -> (r : usize))({
  mut(x) := usize(1);
  mut(h) := hold(&mut x);
  k := keep(&mut h);
  x = usize(1);
  sets(&k, usize(1));
  x
});
main :: (fn() -> unit)({
  consume(one());
});
export(main);
```

`yo check <file> --report` of v0.2.98 says

```text
one: ensures: proved
```

and the compiled program ends with

```text
ensures failed: r == usize(1)
```

`sets` calls itself, so that the prover does not walk into it. A callee that is walked was always handled: the `&mut` that is read there is
an unknown one, and a write through it forgets every place that was lent.

## Root cause

For a call that it does not walk, the generator asks whether the call may write through a raw pointer (`_may_write_raw` in
`src/verifier/yir/gen.yo`). The question was put to each statement as a list of what is dangerous: a write whose own place has a step through a raw pointer, a
`&mut` made of such a place, a write to a `mut` global, and so on. `sets` has none of these. It copies a struct that holds a `&mut` out of the memory
(`__yo_ptr_read`), and then it writes through that `&mut`, which is a write like any other. So the call was taken for one that writes only what its arguments
lend it, and a `Keeper` lends nothing.

The writer's `&mut` had ended when `x` was assigned. In Rust such `unsafe` code would be wrong. The prover never made that promise a condition, no page of the manual
asked for it, and the same false proof comes while the borrow
still lasts: `still_lent` in `tests/prove-yir/moved-loans.yo`.

## Fix

The list is one of what is harmless, and a statement that is not on it may do anything (`_writes_only_lent`). A body that reads a value which can hold a `&mut` from a place
that nobody lent it is not harmless. Neither is a write into memory that a value owns, nor one from behind a `&`: a second owner can be copied out of memory as well.
PROOF_KERNEL §11.3 has the table and the argument, and `docs/en-US/FORMAL_VERIFICATION.md` ("What is proved") says what a proof takes on trust from `unsafe(...)` code.

`tests/prove-yir/moved-loans.yo` has thirteen programs. Ten are one for each way to get at the `&mut`: copied out as a struct, at another type, bound in a `match`, as a field, handed on, made
a part of a value, returned by a callee, out of an array, from behind a `&`, and in a loop. In one more the
borrow still lasts, and in the last two the writer is called in a `requires` and in an `ensures`. Each fails at run time, and the compiler before the fix reported each of them `proved`.

## The second half: the run time runs the program's code

A reader of the first repair, who had only the rules, showed five more false proofs with one cause, and it is in v0.2.98 too. Ten functions of the run time counted as harmless (`_runtime_is_quiet`), by their names. Two
of them call the program:

- `cell-new` and `atomic-cell-new` allocate. `Rc.new(v, alloc : .Some(a))` calls `alloc` of the caller's allocator, whose state may be a local of the function that is proved. Without an `alloc` the block comes from the
  root module's `global_allocator`, which may be the program's as well (`tests/prove-yir/own-heap.yo`).
- `rc-decr` and `rc-decr-atomic` release. At the last count they run the destructor of what the cell holds, and `free` of the allocator that placed it.

Reading the C behind each of the ten showed a third: `rc-incr` and `rc-forget-payload` call nothing, but they write a word behind the address that they are given, and `unsafe(__yo_incr_rc(p))` may give
them any (`counted_wrong` in `tests/prove-yir/program-code.yo`). And two statements that are no call allocate: a literal of a counted type and a future of a function value.

Now `panic` and `errno` are harmless and no other function of the run time is. PROOF_KERNEL §11.3 has the C behind each ("The run time"). `tests/prove-yir/program-code.yo` and `own-heap.yo` have nine
programs that fail at run time. The compiler with the first repair alone reports seven of them `proved`; the two with a `Box` it did not prove for another reason.

## The third part: names that run code

The same reader, in a second pass, showed nine more, in v0.2.98 as well:

- A use of a `thread_local` runs its initializer when the thread uses it first. YIR has it as a global like any other, so a read, a write, a borrow, a clause and a loop all missed it (`tests/prove-yir/names-that-run.yo`).
- A name of a C header may be a macro. The read may write, and it was kept as one value, so `TICK == TICK` was proved and false (`tests/prove-yir/c-names.yo`).
- A signal handler ran in a sleep. A handler can run anywhere, so this is a promise of whoever writes one, and the manual names it now. A sleep is no longer harmless either.

One more came out of asking what each statement does in C that YIR does not show: a plain load of an `atomic_int` is an acquire, so `while(i32(s.done) == i32(0), ())` makes the other thread's writes visible,
and a fact from before the loop lived on (`waited_wrong` in `names-that-run.yo`).
