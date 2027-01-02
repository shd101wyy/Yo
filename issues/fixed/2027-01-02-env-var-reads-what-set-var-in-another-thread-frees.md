# `env.var` reads what `env.set_var` in another thread frees

**Severity:** S1: a crash in a program without `unsafe`.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
t := Thread(unit).spawn((_io) => {
  // for every i
  _ := env.set_var("SAME", `another value ${i} ${i} ${i}`.as_str());
});
// meanwhile, for every j
match(env.var("SAME"), .Ok(s) => use(s), .Err(_) => ());
t.join();
```

```text
AddressSanitizer:DEADLYSIGNAL
SUMMARY: AddressSanitizer: SEGV (libc.so.6)
```

## Root cause

`getenv` returns a pointer into the table of the C library, and `setenv` moves the table and frees values. `env.var`, `env.vars`, `log.init_from_env` and the environment that `Command` builds all read it with no lock.

## Fix

`std/sys/env-lock.yo` holds one lock for the process. `env.var`, `env.vars`, `env.set_var`, `env.remove_var`, `log.init_from_env`, and the start of a child (`std/sys/process`, whose `posix_spawnp` reads `PATH` and the table) take it, and values are copied before it is released.

What remains: C code that reads the environment by itself (`localtime_r` reads `TZ`, `getaddrinfo` its options) does not take the lock. Rust's `std` had the same rest, and made `set_var` unsafe for it in the 2024 edition.

Test: `tests/env.test.yo` ("one thread reads the environment while another writes it").
