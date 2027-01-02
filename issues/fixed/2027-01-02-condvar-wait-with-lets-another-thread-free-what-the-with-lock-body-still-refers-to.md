# `Condvar.wait_with` lets another thread free what the `with_lock` body still refers to

**Severity:** S1: a use after free, and a data race, in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
m.*.with_lock({ m : &m, cv : &cv }(v) => {
  (first : &String) = v.*.l.first().unwrap();
  // a second thread: m.with_lock(w => { w.*.l.clear(); w.*.l.shrink_to_fit(); })
  cv.*.*.wait_with(&m.*.*);
  println(&first.*);
});
```

```text
ERROR: AddressSanitizer: heap-use-after-free
freed by thread T1 here:
previously allocated by thread T0 here:
```

## Root cause

A wait releases the mutex while it is parked, and the body of `with_lock` runs on after it. The body holds `v : &mut T`, and the signature `wait_with(&m)` did not mention `v`, so the borrow checker kept every reference into the value alive across the wait. Rust's `Condvar::wait` takes the `MutexGuard` by value, which ends them.

## Fix

`wait_with(m, v)` and `wait_timeout_with(m, v, timeout)` take the `&mut T` that the body was lent. The call lends the value exclusively, so a reference taken before it and used after it is E0911, and `v` is good again when the call returns. A run-time check refuses a `v` that is not the value of `m` ("the value is not the one that this mutex protects"): such a call would end the wrong borrow. A zero-sized value has no place to compare and nothing in it to change, so it is not checked.

std's own waits (`RwLock`, `Barrier`, `Semaphore`, `WaitGroup`, `Channel`) guard state of their own with a `Mutex(bool)` and lend nothing; they use the private `_wait_on`.

Tests: `tests/sync/condvar.test.yo` ("a reference into the value ends at the wait, and the value is good after it") and the CLI case `cond-wait-with-another-value-panics`.
