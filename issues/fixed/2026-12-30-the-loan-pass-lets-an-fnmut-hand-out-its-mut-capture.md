# The loan pass lets an `FnMut` closure hand out what its `&mut` capture refers to

**Severity:** S2

**Status:** fixed in v0.2.98.

The loan pass accepts a closure whose result is made through its `&mut` capture. Two calls then give two references to one place, and a
write through one frees what the other reads.

No release accepts the program: the tree checker refuses it, and both checkers must accept. It was found while listing what only the
tree checker still refuses, before that checker is deleted (`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
call :: (fn(generic(U : Type), f : &mut Impl(FnMut() -> U)) -> U)(f());
main :: (fn() -> unit)({
  mut(x) := String.from("a string long enough for the heap, quite long");
  (mut(f) : Impl(FnMut() -> Option(&mut String))) = ({ &mut x }() => Option(&mut String).Some(&mut x.*));
  (a : &str) = match(call(&mut f), .Some(p) => p.as_str(), .None => "none");
  match(
    call(&mut f),
    .Some(p) => {
      p.* = String.from("another string that is long enough too");
    },
    .None => ()
  );
  println(a);
});
export(main);
```

**Cause.** The pass kept two results of one `FnMut` apart by the loan of the receiver, which the result held. That works where the slot
writes the reference itself. Where the callee has a type variable there (`-> U`), the result holds what the closure holds and not the
loan of one call, which `U` cannot name.

**Fix.** `_of_mut_capture` (`src/evaluator/loans/solve.yo`): in a closure that can be called again, a loan reached from the capture record
through `&mut` only may not go into a named origin (E0912), as in Rust. An `FnOnce` literal with a capture list runs once and may do it.

**Tests.** `tests/origins/unsound/fnmut-*`, `fnonce-gives-its-mut-capture-pos`.
