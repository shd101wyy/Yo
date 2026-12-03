# A converted `io.async` future's state machine is emitted with its caller's result type, and the C does not compile

**Severity:** S2 — a valid program fails at the C compiler (rc 1); nothing wrong runs. It blocks ERRORS_AS_VALUES E-3b (`std/process/command.yo`) and E-3c (`std/net/udp.yo`).

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b), with a stage 1 of `07a6dc06b` (develop `abce3de78` + E-3a + E-3b).
- Status: open, not reduced. Reproduces on branch `v0284/e3b-fs` (tip at filing in `~/Workspace/Yo-wt/v0273/lanes/v84-e3.md`) with `yo test tests/process/command.test.yo --std-path ./std --parallel 1`, and on `v0284/e3c-net` with `tests/net/udp.test.yo`.

## What fails

`_pipe_read`/`_pipe_write` in `std/process/command.yo` return
`Impl(Future(Result(usize, IoError), Io))`:

```yo ignore
_pipe_read :: (fn(fd : i32, buf : *u8, size : usize, io : Io) -> Impl(Future(Result(usize, IoError), Io)))(
  io.async(e => {
    n := e.await(IO_file.read(fd, buf, u32(size), u64(0), e), e);
    .Ok(usize(try(IoError.check(n))))
  })
);
```

They are awaited from the still handler-style `Reader.read`/`Writer.write`
members of `ChildStdout`/`ChildStderr`/`ChildStdin`, whose futures are
`Impl(Future(usize, IoExn))`:

```yo ignore
n := match(e.io.await(_pipe_read(raw, buf, size, io), e.io), .Ok(v) => v, .Err(err) => e.exn.throw(dyn(Box.new(err))));
n
```

The C for `_pipe_read`'s state machine declares its result slot `size_t`
(the caller's output type) and assigns the `Result(usize, IoError)` the body
builds:

```text
tests/process/.yo_selftest_batch_1412860_1_0.bin.c:33673:20: error: assigning to 'size_t' (aka 'unsigned long') from incompatible type '__yo_t_17746981739994970420' (aka 'struct __yo_t_17746981739994970420_struct')
            sm->result = __yo_sm_ret32;
```

(`__yo_t_17746981739994970420` is `Result(usize, IoError)`; three such
errors, one per member.) `std/net/udp.yo`'s `recv_from` shows the same
shape with two struct types (`sm->result = __yo_sm_ret9;`, assigning a
`Result(Tuple(usize, SocketAddr), NetError)` struct to another struct type).

## Reduction so far

Each of these compiles and runs correctly with the same compiler:
a free `io.async` function with `.Ok(usize(try(IoError.check(n))))` as its
tail; a `Reader` impl on a user struct whose `read` awaits such a function
through the same `match`/`throw` adapter and binds it before the tail. So the
trigger needs something more of the std module (several members awaiting two
such futures, or the generic `Reader` defaults `read_to_end`/`read_to_string`
instantiated over these types).

## Cause

Not traced. The state machine of the callee takes its result type from the
caller's future type; a per-closure type record keyed on something the two
`io.async` bodies share is the first suspect.
