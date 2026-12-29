# A drop at the end of a `match` over a lent `try` is not seen by the borrow checkers

**Severity:** S1 (a use after free from safe code, accepted by v0.2.95, v0.2.96 and develop)

**Status:** fixed in v0.2.97. The repair is at the end.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: (fn(comptime(o) : Origin) -> comptime(Type))(struct(r : &(str, o), n : i32));
impl(generic(o : Origin), D(o), Drop(drop : (fn(self : &mut Self) -> unit)(println(self.r))));
mk :: (fn(generic(o : Origin), r : &(str, o)) -> Result(D(o), String))(.Ok(D(o)(r : r, n : i32(1))));
g :: (fn() -> Result(unit, String))({
  mut(s) := String.from("a long text on the heap that moves");
  match(
    &try(mk(s.as_str())),
    d => {
      println(&d.n);
      s.push_str(" when it grows by another long text, which it does here");
    }
  );
  .Ok(())
});
main :: (fn() -> unit)(match(g(), .Ok(_) => (), .Err(e) => println(&e)));
export(main);
```

`d` borrows from the value that `try` gives. That value lives until the end of the `match`, where its `Drop` prints the text of
`s`; `s.push_str` has moved the text by then. Both checkers accept the program (v0.2.95, and 217fbda619 of v0.2.97 with
`YO_BORROW_FACTS=pass` and with both). Under `--sanitize address`: heap-use-after-free, with either compiler. With `s : &String`
in the place of the text and `mk(&s).unwrap()` in the place of the `try`, the pass refuses it (E0911) and the tree checker does not.

## Root cause

The loan-facts pass: the lowered body has no `drop` for the temporary, so the read in its `Drop` is no use of the loan.
The evaluator schedules the drop under the name of a variable, the walk finds no local for it, and leaves it out with the
note `left out: a scheduled drop of a variable with no local` (`YO_YIR=survey`). Every drop that is left out so can be such a hole.

The tree checker: see the repair.

## The same without a `Drop` that reads

`match(&try(f(k)), …)`: the value that `try` gives has a temporary of its own, the `match` lends it, and the C drops it after
the `match`. The lowered body has the temporary and its `storage_dead`, and no `drop`.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
T :: enum(Bits(n : u32), Name(s : String));
term :: (fn(k : i32) -> Result(Rc(T), String))(
  cond(
    (k == i32(0)) => .Ok(Rc.new(T.Bits(n : u32(3)))),
    (k == i32(1)) => .Ok(Rc.new(T.Name(s : String.from("a long name on the heap of the term")))),
    true => .Err(String.from("a long error text on the heap"))
  )
);
bits :: (fn(k : i32) -> Result(u32, String))(
  match(
    &try(term(k)),
    Rc(.Bits(n)) => if(n.* == u32(3), .Ok(n.*), .Err(String.from("no truth value, a long text"))),
    _ => .Err(String.from("another long text on the heap"))
  )
);
main :: (fn() -> unit)({
  for(i32(0) .. i32(3), k => match(bits(k), .Ok(n) => println(&n), .Err(e) => println(&e)));
});
export(main);
```

`YO_YIR=survey yo check` prints

```text
[yir] V8 leak: body fixme.yo:6:3: _2 may still hold a value with drop glue at s41, where its storage ends: on some path it is neither moved out nor dropped at s41
```

The program compiled with `--sanitize address` ends with 0 and reports no leak (Linux, `detect_leaks=1`), so the C has the drop.

## How often it is in the tree

Rule V8 reports it 46 times in the compiler's own bodies, in v0.2.96 as in 217fbda619, and nowhere in std:

| Body | Count |
| --- | --- |
| `src/evaluator/builtins/build.yo:1006` (`evaluate_yo_build_functions`) | 45 |
| `src/verifier/lean/graph.yo:479` (`_truth`) | 1 |

`_truth` is the program above. The 45 were taken to have the same cause and do not: they are a leak in the C,
`2026-12-29-the-value-of-a-try-leaks-when-a-later-argument-leaves.md`.

## Repair

**The `try`.** The evaluator gives the written `try(…)` node a temporary, and the node the `try` is lowered to is another one.
The walk bound the temporary's name to no local, so the drop scheduled under that name found none. `lower_recorded`
(`src/evaluator/yir-build/lowered.yo`) now binds the written node's temporary to the local of the node it became. The body then has
`drop(_2, scope, uses-origins)`, and the pass refuses the program: E0911.

**Every other drop of the kind.** A drop whose variable has no local is still left out, and the note no longer has to be believed.
A value the body holds is in a local, and rule V8 of the validator finds a local with drop glue that some path neither
drops nor moves. Such a finding was a count. It is now a fault of the lowering (`_validated`), so `scripts/yir-lower-all.sh`,
the internal tests and every run that prints from the lowered bodies fail on it. Two things had to be put right first:

- An enum the body never takes apart is one value. V8 called a missing drop of it `variant-not-stated`, a class that is only reported.
- `unsafe.cast(&held, Rc(T))` gives a view of what `held` owns. V8 asked for a drop of the view, which is no leak.

With the `try` repaired, V8 still found 46 values in `src/`: the 45 of `build.yo`, and one in `src/types/utils.yo`, where the lowering
of `__yo_ptr_eq(&a(i), &b(i))` moved the first handle out of its list into a temporary (the C compares the two and takes neither). It
is lent now.

**What the left-out drops are.** `YO_YIR=survey` counted 735 of them over std. None is a value the body holds:

| Class | What has no local |
| --- | --- |
| at an exit | a variable that is declared after the exit, or not made on the path to it (in `match(it.next(), …)`, the parts of another arm) |
| at a scope's end | a temporary whose value the call or the literal wrote where it was going: an argument taken by value, a field, the result |
| at a scope's end | the old value of an assignment, or a scrutinee taken by value, in the trial of a generic body: `Option(T)` has no known glue there, and each instance is judged with its own types |
| at a scope's end | a name of a closure's or a future's literal, listed by the body around it: the literal is a body of its own |

**The tree checker** accepts the program still. In a `match` over a lent temporary it gives the arm's bindings a place of their own to
point into (`origin_scrutinee_temporary_place`), so it sees what points into the temporary. What the temporary itself points into (`s`)
is recorded for no place: loans are kept for bindings, and a temporary has none. The same goes for a temporary that is a receiver, an
operand or the left side of `&&`. The two checkers must both accept a program, so the program is refused.
No rule is added to the tree checker, which goes away.

Tests: `tests/origins/unsound/temporary-drop-reads-*.yo` (`try`, `unwrap`, a call, an `Option`, `if`, a block, nested matches, an argument,
an operand, a condition, a future, a closure, and the counterparts that are accepted), and `tests/internal/yir-validator.test.yo`.
