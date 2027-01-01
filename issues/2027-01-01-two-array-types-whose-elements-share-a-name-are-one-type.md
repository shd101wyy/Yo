# Two array types whose elements share a name are one type, and one array over two origins is two

**Severity:** S1 (with `--backend llvm` the program runs the other type's function; with the C backend its C does
not compile, or it ends with E1301)

**Status:** open. In v0.2.99 the C backend refuses such a program and only the opt-in LLVM backend
is wrong. LLVM is to be the default in v0.2.100, so the repair goes in before that change.

**Since:** v0.2.97 at the latest; older releases were not tried. The first form was seen
by a reader of the prover's examples.

```yo
V :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(at : &(i32, p), n : i32));
f :: (fn(generic(T : Type), _t : T) -> i32)(i32(1));
g :: (fn(generic(p : Origin), a : &(i32, p)) -> i32)(f(([V(p)(at : a, n : i32(3)),], i32(5))));
main :: (fn() -> unit)({
  x := i32(1);
  _a := g(&x);
  _b := f(([V(x)(at : &x, n : i32(3)),], i32(5)));
});
export(main);
```

```text
error: passing '__yo_t_5419353282922479054' to parameter of incompatible type '__yo_t_4527956038442904774'
```

The two C types are `Tuple(0 : Array(V(origin(x)), 1), 1 : i32)` and the same over
`origin(p)`. The other way round, `size_in(&a)` and `size_in(&b)` for arrays of two
structs that are both named `P` share one instance: v0.2.97 has a C error for it, and
v0.2.98 E1301 "the borrow checker has no verdict on this body".

LLVM's IR has no names to compare, so there the program is built. With a trait `Show`
and `impl(generic(T : Type, N : usize), where(T <: Show), Array(T, N), Show(…))`, the
array of the second `P` called `show` of the first: 1 for 2.

## Workaround

Give the two structs different names: then each array calls its own function, with C and
with LLVM.

## Cause

`type_key` and `stable_type_identity` (`src/types/type-key.yo`) have no arm for an array
and take the text of `type_to_string`, which spells the element by its name and with its
origins.

## Recommended repair

Key an array by its element's key and its length, as a slice and a tuple are. It is written,
with a test, and waits for v0.2.100.
