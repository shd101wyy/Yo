# A closure in an `ensures` that captures the result is renamed by an unused module

**Severity:** S3

The C of a program changed when it imported a module that it does not use, if a clause held a closure that captures the
function's result:

```yo
{ String } :: import("std/string");
{ HashMap } :: import("std/collections/hash-map");
{ RefCell } :: import("std/sync/refcell");
(g_names : RefCell(HashMap(String, String))) = RefCell(HashMap(String, String)).new(HashMap(String, String).new());
kept :: (
  fn(
    raw : &String,
    ensures(g_names.with({ raw : &raw.*, r : &r }(m) => (m.get(raw) == .Some(r))))
  ) -> (r : String)
)({
  _old := g_names.with_mut({ raw : raw.clone() }(m) => m.insert(raw.clone(), raw.clone()));
  raw.clone()
});
export(kept);
```

```
without.c with.c differ: byte 50969, line 1058
```

**Cause.** The id of a capture struct is a hash of the closure's position, its signature and its fields
(`src/evaluator/utils/closure.yo`). The field of the captured result has the hidden name `__yo_contract_ret_<n>`, whose
number counts what the compiler read before.

**Fix.** The name goes into the hash without that number. Two structs that differ in it alone take a suffix, as before.

**Test.** `tests/cli-cases/an-unused-module-leaves-the-c-unchanged` (`fixture/used.yo`).
