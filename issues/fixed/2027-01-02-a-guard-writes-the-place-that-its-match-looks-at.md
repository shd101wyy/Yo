# A guard writes the place that its `match` looks at, and the last arm reads the old variant's payload

**Severity:** S1: a program with no `unsafe` reads a number as a pointer.

**Fixed:** v0.2.100, with `tests/origins/unsound/guard-writes-matched-place-*.yo`.

```yo ignore
N :: enum(A(n : usize), O(b : Box(i32)));
f :: (fn(r : &mut(N)) -> i32)(
  match(r,
    .A(_) => i32(0),
    (.O(_) && { r.* = .A(usize(5)); false }) => i32(1),
    .O(b) => b.*.*
  )
);
```

v0.2.99 compiles it, and the program ends with SIGSEGV at address 5: the guard puts an `.A` in the place and fails, and the last arm takes the 5 for the address of its `Box`.

## Root cause

A `match` tries its arms in order, and the last arm has no test: the evaluator proved the match exhaustive, so what the tests before it found says which variant is left. That holds while nothing changes the value between the tests. A guard runs between them, and nothing kept it from writing the place.

`match(&e, …)` was refused, since the patterns look through a `&` that a later arm reads. A reference that is matched bare, and a field or an element reached through one, is looked at in place, so no loan was live while the guard ran. Where the last arm binds nothing, `match(&e, …)` was accepted too: nothing read the `&` after the guard.

Testing the last arm again would not be enough: a part that an earlier test looked at can change as well.

## Fix

The `match` lends the matched place, shared, from the first test to the end of each guard, whatever form the scrutinee has (E0911). The same holds for what the bindings of the arm reach, because the guard runs after they are made: the part that a binding of a consuming `match` took, which goes back when the guard fails, and the place that a `&mut` binding refers to. A `&mut` binding becomes one when the guard has held, so a guard may read the matched place beside it, and the body of an arm writes the place as before.

The same fault had a second way in: a guard can leave the value alone and point the matched reference at another one. `match(r, .A(_) => …, (.O(_) && { r = &b0; false }) => …, .O(b) => b.*.*)` with `b0 := N.A(usize(5))` reads the 5 as an address too, since each arm looks up `r.*` again. So the `match` also lends each reference on the way to the place, for itself alone: the guard may not write `r`, and may write what stands beside it.

A guard that always holds, or that no arm with a payload follows, is refused as well: the rule does not depend on the other arms.

One right shape is refused now, as in Rust: in `match(&mut e, …)` a guard may not read `e` by its name, where until now it could if no later arm looked at it. The `match` looks through a `&mut` of `e` to the end of each guard. The guard reads it through a binding, or the `match` takes `&e`.
