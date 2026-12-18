# A closure forwarding a captured `FnMut` through two generic calls calls the last specialization's closure

**Severity:** S2. Wrong code, silently: the program compiles and runs, and a call reaches another call site's closure.

Found 2026-12-18 by the v0.2.91 lane `btreeset`. `BTreeSet.retain` first forwarded its predicate to
`BTreeMap.retain` in a capturing closure, and `BTreeMap.retain` forwards it again to `ArrayList.retain`. A test
that called `retain` twice, first with `x > 0` and then with `false`, saw the first call drop every element. It
reproduces on a stage 1 built from develop `bee4c4dcb`.

## Reproducer

`issues/repros/2026-12-18-a-closure-forwarding-a-captured-fnmut-through-two-generic-calls-calls-the-last-specializations-closure.yo`:

```yo
{ println } :: import("std/fmt");
inner :: (fn(keep : &mut Impl(FnMut(k : &i32) -> bool)) -> bool)(keep(&i32(1)));
mid :: (fn(keep : &mut Impl(FnMut(k : &i32) -> bool)) -> bool)(
  inner(
    &mut ({ keep : &mut keep.* }(k : &i32) => keep(k))
  )
);
outer :: (fn(keep : &mut Impl(FnMut(k : &i32) -> bool)) -> bool)(
  mid(
    &mut ({ keep : &mut keep.* }(k : &i32) => keep(k))
  )
);
main :: (fn() -> unit)({
  a := outer(&mut ((x : &i32) => true));
  b := outer(&mut ((x : &i32) => false));
  println(`outer: ${a} ${b} (expect true false)`);
  c := mid(&mut ((x : &i32) => true));
  d := mid(&mut ((x : &i32) => false));
  println(`mid: ${c} ${d} (expect true false)`);
});
export(main);
```

```text
outer: false false (expect true false)
mid: true false (expect true false)
```

One forwarding level (`mid`) is right; two (`outer` → `mid` → `inner`) are wrong for every call but the last.

## Root cause

A call through a closure-typed value whose concrete type is a capture struct is emitted as a static call:
`generate_other_function_call` (`src/codegen/exprs/other-fn-call.yo`, "Piece C") looks the capture struct's `id` up
in `impl_closure_call_map` and calls the closure function registered there. The map is keyed by that id
(`src/codegen/exprs/closures.yo`), so one id must mean one closure instance.

The id comes from `cap_key` (`src/evaluator/utils/closure.yo`): the closure's source position, its signature, and
each field's label and `type_to_string`. A field whose type IS a `SomeT` also appends its resolution's C identity
(`issues/fixed/2026-10-16-a-generic-io-async-body-shares-one-capture-struct-across-futures-of-one-generic-producer.md`),
but a field whose `SomeT` sits INSIDE the type did not. `outer`'s closure captures `keep : &mut F`, with `F` the
`Impl(FnMut)` parameter. Its two instances (`F` = the `true` closure, `F` = the `false` closure) printed the same key,
so they got ONE capture-struct id (`capture_7322213112915017688` in the emitted C), while their C types still differed
(`type_key` follows the resolution). Each instance registered its closure function under that id, the last one won,
and `mid`'s closure, calling `keep(k)` through the capture, reached the second `outer` closure from both chains.

One forwarding level works because the call in `inner` is through a parameter whose value is the closure itself:
`mid`'s closures are distinct literals with distinct positions, so their ids already differ.

## Fix

`cap_key` walks a non-`SomeT` field type's nested `SomeT`s (`get_all_some_types`) and appends `@nres:` plus the
`type_key` of each one's concrete resolution (`resolution_chain_end`). Two instances whose captured references point
at different types now get two capture structs, and each registers its own closure. A resolution that still ends in a
`SomeT` adds nothing, so a definition-time trial does not mint a fresh struct per evaluation.

`BTreeSet.retain` forwards through `BTreeMap.retain` again (`std/collections/btree-set.yo`), as `HashSet.retain`
forwards through `HashMap.retain`; `tests/collections/btree-set.test.yo`'s retain test calls it twice with different
predicates.

## Test

`tests/closure-param-forwarding.test.yo`, "a closure forwarding a captured FnMut through two generic calls calls its
own closure": the reproducer's three functions; it failed before the fix (exit code 6) and passes after.
