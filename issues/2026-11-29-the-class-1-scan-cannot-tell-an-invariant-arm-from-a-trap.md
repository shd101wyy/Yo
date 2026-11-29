# The class-1 scan lists an invariant arm as an UNGATED trapping extraction

**Severity:** S3 — a std method of `Option`/`Result` that cannot abort fails `tests/internal/memory-safety-paths.test.yo` ("class-1 scan: every trapping Option/Result extraction in the prelude is gated") as soon as its body carries an arm that cannot run and ends in `__yo_panic`; the failure is in the guard, not in user code, and the D7 safe-mode ban itself is intact.

**Found:** 2026-11-29, by the v0.2.81 integration battery (run 46245452562) on the union of STD_RUST_ALIGNMENT S-2, whose `Option.insert` and `Option.get_or_insert_with` are the first two prelude methods with such an arm.

## Reproducer

A method of an `Option(T)` impl in `std/prelude.yo` whose name is not one of `unwrap`, `expect`, `unwrap_err`, `expect_err`, and whose body holds an arm that cannot run (this is the shipped `Option.insert`):

```yo ignore
  insert : (fn(self : &mut Self, value : T) -> &mut(T, self))({
    self.* = Option(T).Some(value);
    match(
      self,
      .Some(slot) => slot,
      .None => __yo_panic("Option.insert: unreachable")
    )
  }),
```

```bash
yo test ./tests/internal/memory-safety-paths.test.yo --parallel 1
```

## Error

```
✗ class-1 scan: every trapping Option/Result extraction in the prelude is gated
    UNGATED: Option.insert (std/prelude.yo:8508)
    UNGATED: Option.get_or_insert_with (std/prelude.yo:8518)
  a trapping Option/Result extraction is missing from is_class1_panic_method_name
```

## Root cause

`scan_class1_extractions` (`src/public-safe-report.yo`) is line-based. For every method of an `impl` whose target is `Option(..)` or `Result(..)`, a line that contains `__yo_panic(` makes it record one extraction, whose status is `comptime` when the method takes `comptime(self)`, `gated` when the method's name is in `is_class1_panic_method_name` (`src/evaluator/memory-safety.yo`: the four names) and `UNGATED` otherwise. The status says nothing about whether the arm can run: an arm that cannot run and a trap read the same.

The list itself has one job, the D7 safe-mode ban: a SAFE file cannot call one of the four extractors on an `Option`/`Result`, because they abort. The prelude scan guards its blind spot, a trapping extraction that safe code reaches through a method that is not one of the four. `Option.insert` and `Option.get_or_insert_with` are not that: each stores `Some(..)` in the option and, with no code in between, takes the payload, so the `.None` arm cannot run and the method cannot abort.

Two other repairs were considered and are wrong:

- Registering the two names in `is_class1_panic_method_name` bans two methods that cannot abort from every safe file.
- Rewriting the two bodies without `__yo_panic` is not expressible: a `&mut(T, self)` to a known-`Some` payload can only be named through a destructure, whose `.None` arm needs a `&mut T` that does not exist there. The alternatives are the invariant arm (what the two methods have), an arm that recurses (which would turn a compiler bug into a hang instead of a diagnostic) and layout-casting through `MaybeUninit` or raw pointers.

## Mitigation (lands with S-2)

The test excepts exactly the two pairs (`Option`, `insert`) and (`Option`, `get_or_insert_with`), and a pair only while every `__yo_panic` line of its member is a match arm that is the whole tail of its line and reads `: unreachable")` (`_class1_is_invariant_arm`). A trap added to either member therefore fails the scan again, and a count asserts that the scan still sees exactly those two, so the exception is neither vacuous nor wider than its methods. A fixture test pins both properties: a trap beside the invariant arm is not excepted.

**Residual gap.** A trap deliberately worded `: unreachable")` at the end of its line passes the exception. That is the trust the scan already puts in the four names (it never checks what they do either); it is narrower than before this change only in being written down.

## Fix sketch (v0.2.82)

Teach the scanner to tell an invariant arm from a trap, then delete the exception list:

- either a flow fact inside the member: the arm's scrutinee is assigned `Some(..)`/`Ok(..)` on every path before the `match` and nothing else writes it in between (for `get_or_insert_with`, a closure that receives no reference to the option counts as "nothing else");
- or a marker in the source, a distinct `__yo_unreachable()` builtin that the scan lists as its own status and that `is_class1_panic_method_name` never needs to grow for.

## Test (lands with the fix)

`tests/internal/memory-safety-paths.test.yo`: the two prelude methods come out of the scan with the new status, `excepted` goes and the main test asserts that nothing is `UNGATED`; the fixture test keeps its second half (a trap beside the invariant arm is still not an invariant arm).
