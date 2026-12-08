# The TCP echo test binds a fixed port, so it fails whenever another process holds that port

**Severity:** S3: a test fails because of its environment, not because of a code change. No user-facing behavior is wrong.

**Status: OPEN.** **Found**: 2026-12-08, running Tier 1 for the RM-2 lane on the shared WSL2 box.

## Symptom

`tests/sys/tcp.test.yo` "TCP echo server-client" fails, and the run also fails with the v0.2.85 seed on a tree with no change under `std/sys`:

```text
  ✗ TCP echo server-client
    Test failed with exit code 6
      server fd = 5
      setsockopt = 0
      bind = -98
    Assertion failed. (at file:///…/std/assert.yo:39:17)
```

`-98` is `EADDRINUSE`. On this box a Windows host process holds `127.0.0.1:19877` (`netstat -ano | findstr 19877` shows it `LISTENING`). WSL2's mirrored networking shares the host's loopback ports, so `ss` inside WSL lists nothing on that port.

## Reproducer

Have any process listen on `127.0.0.1:19877`, then run:

```sh
yo test ./tests/sys/tcp.test.yo --parallel 1 -v --test-name-pattern "TCP echo"
```

## Root cause

The test binds a fixed port, `tcp.make_sockaddr_in_loopback(u16(19877))`. The other bind tests in the same file bind port 0 and read the assigned port back with `tcp.get_port_in`.

## Fix

Bind port 0, read the port back with `tcp.get_port_in`, and connect the client to that port, as the "Bind to loopback and listen" test already does.
