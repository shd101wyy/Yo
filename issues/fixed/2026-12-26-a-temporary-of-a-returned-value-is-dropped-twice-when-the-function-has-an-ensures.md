# A temporary of a returned value is dropped twice when the function has an `ensures`

**Severity:** S1 (use after free in accepted code). In no release: the change
that caused it (`aafdeed829`) was found here on the branch that joins v0.2.95.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
keep :: (fn(names : &Rc(ArrayList(String))) -> Rc(ArrayList(String)))(names.clone());
f :: (fn(n : usize, ensures((n <= usize(16)) || r.is_none())) -> (r : Option(Rc(ArrayList(String)))))({
  if(n > usize(2), {
    mut(out) := ArrayList(String).new();
    out.push(String.from("a"));
    return(Option(Rc(ArrayList(String))).Some(keep(&Rc.new(out))));
  });
  Option(Rc(ArrayList(String))).None
});
main :: (fn(io : Io) -> unit)({
  match(f(usize(5)), .Some(x) => println(&x.*(usize(0))), .None => println("none"));
});
export(main);
```

`AddressSanitizer: heap-use-after-free`. In the compiler itself it was
`_with_origins_mapped` (`return(….Some(t_origin_named(&shared_list(out))))`),
seen as a failure of `tests/internal/diagnostics-registry-examples.test.yo`.

## Cause

At a `return` the contract's checks stand in the returned value,
`return({ ret := x; <checks>; ret })`, and the drops that must run before them
are emitted at the first check (`emit_drops_before_exit_check`,
`src/codegen/exprs/return.yo`). Those are the drops of every scope the `return`
leaves, the inner block of the returned value among them, so the temporaries of
`x` are released there. They were noted in `dropped_before_check`, which only
the `return`'s own flush read; the inner block's end read
`emitted_deferred_drop_ids` alone and released them again.

## Fix

`FunctionGenerationContext.drop_is_done` reads both sets, and every flush that
can run after the check asks it. `dropped_before_check` lives while one `return`
is emitted, so no other path is affected.

Test: `tests/contracts-exit-after-drops.test.yo`.
