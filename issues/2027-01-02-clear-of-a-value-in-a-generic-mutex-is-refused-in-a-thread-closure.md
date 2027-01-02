# `clear()` of a list in a `Mutex` is refused in a thread's closure

**Severity:** S2: an ordinary program is refused with E0602, and the message names std's private functions. In v0.2.99 as well.

**Status: OPEN.** Found 2027-01-02.

```yo ignore
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");
main :: (fn() -> unit)({
  m := Arc.new(Mutex(ArrayList(i32)).new(ArrayList(i32).new()));
  m2 := Arc.clone(m);
  t := Thread(unit).spawn({ m2 }(io : Io) => {
    m2.*.with_lock(v => v.*.clear());
  });
  t.join();
  println(m.*.with_lock(v => v.*.len()));
});
export(main);
```

```text
error[E0602]: This closure runs on another thread (it is bound to a Send closure type) but calls '((v.(*)).clear)', which calls '(Self._free_elements)', which calls 'drop_in_place', which has a body that was never evaluated (a forward reference?) — a closure that runs on another thread may only call functions whose bodies are known.
```

The same program with `v.*.pop()` in the place of `v.*.clear()` is accepted.

## Root cause

Not known further than the message. The walk over the calls of a closure that runs on another thread reaches the generic `drop_in_place`, and finds no evaluated body for it. That `clear` at another element type is refused as well was not tried.
