# The `std/sys` Module

`std/sys` is the layer between the standard library and the operating system: one thin
function per system call, the same on Linux, macOS and Windows, and the event loop that
waits for them. This page says what is in it, how to call it, and how the event loop
waits on each system.

Most programs never import it. `std/fs`, `std/net`, `std/process`, `std/io`,
`std/signal` and `std/time` are built on it, take safe types instead of raw pointers, and return a
`Result`. Use `std/sys` for an operation that they do not offer.

## The Modules

There is no module `std/sys` that exports everything. Import the one you need, under a
name:

```yo
file :: import("std/sys/file");
dir :: import("std/sys/dir");
```

| Module | Functions | Waits on the loop |
| --- | --- | --- |
| `file` | `openat`, `close`, `read`, `write`, `statx`, `fsync`, `fdatasync`, `ftruncate`, `OwnedFd` | yes |
| `file` | `open_sync`, `close_sync`, `write_sync`, `fstat`, `file_size` | no |
| `dir` | `mkdir`, `unlink`, `rename`, `symlink`, `link`, `getdents` | yes |
| `dir` | `readlink`, `dirent_*` (read the entries of `getdents`) | no |
| `tcp`, `udp`, `unix` | `connect`, `accept`, `send`, `recv`, `sendto`, `recvfrom`, `close`, … and the socket addresses | yes |
| `dns` | `getaddrinfo`, `getnameinfo` | yes |
| `timer` | `sleep` (milliseconds) | yes |
| `process` | `spawn`, `spawn_cwd`, `waitpid` | yes |
| `process` | `kill`, `exit_status`, `term_signal` | no |
| `events` | `poll_*` (watch a descriptor), `fs_event_*` (watch a directory) | a callback |
| `future` | `park`, `yield_now`, `join_wait`, `complete`: what `std/async` is built on | yes |
| `pipe` | `pipe`, `dup`, `dup2` | no |
| `iov` | `readv`, `writev`, `preadv`, `pwritev` | no |
| `seek`, `copy`, `fallocate`, `advise`, `lock` | `lseek`; `copyfile`, `sendfile`; `fallocate`; `fadvise`, `madvise`; `flock` | no |
| `perm`, `time`, `umask` | `access`, `fchmod`, `chmodat`, `fchown`, `chownat`; `utime`, `futime`, `lutime`; `umask` | no |
| `path`, `temp`, `statfs` | `realpath`; `mkdtemp`, `mkstemp`; `statfs` | no |
| `mmap`, `pages` | `mmap`, `munmap`, `mprotect`, `msync`; whole zero-filled pages | no |
| `sockinfo`, `socketpair` | `getsockname`, `getpeername`, `getsockopt`, `setsockopt`; `socketpair` | no |
| `signal`, `signals` | `on_signal`, `off_signal`, `kill`; the signal numbers | no |
| `tty` | `tty_init`, `tty_set_mode`, `tty_reset`, `tty_winsize`, `isatty` | no |
| `clock`, `sysinfo`, `fcntl` | `clock_gettime`; `uname`, `gethostname`; `getfl`, `setfl`, `getfd`, `setfd` | no |
| `constants`, `socket`, `statx` | `O_*`, `S_*`, `AT_*`, `DT_*`; `AF_*`, `SOCK_*`, `SO_*`; `Statx`, the fields of a file's metadata | |
| `errors` | `IoError`: an error number as a value | |
| `externs` | the runtime's own functions; not for programs | |

`yo context std/sys/file` prints the signatures of a module.

## Calling It

A function that waits returns a future and takes the `Io` as its last argument. Like every
future, it does nothing before it is awaited. The result is an `i32`: a value that is not
negative on success, and a **negative error number** on failure. `IoError.check(r)` turns it
into a `Result(i32, IoError)`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ IoError } :: import("std/sys/errors");
{ AT_FDCWD, O_RDONLY } :: import("std/sys/constants");
file :: import("std/sys/file");

// Reads the first bytes of the file into `buf`.
read_start :: (fn(path : &str, buf : &mut ArrayList(u8), io : Io) -> Impl(Future(Result(i32, IoError))))({
  name := path.to_owned().to_cstr(); // a C string: the bytes and a 0
  io.async({ name, buf : &mut buf.* }(io : Io) => {
    fd := try(IoError.check(io.await(unsafe(file.openat(AT_FDCWD, name.ptr().unwrap(), O_RDONLY, i32(0), io)))));
    o := file.OwnedFd.new(fd); // closes the descriptor on every way out
    IoError.check(io.await(unsafe(file.read(o.fd(), buf.ptr().unwrap(), u32(buf.len()), u64(0), io))))
  })
});

