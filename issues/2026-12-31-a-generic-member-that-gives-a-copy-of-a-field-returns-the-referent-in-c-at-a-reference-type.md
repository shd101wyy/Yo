# A generic member that gives a copy of a field returns the referent in C at a reference type

**Severity:** S2: a right program passes `yo check` and its C does not compile.

- Filed 2026-12-31, found when `scripts/origins-unsound.sh` began to compile the programs of `tests/origins/facts/review/`. The compiler of
  develop after v0.2.97 does the same.

## Reproducer

```yo
{ String } :: import("std/string");
Slot :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
impl(generic(E : Type), where(E <: Copy), Slot(E), pull : (fn(self : &Self) -> E)(self.v));
main :: (fn() -> unit)({
  x := String.from("a");
  s := Slot(&String)(v : &x);
  _y := s.pull();
});
export(main);
```

```text
s1.c:2688:10: error: returning '__yo_t_2281597673149849002' (aka 'struct __yo_t_3487840714696099421_struct') from a function with
incompatible result type 'const __yo_t_2281597673149849002 *'
```

## Root cause (not traced)

At `E := &String` the result is the reference that the field holds. The emitted `return` reads through it. The neighbour
`2026-12-21-a-generic-field-lend-at-a-str-reference-type-argument-returns-the-field-value-in-c.md` is the lend `&self.x` of such a field.

## Test

The reproducer, compiled and run. `tests/origins/facts/review/bound-gives-result-pos.yo` has the same member, and is checked and not run until this is fixed
(`// not run:`, `scripts/origins-unsound.sh`).
