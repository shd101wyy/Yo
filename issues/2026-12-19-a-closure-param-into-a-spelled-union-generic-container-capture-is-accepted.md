# A closure's per-call parameter into a spelled-union generic container capture is accepted (ASan heap-use-after-free)

**Severity:** S3 — a wall (E0909) rejects what the planned union rule should; no build accepts the unsound program
(re-triage 2026-12-22, below). Filed as S1: soundness hole with a measured heap-use-after-free in safe code: a closure literal stores its
per-call reference parameter into a `&mut` capture of a generic container whose type spells a union, and reading the
container after `each` returns accesses the freed buffer of `each`'s local.

Found 2026-12-19 by the v0.2.91 lane `c1` while reproducing the study's unsound corpus row
`closure-param-into-capture` (`plans/backlog/REFERENCES_AND_ORIGINS.md` §8, `plans/archive/D43_STEP3_N2_DESIGN.md`
N2c) on the N2c-walled tree (`ArrayList(&…)` is E0909). The same shape through a user generic container
`Stack(T)` reproduces, and the same root cause as the lane's other S1 (the missing `ValueSlot` arms in
`origin_param_names_of` and `_argument_origin_pairs`).

## Reproducer

`tests/origins/unsound/generic-value-slot-spelled-closure-param-into-capture.yo`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Stack :: (fn(comptime(T) : Type) -> comptime(Type))(struct(top : Option(T), n : usize));
impl(
  generic(T : Type),
  Stack(T),
  push : (fn(self : &mut Self, v : T) -> unit)({
    self.top = .Some(v);
    self.n = (self.n + usize(1));
  })
);
_each :: (fn(f : &mut Impl(FnMut(v : &String) -> unit)) -> unit)({
  k := String.from("0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz");
  f(&k);
});
main :: (fn() -> unit)({
  x := String.from("x");
  mut(st) := Stack(&(String, x))(top : .None, n : usize(0));
  _each({ s : &mut st }(v : &String) => {
    s.push(v);
  });
  match(&st.top, .Some(r) => println(`OUT: ${r.*.as_str()}`), .None => println("none"));
  ()
});
export(main);
```

Stage 1 built from `e32583c442` (the lane's base before merging `de6ba802d7`):

```bash
yo check tests/origins/unsound/generic-value-slot-spelled-closure-param-into-capture.yo --std-path ./std
# rc=0, "evaluator OK" — accepted; expected E0909 at the store in the literal's body (walled, see Resolution).
yo compile tests/origins/unsound/generic-value-slot-spelled-closure-param-into-capture.yo --std-path ./std \
  --optimize 1 --sanitize address --cc clang -o /tmp/real-B.bin
ASAN_OPTIONS=detect_stack_use_after_return=1 /tmp/real-B.bin
```

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x7c6ff63e0020 at pc 0x5555556775e5 ...
READ of size 72 at 0x7c6ff63e0020 thread T1
0x7c6ff63e0020 is located 0 bytes inside of 72-byte region [0x7c6ff63e0020,0x7c6ff63e0068)
SUMMARY: AddressSanitizer: heap-use-after-free
```

The freed region is `_each`'s `String` local `k`; `main` reads it after `_each` returned.

## Root cause

The call `s.push(v)` in the closure body has the receiver `s : &mut st` and the value argument `v : &String`. The
specialized `push` slot for `v` is R3's `ValueSlot(&(String, x))` (the by-value slot `v : T` at `T := &(String,
x)`). `lend_through` step 1 fixes `x` from `s` (`[n2b] lend-through &mut arg s: place=s atom=true fixed=1`); step 3
computes `w_names = [x]` and runs `_lend_through_solve`, but `_argument_origin_pairs(v, ValueSlot(&(String, x)))`
falls through to `_origin_position_pairs(ValueSlot(Reference(...)), &(String, v#0))`, which pairs nothing
(`Rc(.ValueSlot(op_av))` unwraps the a side only, and the p side's `Reference` arm needs `a_ty` to be a `Reference`
as well — it is read off the parameter and is, but the slot side is a `ValueSlot` and the generic `match` on `p`
never reaches its `Reference` arm before the first `match` on `a` returns — the missing piece is the `ValueSlot`
arm of `_argument_origin_pairs`). `names_it` stays false, `solved` is empty, no write-back reaches `_capture_store`,
and no E0923 is raised. The elided-origin form (`Stack(&String)`) rejects the same literal E0923 (the elided
`by_type_argument` path).

## Fix

The same two arms as
`issues/2026-12-19-a-generic-containers-spelled-origin-value-slot-is-not-paired-by-lend-through.md`
(`origin_param_names_of` in `src/evaluator/utils.yo` looks through `ValueSlot`; `_argument_origin_pairs` in
`src/evaluator/calls/function.yo` recurses into the reference arm when the `ValueSlot` holds a reference) pair the
value slot for a spelled holder, but this shape is still accepted by pairing alone: the specialized method slot
`v : T` at `T := &(String, v)` is minted from the argument's type, so the argument pairs against a slot spelling its
own origin instead of the container's declared `x`. `lend_through` step 3 now calls
`_wall_value_slot_outside_container` (`src/evaluator/calls/function.yo`): for a ground spelled receiver whose
declared origins name runtime bindings, a `ValueSlot` reference argument whose origin names are not in `w_names`
raises E0909 with the N2c text naming the minted slot, the container's declared origin and the argument's origin.

## Resolution

Open. The direct-lend spelling is walled (E0909); the local-variable (`r := &y; s.push(r)`), helper-result (`s.push(pick(&y))`) and capture-list borrow (`ry : &y` stored through the captured `s`) spellings are now also walled on the argument's origin (E0909), and the capture-list borrow's outer place is accepted when the container's union names it; the per-call closure parameter (`v : &String`) itself is the remaining open part (E0909 by the wall, C1's union rule replaces the wall).

## Tests

`tests/origins/unsound/generic-value-slot-spelled-closure-param-into-capture.yo` (`expect: E0909`) and its positive twin `-pos.yo` (the closure stores the captured `rx : &x` inside `st`'s union; ASan-clean). The new spellings: `generic-value-slot-spelled-store-outside-union-via-local.yo` / `-via-helper.yo` (E0909) with their `-pos.yo` twins (`(x, y)` union accepts them), `generic-value-slot-spelled-two-mut-pushes-via-local.yo` / `-via-helper.yo` (E0911) with their `-pos.yo` twins, `generic-value-slot-spelled-static-arg.yo` (`expect: accept`), and for capture-list borrows `generic-value-slot-spelled-closure-capture-outside-union.yo` (E0909) with `generic-value-slot-spelled-closure-capture-in-union.yo` (accept).

## Re-triage 2026-12-22

S1 to S3. The reproducer is rejected on v0.2.91 and on develop at `1ed05e758f`: E0909 through `Stack(&(String, x))`
and through `ArrayList` at the same value type (#2601), so no build compiles the use-after-free. What stays open: the
wall (`_wall_value_slot_outside_container`), not the union rule, rejects it.
