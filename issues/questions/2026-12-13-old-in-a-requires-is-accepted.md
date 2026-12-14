# `old(...)` in a `requires` is accepted

**Question:** Should `old(e)` inside a `requires` be an error?

A `requires` is checked as the call enters. At that point `old(e)` and `e` read the same state, so `old` there means nothing. Today it is accepted and runs (VERDICTS-118 probe `c3`, on the C-1 build):

```yo
bump :: (fn(x : &mut i64, requires(old(x.*) >= i64(0))) -> unit)({
  x.* = (x.* + i64(1));
});
```

COROUTINES CV-1a rejects the same shape in `accepts`, which is a `requires` of `resume`. An `old(...)` that reads the argument there is E0948: "entry is the only state there".

## Options

- **(a)** Make `old(...)` in a `requires` E0948's sibling: a form error whose help is "read it directly: a `requires` is checked as the call enters". This matches `accepts`. It also rejects a clause that a reader might take to mean the state before some earlier call.
- **(b)** Keep accepting it as a harmless identity.

## Recommendation

(a). One reading of `old` per clause kind, the same for `requires` and `accepts`. A spelling that means nothing is a model's mistake that the compiler can name.
