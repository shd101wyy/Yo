# Two unions of one name are one C type

**Severity:** S1

**Fixed:** v0.2.100. Test: `tests/types-of-one-name.test.yo`.

Two modules each define a union `Word`:

```yo
// a.yo
Word :: union(a : i32, b : u32);
// b.yo
Word :: union(a : i32, b : u64);
```

A program that uses both got one C type for the two. With the same field names it compiled, and the `u64` was cut to 32 bits without a word (v0.2.98: a value of 4294967300 reads back as 4). With other field names the C did not compile. Two functions of one module that each declare a local union of one name had the same fault.

The same fault for function types: with a struct `P` in each of two modules, `fn(q : P) -> i32` of the one and of the other were one type where a part of another type, a type argument or the target of an `impl` names them. This was silent too: with `impl(S, Conv(a.Read)(…))` and `impl(S, Conv(b.Read)(…))`, a call under the bound `T <: Conv(a.Read)` ran the second `impl` (v0.2.98). Most other uses ended with E0601, E0602, E1301 or E1511, or the C did not compile.

## Cause

`type_key` names a type's C type, its generic instances and the entries of several tables. `stable_type_identity` is its twin without the registries, and `_tk_arg_id` names a type argument for the cycle guard. All three had arms for some kinds of type and took the printed type for the others (`_ => type_to_string(t)`). The printed type spells a struct or a union by its name, so a union, a function type, a `Dyn(Fn(...))`, a `Future` or the application of a type variable was told apart by names alone.

## Fix

A union is its declaration's id. Every other kind without a declaration of its own is answered by one function, `_key_of_parts` (`src/types/type-key.yo`): its form and the keys of its parts. The three walks share it, and it lists the kinds, so a new kind of type does not compile until its key is written.
