# A generic trait impl method that calls itself emits a call to an undeclared C function

**Severity:** S2 — a valid program passes `yo check` and fails in the C compiler; no wrong code reaches a binary. The workaround is a loop in place of the recursion.

- Filed: 2026-11-29, found while probing the coroutine design ([`plans/backlog/COROUTINES.md`](../../plans/backlog/COROUTINES.md) §7; VERDICTS-98 probe `p03f`, narrowed by `n2a` and `n2b`). It is a general bug.
- Status: FIXED 2026-12-26 on `v0295/recursive-generic-gen`.
- Seen on: the v0.2.80 seed (bundled std) and a develop-built binary (`yo 0.2.80`, the tree's std), 2026-11-29.
- No duplicate. `issues/fixed/a-trait-method-returning-option-of-self-item-under-a-where-clause-emits-an-undeclared-call.md` has the same C symptom from another cause (a where clause on the trait, no recursion, no generic impl).

## Reproducer

`issues/repros/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function.yo`: `Skip(I)` wraps an iterator and drops its first `skip` items by calling its own `next` again.

```yo
{ println } :: import("std/fmt");

Count :: struct(i : i32, n : i32);
impl(
  Count,
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(i32))(
      cond(
        (self.i >= self.n) => .None,
        true => {
          v := self.i;
          self.i = (self.i + i32(1));
          .Some(v)
        }
      )
    )
  )
);

Skip :: (fn(comptime(I) : Type) -> comptime(Type))(
  struct(inner : I, skip : i32)
);

impl(
  generic(I : Type, A : Type),
  where(I <: Iterator(Item := A)),
  Skip(I),
  Iterator(
    Item : A,
    next : (fn(self : &mut Self) -> Option(A))(
      cond(
        (self.skip > i32(0)) => {
          self.skip = (self.skip - i32(1));
          _ := self.inner.next();
          self.next()
        },
        true => self.inner.next()
      )
    )
  )
);

main :: (fn() -> unit)({
  mut(s) := Skip(Count)(inner : Count(i : i32(0), n : i32(5)), skip : i32(2));
  match(s.next(), .Some(v) => println(`${v}`), .None => println(`none`));
});
export(main);
```

Expected output: `2`.

## Output

`yo check`, both binaries: `evaluator OK`.

`yo compile <file> --optimize 2`, the develop-built binary (the seed gives the same two errors with another type hash):

```text
n2m.dev.c:2437:75: error: call to undeclared function 'yo_id_3221660191985512446000000'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
n2m.dev.c:2437:32: error: initializing '__yo_t_9443416619492274223' (aka 'struct __yo_t_9443416619492274223_struct') with an expression of incompatible type 'int'
2 errors generated.
yo: error: compile: C compiler failed (exit 1) on n2m.dev.c
```

The emitted function and the call inside it:

```c
static inline __yo_t_9443416619492274223 __yo_fs_17106423058185684495(__yo_t_11807214930271962714* __yo_v_self) {
  __yo_t_9443416619492274223 _file____home_temp_179927216192693589771;
  if ((((*__yo_v_self).__yo_v_skip) > (0))) {
    ...
    __yo_t_9443416619492274223 _file____home_temp_146108185670752573931 = yo_id_3221660191985512446000000(__yo_v_self);
```

## The shapes

| Shape | File | Result |
| --- | --- | --- |
| A generic trait impl (`impl(generic(I, A), where(...), Skip(I), Iterator(...))`) whose `next` calls `self.next()` | the reproducer | `check` OK; C error |
| A forwarding impl on `Box(I)` written `self.*.next()`, which is the impl's own `next` (the inner call is `self.*.*.next()`) | `issues/repros/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function-box-forwarding.yo` | develop: `check` OK; C error. The seed rejects the consumer's `b.next()` with E0616, a rule develop has deleted |
| Control: the same recursion in a non-generic impl | `issues/repros/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function-control-concrete.yo` | compiles; prints `2` |
| Control: the forwarding impl written `self.*.*.next()` | VERDICTS-98 probe `p03e` | compiles; prints `3` |

The second shape is a mistake a correct compiler turns into an endless recursion at run time. It is listed because it is how the bug was found, and because [`plans/backlog/GENERATORS.md`](../../plans/backlog/GENERATORS.md) G-2 adds exactly this forwarding impl to std.

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) specialized no call whose callee is the innermost
function being specialized, a skip older than the mint's own guard for recursion. A call of a function by its name goes
through another arm and was not affected; a method call then recorded the generic method as its callee, whose id no C
function has. The skip compared the method and its impl's bindings, so it also took a call at another instance of the
method's own `generic(...)` binder for the same one.

## Fix

The skip is gone. `create_specialization_at_call` decides by the instance the arguments ask for: the one being minted is
referred to (`_specialization_in_progress`), another is minted.

Regression test: `tests/generic-recursion.test.yo` (the reproducer, a wrapper over itself, and a method with a binder of
its own that calls itself at two instances). The second shape above, `self.*.next()` written for `self.*.*.next()`,
compiles and recurses without end at run time, as the text says.
