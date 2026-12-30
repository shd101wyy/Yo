# A temporary that a statement does not lend directly lives to the end of the block

**Severity:** S2 — a resource or a lock guard is held longer than the program says: a guard returned by a call whose result is discarded is still held at the next statement, and taking the lock again panics.

Found 2026-12-29. The design says a temporary ends with its statement: "`&temp` ... lives to the end of the enclosing statement or `match` (Rust's temporary lifetime)" (`plans/archive/VALUES_BY_DEFAULT.md`), `issues/fixed/2026-11-06-a-borrowed-temporary-is-dropped-at-its-blocks-end-not-its-statements.md`, and the loan explanation "A value with no name: it ends with the statement that made it" (`src/evaluator/loans/explain.yo`). `plans/reference/VALUES_AND_OWNERSHIP.md` and the manual state the drop schedule of owned values and say nothing about a value no name holds. `.github/instructions/c-codegen.instructions.md` ("Release timing") records the implementation: only a temporary a statement lends is released after the statement. `_ := value` releasing at the scope's end is documented (`yo-syntax.instructions.md`) and is not part of this issue.

## Reproducer

`issues/repros/2026-12-29-a-temporary-a-statement-does-not-lend-lives-to-the-end-of-the-block.yo`:

```yo
{ println } :: import("std/fmt");
{ RawMutex } :: import("std/sync/mutex");
// A guard the program writes: it unlocks when it is dropped.
Guard :: struct(m : Rc(RawMutex));
impl(Guard, Drop(drop : (fn(self : &mut Self) -> unit)(self.m.*.unlock())));
lock_it :: (fn(m : Rc(RawMutex)) -> Guard)({
  m.*.lock();
  Guard(m : m)
});
main :: (fn() -> unit)({
  m := Rc(RawMutex).new(RawMutex.new());
  lock_it(m.clone());
  println("locked and released, locking again");
  m.*.lock();
  println("done");
  m.*.unlock();
});
export(main);
```

```text
locked and released, locking again
RawMutex.lock: locked again by the thread that already holds it (at std/sync/mutex.yo:205:37)
```

## When each temporary is released

`D` has a `Drop` impl; "statement" means before the next statement runs.

| statement | v0.2.95 | develop `7aab056336` |
| --- | --- | --- |
| `D(..);` | block end | block end |
| `mk();` (result discarded) | block end | block end |
| `Box(D).new(D(..));`, `Option(D).Some(D(..));` | block end | block end |
| `mk().get();` (method result discarded) | block end | block end |
| `_ := D(..);` (documented) | block end | block end |
| `mk().k;` | block end | block end |
| `ls(&mk().s);` (a field of a temporary lent) | block end | block end |
| `_x := (true && (ls(&mk().s) > usize(3)));` | block end | block end |
| `lend(&D(..));`, `lend(&mk());` | statement | statement |
| `x := mk().get();`, `assert(mk().get() == ..)`, `` `${mk().get()}` `` | statement | statement |
| `cond((D(..).k == ..) => ...)`, `match(D(..).k, ...)`, `` `${D(..).k}` `` | never released | after the field read |
| `n := D(..).k;` | never released | block end |
| `eat(D(..));` (by value) | in the callee | in the callee |
| bare `D(..);` in a loop body or a `cond` arm | end of that body | end of that body |
| `lend(&mk(i))` as a `while` condition | each evaluation | each evaluation |

No row releases a temporary while something still reads it. The use after free found beside this is its own issue (`issues/fixed/2026-12-29-a-match-on-a-str-view-of-a-temporary-releases-the-temporary-before-the-arm.md`).

Not measured: closure and `io.async` bodies.

## Root cause

A temporary is registered in the nearest block's frame and its drop is scheduled for the block's end. Since 2026-11-06 only the temporaries a statement lends were also released right after the statement. A discarded value, the receiver of a discarded method result, and a temporary whose field is lent were not marked. v0.2.95's never-released rows were fixed by #2870.

## Fix

Decided 2026-12-30 (`TEMPORARIES.statement-end`): a temporary lives to the end of its statement, or as long as something borrows from it. The lent-temporary table is gone: every temporary of a statement ends with it, by one predicate (`temporary_of_statement`, `src/expr-info.yo`) that both emitters and the loan pass ask. A statement is measured from the earlier of its head token and its first one (`statement_start_token`): the head of `mk().get()` stands after `mk`.

A breaking change: a `Drop` runs earlier than before for a temporary that was not lent. A borrow of a temporary past its statement was already E0911.

Test: `tests/temporary-statement-end.test.yo`; `tests/origins/unsound/tmp-end-*.yo`.
