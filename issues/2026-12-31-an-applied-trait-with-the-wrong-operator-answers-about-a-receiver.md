# An applied trait with the wrong operator answers about a receiver

**Severity:** S3 — Diagnostics only, but it is the first error a model meets when it writes Rust's form.

**Status:** OPEN. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
count :: (fn(n : i32) -> Impl(Iterator(Item = i32)))(
  gen({ n }() => {
    yield(n);
  })
);
main :: (fn() -> unit)({
  println(`ok`);
});
export(main);
```

**Output:**

```text
error: Receiver type is undefined when implementing trait.
Please use "impl" to specify the receiver type explicitly.
```

The same for `Item : i32`, `Item :: i32` and `Item == i32`, in a `where`, an `Impl` and a `Dyn`.

**Expected:** a coded error that names the form, with a repair.

**Cause:** `src/evaluator/calls/function.yo:17118`: a call of a trait with no `:=` argument is taken as an impl
entry and reaches `try_to_implement_trait_with_arguments_by_trait_type`, whose first check is the receiver.

**Planned repair (v0.2.99):** `Item :: i32` becomes the one accepted form (v0.2.98 accepts it beside `:=`), and `:=`, `=`, `==` and, outside an `impl`, `:` get a coded error whose repair writes `::`.
