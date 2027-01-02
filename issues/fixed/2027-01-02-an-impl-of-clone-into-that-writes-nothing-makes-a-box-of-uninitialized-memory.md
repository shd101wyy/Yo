# An impl of `CloneInto` that writes nothing makes a `Box` of uninitialized memory

**Severity:** S1: a program without `unsafe` uses uninitialized memory as a value. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
S :: struct(t : String, n : u64, m : u64);
impl(S, CloneInto(clone_into : (fn(self : &Self, dst : *Self) -> unit)({})));
main :: (fn() -> unit)({
  b := Box(S).new(S(t : String.from("a heap string"), n : u64(1), m : u64(2)));
  c := b.clone();
  println(&c.*.t);
});
```

```text
AddressSanitizer: SEGV on unknown address
```

## Root cause

`Box.clone` allocates a block, hands it to `clone_into`, and takes it for a value. So an impl of `CloneInto` promises that it wrote one. A type with `Clone` gets its impl from the prelude, but a type without `Clone` could be given one by hand, and nothing asked the writer for the promise.

`IndexUnchecked` and `IndexUncheckedMut` have the same shape, and no code of the compiler or of std calls them today. They need the same rule before something does.

## Fix

An `impl` of `CloneInto` outside the prelude stands inside `unsafe(...)`, as a `Send` claim does; else it is E1001, and `yo fix --unsafe-wraps` writes the wrap. `Clone` is what an ordinary type implements. The wrap remains for a type without a size, which cannot return its clone.

Test: `tests/safe-code-structural-gates.test.yo`, "an impl of CloneInto is written inside unsafe(...)".
