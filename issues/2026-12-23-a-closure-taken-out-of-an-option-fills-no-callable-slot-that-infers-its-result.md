# A closure bound out of an `Option(G)` payload fills no callable slot that infers its result

**Severity:** S3

A closure of a generic type `G` that went through `Option(G)` and is bound by a `match` arm is typed by its capture record
alone. A callable slot whose signature is fixed takes it, and so does `f : Impl(FnOnce(...) -> B)` when `B` is the call's
own result. A slot that must read the call trait from the argument's type rejects it. Found while probing P-5's `yo fix`
repair; v0.2.91 does the same, at its lent slots too.

```yo
{ println } :: import("std/fmt");
apf :: (fn(generic(B : Type, F : Type), n : i32, f : F, where(F <: (FnOnce(v : i32) -> B))) -> B)(f(n));
run :: (fn(generic(G : Type), g0 : G, where(G <: (Fn(v : i32) -> i32))) -> i32)({
  o := Option(G).Some(g0);
  match(o, .Some(g) => apf(i32(1), g), .None => i32(0))
});
main :: (fn() -> unit)({
  k := i32(3);
  println(`${run({ k }(v) => (v + k))}`);
});
export(main);
```

```
error[E0602]: Type <struct:capture_12316533553826636871> does not implement required trait FnOnce(i32) -> i32.
```

`Option(i32).Some(i32(1)).map(g)` in the arm is E0613, "Cannot infer the type parameter "B" of this call: it appears in the
result type Option(B)".

`g0` itself, without the `Option`, works at both (`run`'s parameter keeps its `Fn` bound).

**Cause (read from the messages, not traced in the evaluator):** at the specialization `G` is the capture struct, and the arm
binds the payload with that struct type, which carries no `Fn` trait; the parameter `g0` keeps the bound beside it.

**Workaround:** a closure that calls it, `apf(i32(1), { &g }(v) => g.*(v))`.
