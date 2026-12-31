# A struct construction and a local `&mut` are refused under another construct's name

**Severity:** S3: the diagnostic names the wrong cause. Nothing unsound happens: each function is reported `subset` (not verified) and `verify` fails the build.

**Fixed (2026-12-31):** `yo check --report` proves both functions with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned by the CLI case `check-report-proves-through-a-bound-projection`.

Found by the Fable probes `p10` and `p11` of the Aeneas and Verus audit (`plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md` §4.2). It is the same class as `issues/fixed/2026-12-05-a-clause-calling-a-contract-free-method-blames-a-recursive-logic-function.md`: a catch-all reason printed for a construct it does not describe.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);
Point :: struct(x : i32, y : i32);

mk :: (fn(a : i32, b : i32, ensures(r == a)) -> (r : i32))({
  p := Point(x : a, y : b);
  p.x
});

local :: (fn(ensures(r == i32(5))) -> (r : i32))({
  mut(a) := i32(0);
  p := &mut a;
  p.* = i32(5);
  a
});
export(Point, mk, local);
```

`yo verify tmp/fixme.yo` (a binary built from develop `49773e099`, Z3 5.1.0):

```text
  subset   fn@fixme.yo:3 [verify] — cannot verify: call to an uncontracted, untyped callee
           Point(x : a, y : b)
  subset   fn@fixme.yo:8 [verify] — cannot verify: assignment to a non-name (field writes are outside the subset; index writes need a bound array)
           __yo_mut(p) := a
```

## What is wrong

- `Point(x : a, y : b)` is a struct construction. There is no callee and nothing to give a contract to; the missing piece is a sort for the struct. A reader of "uncontracted, untyped callee" looks for a function to annotate. VERDICTS-104 counts 212 std functions under this reason, and an unknown share of them are constructions.
- `p := &mut a` is a binding of a mutable borrow. The reason speaks of a field write and an index write, and the quoted source is the desugared `__yo_mut(p) := a`, which nobody wrote.
- A third shape gets the same reason and is close to what it says, but not what a reader needs: `xs(usize(0)) = v` on a `&mut ArrayList(i32)` parameter (probe `p12`). "index writes need a bound array" does not say that a *list* element write is outside the subset, which is the fact.

## Root cause

Both are fall-through arms of the walk in `src/verifier/vc.yo`.

- The call arm resolves a callee id from the callee's `FuncVal` or from the method table. A struct type applied to fields is neither, so `callee_id` is `.None`, no recorded expansion exists, and the arm ends in `_fail_subset(ctx, "call to an uncontracted, untyped callee", e)` (`vc.yo:7336`).
- The bind-or-assign arm asks `_binding_name_of` for the name on the left. The binder of a `&mut` binding reaches the walk as `__yo_mut(p)` and has none, so the arm falls to the branch written for an index write `a(i) = v`. That branch applies to assignments only, finds no target, and ends in `_fail_subset(ctx, "assignment to a non-name (…)", &stmt)` (`vc.yo:6766`).

## Fix

Give each construct its own reason: "struct construction (structs have no sort yet)" and "a local `&mut` binding (only a `&mut` parameter is in the subset)", quoting the source as written. When structs and local borrows enter the subset (AV1 and AV5 of the audit), both reasons disappear. Test: two fixtures under `tests/spec/fixtures/invalid/` that pin the reason text.