main :: (fn(io : Io) -> unit)({
  mut(buf) := ArrayList(u8).new();
  buf.resize(usize(64), &u8(0));
  match(
    io.await(read_start("/etc/hostname", &mut buf, io)),
    .Ok(n) => println(`${n} bytes`),
    .Err(e) => println(`${e}`)
  );
});
export(main);
```

- Buffers and names are raw pointers, so such a call stands in `unsafe(...)`. A buffer must
  stay alive, and in its place, until the operation has ended.
- An `OwnedFd` closes its descriptor when it is dropped, also when the task is aborted at an
  `await`. `o.take()` gives the descriptor away.
- A function that does not wait on the loop blocks the thread while it runs. Most are
  short; `flock` without `LOCK_NB` and `copyfile` of a large file are not.
- Close a descriptor with the `close` of its module, and not with the one of `std/libc`: the
  loop must know that the descriptor is gone.

An operation runs on the loop of the `Io` you pass ([The `Io` value](./ASYNC_AWAIT.md#the-io-value)).

## The Backends

Every thread that waits has an event loop of its own, and no thread touches another's. The
loop starts its backend at the first operation that needs it:

| System | Backend | Files | Sockets and pipes |
| --- | --- | --- | --- |
| Linux | io_uring, or epoll | by the kernel, in the background | by the kernel, or when ready |
| macOS | kqueue | at once, on the loop's thread | when the descriptor is ready |
| Windows | I/O completion ports | by the kernel, in the background | by the kernel, in the background |

On all of them:

- An operation that can finish at once does so, without a turn through the loop. A
  `recv` whose data is already there costs one system call.
- A timer is an entry in a list of the thread. Starting or cancelling one calls nothing
  in the system. Its unit is the millisecond.
- A DNS lookup has no form that waits aside, so it runs on a helper thread, at most four at
  once. Its answer is handled on the loop.
- Operations that take a path (`mkdir`, `rename`, `unlink`, opening a file that is created)
  run on the loop's thread. On a slow network file system they hold the loop up.

### Linux: io_uring and epoll

The runtime uses io_uring when the kernel has it (5.6 or newer) and allows it. Docker's default
profile, for example, blocks it. Otherwise it uses epoll, and says so once per thread on the
standard error:

```text
[Yo] io_uring unavailable (Operation not permitted); async I/O running on the epoll fallback
```

Both give the same results. With epoll, regular files are read and written at once, on the
loop's thread. A kernel that has io_uring but lacks one operation does that operation at
once too. Nothing has to be installed: the code is part of the program.

The environment variable `YO_IO_BACKEND` chooses: `auto` (the default), `uring` or `epoll`. A
backend that is named and does not start ends the program with an error, and so does any
other value.

### macOS: kqueue

`kqueue` reports when a descriptor is ready. Reads and writes of regular files complete at
once. The system groups timer wakeups, so a short sleep can take a little longer than asked.

### Windows: completion ports

`recv`, `send`, `recvfrom`, `sendto`, `accept` and file reads and writes are overlapped
operations that the system finishes in the background. Opening and closing files, and the
operations on names, run at once. Errors of Winsock come back as the same error numbers as
elsewhere, so `IoError` names them alike (`AddressInUse`, `WouldBlock`, …).

## What an Operation Promises

These hold on every system:

- **Closing a descriptor ends the operations that wait on it**, with the error `EBADF`. So
  does `dup2` onto it.
- **Aborting a task cancels the operation it waits for**, and an aborted `recv` takes no data.
  Where the system cannot take the operation back at once, the task and its buffer stay
  until it has ended ([Cancelling a task](./ASYNC_AWAIT.md#cancelling-a-task)).
- **Writing to a peer that has closed is an error** of `std/net` (`BrokenPipe`), and never the
  signal `SIGPIPE`. In `std/sys`, `stream_write` does this; `send` passes your flags on as they
  are.
- **Two `recv`s at once on one stream socket** each get different bytes, but with io_uring the
  later one may get the earlier bytes. Read a stream from one task.

One thing differs. On macOS and with epoll, `accept`, `connect`, and `read` or `write` on a pipe or a
terminal need a descriptor that does not block (`O_NONBLOCK`). Every socket and pipe that std
makes is one. A descriptor that blocks holds up the loop for the length of the call.

## Differences on Windows

- `symlink` needs administrator rights or the developer mode.
- File times have a resolution of 100 ns.
- `on_signal` works for `SIGINT`, `SIGTERM` and the other signals of the C library. `kill` can test a
  process (signal 0) and end it (`SIGKILL`).
- `fchown` and `chownat` change nothing. `fadvise` does nothing.
- `setfl` can set `O_NONBLOCK` on sockets and pipes only, and `getfl` returns 0.
- `flock` locks are mandatory: they also stop a program that does not ask for the lock.

## WebAssembly

| | `wasm32-unknown-emscripten` | `wasm32-wasip1` |
| --- | --- | --- |
| tasks, timers | yes | yes |
| read and write an open descriptor | yes | yes |
| files by name | yes | `ENOSYS` |
| sockets, DNS, processes, watching files | `ENOSYS` | `ENOSYS` |

Under `wasm32-wasip1`, a program that calls one of the following starts with an error of the
WebAssembly runtime, `unknown import`: `pipe`, `dup2`, `readlink`, `realpath`, `access`, `fchmod`,
`chmodat`, `fchown`, `chownat`, `utime`, `futime`, `lutime`, `statfs`, `fallocate`, `umask`. See
[WASM.md](./WASM.md).
