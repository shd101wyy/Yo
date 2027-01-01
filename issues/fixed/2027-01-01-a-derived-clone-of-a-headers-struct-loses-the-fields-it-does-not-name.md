# A derived `Clone` of a header's struct loses the fields that the Yo type does not name

**Severity:** S1: the clone is another value than the original, and nothing says so.

- Filed: 2027-01-01, found while the derived traits were tried on a struct of a C header.
- Status: fixed in v0.2.100.

## Reproducer

`rec.h`:

```c
typedef struct { uint32_t a; int on; uint64_t hidden; } Rec;
static inline Rec rec(uint32_t a, int on, uint64_t h) { Rec r = {a, on, h}; return r; }
static inline uint64_t hidden_of(Rec r) { return r.hidden; }
```

```yo
Rec :: struct(a : u32, on : bool);
c_include("\"rec.h\"", Rec : Type, rec : (fn(a : u32, on : i32, h : u64) -> Rec), hidden_of : (fn(r : Rec) -> u64));
derive(Rec, Copy, Clone);
main :: (fn() -> unit)({
  a := unsafe(rec(u32(1), i32(2), u64(77)));
  b := a.clone();
  _h := unsafe(hidden_of(b));
});
export(main);
```

`hidden_of(a)` is 77 and `hidden_of(a.clone())` was 0. A type that is `Copy` too
had a copy and a clone that differ.

## Root cause

The derived `clone` builds `Self(self.a.clone(), self.on.clone())`. C's initializer
makes each field that it does not name 0.

## Repair

The derived `clone` of a header's type copies C's whole value, and then makes the
fields that have a clone of their own in it (`_derive_clone_of_a_header`,
`src/evaluator/builtins/derive.yo`). The copy is `__yo_return_self`, which had no
lowering and no user. `Eq`, `Ord`, `Hash` and `Debug` read the named
fields, and `Default` builds a value of them: the program can say no more
(`docs/en-US/FFI.md`, "Limits").

Test: `tests/cli-cases/a-headers-type-is-the-headers-wherever-its-c-include-stands`.
