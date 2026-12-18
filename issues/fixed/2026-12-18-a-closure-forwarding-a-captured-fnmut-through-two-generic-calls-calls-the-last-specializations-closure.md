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

In the emitted C (`yo compile … --emit-c --skip-c-compiler`), each `outer` call gets its own specialization of
`outer`, of its closure and of `mid`, as it should. `mid`'s closure is specialized twice too
(`closure_yo_id_14166190610910065975000002` and `…000003`), but BOTH bodies call
`closure_yo_id_7770656235950438702000002`, the closure of the SECOND `outer` specialization. The call `keep(k)` in
`mid`'s closure body has a different callee in each specialization, and the callee codegen reads is the one the last
specialization recorded: it is resolved through the AST node's shared `ExprInfo` rather than per specialization.
One level works because `mid`'s own body is re-emitted per specialization; the closure nested inside a
specialization is not.

## Workaround in std

`BTreeSet.retain` forwards once, to the entry array's `ArrayList.retain`, instead of through `BTreeMap.retain`
(`std/collections/btree-set.yo`). A caller that wraps `BTreeSet.retain`, `HashSet.retain` or `BTreeMap.retain` in a
forwarding closure of its own can still hit this.

## Test

The fix adds a test to `tests/closure-param-forwarding.test.yo` with the reproducer's
`inner`, `mid` and `outer`, asserting `outer` answers `true` and then `false`.
