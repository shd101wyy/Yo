# A resumed reference that is a payload or a field where the `yield` stands does not compile

**Severity:** S2 — a valid coroutine passes `yo check`, and the C compiler refuses its C.

**Status:** Fixed in v0.2.96. Test: `tests/coroutines.test.yo`, "a resumed reference is a payload and a field where the `yield` stands".

**Found:** 2026-12-28, by the lane of the loan-facts switch (B4): the pass refuses a body at its end, so a refused
coroutine inside a `comptime_expect_error` was emitted, and its C did not compile.

## Reproducer

```yo
World :: struct(tick : u64, load : i64);
_get :: (fn(o : Option(&World)) -> i64)(match(o, .Some(w) => w.load, .None => i64(0)));
main :: (fn() -> unit)({
  mut(c) := coro((first : &World) => {
    n := first.load;
    m := _get(.Some(yield(n)));
    _ := yield(m);
  });
  w := World(tick : u64(1), load : i64(5));
  v := World(tick : u64(2), load : i64(9));
  match(
    c.resume(&w),
    .Yielded(x) => if(x != i64(5), {
      __yo_panic("five");
    }),
    .Complete(_) => __yo_panic("done")
  );
  match(
    c.resume(&v),
    .Yielded(x) => if(x != i64(9), {
      __yo_panic("nine");
    }),
    .Complete(_) => __yo_panic("done")
  );
});
export(main);
```

```text
error: incompatible pointer types initializing 'const World *' with an expression of type 'const World **'
```

`H(at : yield(b))` over a `&World` field fails in the same way, and `.Some(yield(n))` at an `Option(&str)` with
"operand of type '__yo_str' where arithmetic or pointer type is required". Bound first (`w := yield(n)`), each works.

## Root cause

`generate_yield` (`src/codegen/exprs/gen.yo`) reads the resumed place through a pointer to the type of the `yield`
node. A `yield` whose context asks for a reference has the reference as its type, so the argument was read as a
pointer to a pointer.

## Fix

The place's type is the referent of the coroutine's resume type, whatever the context reads the `yield` as.
