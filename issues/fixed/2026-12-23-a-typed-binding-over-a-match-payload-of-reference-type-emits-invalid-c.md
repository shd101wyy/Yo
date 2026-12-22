# A typed binding over a `match` arm's reference payload emits invalid C

**Severity:** S2 — `yo check` accepts the program and the C compiler refuses it.

**Found:** 2026-12-22, while fixing `issues/fixed/2026-12-22-try-over-a-reference-payload-is-e0926-naming-an-internal-binding.md`. Reproduces with the released v0.2.91.

**Fixed:** 2026-12-23, v0.2.93.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(xs : &ArrayList(String)) -> Option(usize))({
  (r : &String) = match(xs.get(usize(0)), .Some(v) => v, .None => return(.None));
  .Some(r.len())
});
```

```text
error: assigning to 'const T *' from incompatible type 'T'; take the address with &
    temp = (*__yo_v_v);
```

The same for a `&mut T` payload, and for an arm that names a parameter (`.None => other`) beside a payload's name. A `cond` whose arms name parameters compiled.

## Root cause

A name read as the reference it holds is emitted as its place, `(*v)`, and a chain that yields it takes the pointer instead when the name is noted as a chain leaf (`note_chain_ref_leaves`). `evaluate_annotated_reference_binding` (`src/evaluator/exprs/initialization-assignment.yo`) noted the leaves only when a walk before the evaluation knew every one of them to be a reference. A `match` payload's name has no binding yet at that point, so nothing was noted, although the declared type makes each leaf read as a reference.

## Fix

After the evaluation, when the initializer is a reference, the names its arms yield (`result_chain_names`) are noted. The borrow was tracked already: a write to the source while the binding is live is E0911, before the fix too.

## Tests

`tests/origins/reference-read-rule.test.yo`, "A match payload of reference type at a typed binding is the reference"; `tests/origins/unsound/match-payload-typed-binding.yo`.
