# Whether a type may be behind a `Dyn` depends on what the origin is called

**Severity:** S2: a right program is refused.

Found 2027-01-02 on `v02100/dyn-entry-origins`; `v02100/pass-repairs` has it too. Not looked for in v0.2.99.

```yo ignore
impl(generic(q : Origin), Cp, Put(Option(&(i32, q)), Option(&(i32, q)))(...));
by_q :: (fn(generic(q : Origin), s : &Dyn(Put(Option(&(i32, q)), Option(&(i32, q)))), ...) -> unit)(...);
by_r :: (fn(generic(r : Origin), s : &Dyn(Put(Option(&(i32, r)), Option(&(i32, r)))), ...) -> unit)(...);
by_q(dyn(&c), ...); // accepted
by_r(dyn(&c), ...); // error: Type Cp does not implement the trait (put : ...) required by Dyn(...)
```

The two functions differ in the name of their origin parameter alone. The impl's own parameter is called `q`, and its
receiver does not have it. The place to start is the check that an impl ties no more origins than the bound does
(`_o7b_impl_tie`, `src/evaluator/values/impl.yo`), which has the names of both sides in one space.
