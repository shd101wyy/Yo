# A drop at the end of a `match` over a lent `try` is not seen by the borrow checkers

**Severity:** S1 (a use after free from safe code, accepted by v0.2.95, v0.2.96 and develop)

**Status:** open.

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

The tree checker: not looked at.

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

`_truth` is the program above. That the 45 have the same cause is assumed from the class; their dump was not read.
`tests/yir/V8-KNOWN.tsv` has the counts, and `scripts/yir-lower-all.sh` fails when one differs.

