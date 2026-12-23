# A local that holds a reference cannot be stored in a value the function returns (E0912)

**Severity:** S2 — a correct program is rejected: `s := x; .Some(s)` with `x : &i32` a parameter. Rust accepts it.

**Found:** 2026-12-23, by lane `v93-ref-reads`, in a test of `try` over a reference payload. Reproduces with v0.2.91 and with develop 15bbad2141.

## Reproducer

```yo
f :: (fn(x : &i32) -> Option(&i32))({
  s := x;
  .Some(s)
});
main :: (fn() -> unit)({
  n := i32(1);
  _ := f(&n).is_none();
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `s`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
```

| Body, with `x : &i32` | Result type | Verdict |
| --- | --- | --- |
| `.Some(x)` | `Option(&i32)` | accepted |
| `s := x; .Some(s)` | `Option(&i32)` | E0912 |
| `s := x; Option(&i32).Some(s)` | `Option(&i32)` | E0912 |
| `(s : &i32) = x; .Some(s)` | `Option(&i32)` | E0912 |
| `s := &x.*; .Some(s)` | `Option(&i32)` | E0912 |
| `s := x; H(x)(r : s, n : i32(1))`, a struct with a `&(i32, p)` field | `H(x)` | E0912 |
| `s := xs.index(i); .Some(s)`, `s := try(xs.get(i)); .Some(s)` | `Option(&String)` | E0912 |
| `s := x; (s, i32(1))` | `Tuple(&i32, i32)` | accepted |
| `s := x; s` | `&i32` | accepted |
| `cond(c => { s := x; .Some(s) }, true => .None)` | `Option(&i32)` | accepted |
| `match(xs.get(i), .Some(v) => .Some(v), .None => .None)` | `Option(&String)` | accepted |

The workaround is to write the source at the constructor, or to `match`.

## Root cause

A bare reference name at a constructor's reference slot is recorded as a lend of the name's own place (`expr_info_set_converted_runtime_type`), which codegen needs. `_origin_of_into` (`src/evaluator/utils.yo`), "R-LEND (recorded form, T9)", reads the record as the origin and pushes `s`, beside `x`, which is right. `YO_DEBUG_ORIGIN=1` prints `[x(imm), s(imm)]`. A copy of a `&T` holds what the name holds and not the name.

`issues/2026-12-10-a-local-reference-to-a-reference-returned-in-an-option-names-itself.md` is the same rule at a `&&T`. Its remark that the `&i32` form checks does not hold any more.

## Fix (not made)

In that branch, a shared reference binding read as the reference (`is_reference_read`, mode `&`) belongs to R-READ, below it. A `&mut` name must stay as it is: there the store reborrows the name. The change makes programs pass that are refused today, so it waits for the branch of VERDICTS-134, which rewrites what `origin_of` answers for such a name and refuses an origin it cannot name at a spelled one.

## Rows (written, branch `v0293/returned-ref-local`)

`tests/origins/unsound/ret-ref-local-*.yo`: the control `ret-ref-local-pos.yo`, refused today, has nine correct shapes; eleven rows must stay rejected. Today each of those that returns a borrow of a local names that local (`n`), not the name `s` that holds it, so the fix does not lose them.
