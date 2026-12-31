# An origin-parameterized recursive enum with a reference payload gets two C types for an `Option` over two origins

**Severity:** S2 — `_RecList :: (fn(comptime(p) : Origin) -> comptime(Type))(enum(End, More(v : i32, next : Option(&(_RecList(p), p)))))` compiled with two origins (`_RecList(static).End`, then `_RecList(a).More(v : …, next : .Some(&a))`) fails the C compiler with `incompatible pointer types` (`-Wincompatible-pointer-types`): the `Option` payload's pointer type is `const <Option(&_RecList(origin(p)))> *` referring to one `_RecList` instance while the `More` variant built is the other instance's enum. Reproduces on a stage 1 built from `6ce22b1f10` with the RN fix; not the recursion placeholder leak (fixed in `ea931aff0c`), a distinct enum/origin identity problem.

**Found:** 2026-12-19, checking the enum twin of RN bug 1 (`tests/recursive-enum.test.yo`, `tmp/rn1-rec/enumdiff.test.yo`). **Fixed:** 2026-12-28, v0.2.96.

## Reproducer

```yo
{ assert } :: import("std/assert");
_RecList :: (fn(comptime(p) : Origin) -> comptime(Type))(enum(End, More(v : i32, next : Option(&(_RecList(p), p)))));
_rec_len :: (fn(generic(p : Origin), l : &_RecList(p)) -> i32)(
  match(l, .End => i32(0), .More(_, next) => match(next, .Some(c) => (i32(1) + _rec_len(c)), .None => i32(1)))
);
test("enum diff origins", {
  mut(a) := _RecList(static).End;
  mut(b) := _RecList(a).More(v : i32(1), next : .Some(&a));
  assert(_rec_len(&b) == i32(1), "one More over End");
});
```

On `bin-rn1` (head `6ce22b1f10`):

```text
./tmp/rn1-rec/.yo_selftest_batch_3179750_1_0.bin.c:9323:191: error: incompatible pointer types initializing 'const __yo_t_13669534071189679397 *' (aka 'const struct __yo_t_13669534071189679397_struct *') with an expression of type '__yo_t_8328471355432106604 *' (aka 'struct __yo_t_8328471355432106604_struct *') [-Werror,-Wincompatible-pointer-types]
```

The same shape with both constructions over one origin (`_RecList(x).End`, `_RecList(x).More(…)`) compiles and runs and `_rec_len` returns the right lengths (1 for one `More` over `End`, 2 for two). The struct twin (`_RecNode`) compiles and runs correctly with two origins: there `_RecNode(static)` and `_RecNode(origin(p))` are one C type, while the enum's two instances are two C types (`__yo_t_3241337674369370473` for `_RecList(static)` and `__yo_t_1156057875301629638` for `_RecList(origin(p))`), so the `More` payload built from `_RecList(static)`'s value is assigned into an `Option` whose payload points at the other instance.

## Root cause

`type_key` (`src/types/type-key.yo`), whose text names the C type, expands an enum's payloads and cuts where the enum occurs inside itself. It knew the enum again by the instance's id. Two instances that differ in an origin only have two ids, and the payload of `_RecList(a)` names the instance made first, so that one was expanded once more before the cut. The key of `_RecList(a)` was one level longer than the key of `_RecList(static)`, although no key holds an origin. The guard also asked whether the *instance* was recursive, and an instance whose payload names another finished instance held no shell of its own. The struct arm heads its guard by the constructor, which is why the struct twin had one type.

## Reproduces without the arena code

Yes — plain enum plus `Option(&(…))`, no arena types. It also reproduces on develop with the v0.2.90 seed (a coordinator probe: `rec-bin.c: error: incompatible pointer types initializing 'void *const *' … [-Werror,-Wincompatible-pointer-types]`), so it is pre-existing, not introduced by RN.

## Fix

The guard knows an enum again by its declaration and its type arguments, as the cut spells it, and recursion is recorded for the declaration (`mark_enum_recursive`, `src/types/guards.yo`). An instance with a value argument keeps its id there: the value is erased from the arguments.

## Tests

`tests/recursive-enum.test.yo`: "two origins are one C type" and "one C type per type argument".
