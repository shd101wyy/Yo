# A `&Dyn(T)` bound out of an `Option` and rewrapped in `.Some` emits a dereference of the fat pointer

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2 — a program `yo check` accepts fails in the C compiler ("indirection requires pointer operand").
Returning the original `Option` instead of rebuilding it is the workaround (`std/error`'s `ErrorChain.next`
uses it).

- Filed: 2026-12-11 by the `v88-p14` lane (STD_RUST_ALIGNMENT P-4 row 14, the lending `error_chain`).
- Reproduces with the v0.2.87 seed over the tree std. A thin reference (`Option(&i32)`) compiles and runs.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
Speak :: trait(say : (fn(self : &Self) -> i32));
Leaf :: struct(n : i32);
impl(Leaf, Speak(say : (fn(self : &Self) -> i32)(self.n)));
again :: (fn(o : Option(&Dyn(Speak))) -> Option(&Dyn(Speak)))(
  match(o, .Some(c) => .Some(c), .None => .None)
);
main :: (fn() -> unit)({
  l := Leaf(n : i32(7));
  (d : &Dyn(Speak)) = dyn(&l);
  match(again(.Some(d)), .Some(x) => println(`${x.say()}`), .None => ());
  ()
});
export(main);
```

```text
$ yo compile tmp/fixme.yo
tmp/fixme.c:2571:192: error: indirection requires pointer operand ('__yo_t_2547837728075095372' invalid)
    ... .data = { .__yo_v_Some = { .__yo_v_value = ((*__yo_v_c)) } } };
yo: error: compile: C compiler failed (exit 1)
```

## Root cause

Not traced to a line. The payload binding `c` is a `&Dyn(Speak)`, a fat pointer (data + vtable) held by value. The
variant constructor's argument is emitted as a read through a thin reference binding (`(*c)`), the shape a
`&i32` payload binding would need when it is bound by address. The sibling for a slice reborrow in a tuple literal is
`issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md` (fixed by #2431, which does not cover this case: still reproduced after it); both are
an unsized reference treated as a thin one at a constructor argument.

## Fix

Emit a fat reference payload binding as its value at a constructor argument. The fix adds the reproducer as a test
(`tests/dyn-pointer-kinds.test.yo`: the rewrapped `Option(&Dyn(Speak))` dispatches `say`).
