# `std/sys` 模块

`std/sys` 是标准库与操作系统之间的一层：每个系统调用对应一个很薄的函数，在 Linux、macOS 和 Windows
上相同，再加上等待它们的事件循环。本页说明其中有什么、如何调用，以及事件循环在各个系统上如何等待。

大多数程序从不导入它。`std/fs`、`std/net`、`std/process`、`std/io`、`std/signal` 和 `std/time`
建立在它之上，接受安全的类型而不是裸指针，并返回 `Result`。只有它们没有提供的操作才用 `std/sys`。

## 各个模块

没有一个导出全部内容的 `std/sys` 模块。导入你需要的那个，并给它一个名字：

```yo
file :: import("std/sys/file");
dir :: import("std/sys/dir");
```

| 模块 | 函数 | 在事件循环上等待 |
| --- | --- | --- |
| `file` | `openat`、`close`、`read`、`write`、`statx`、`fsync`、`fdatasync`、`ftruncate`、`OwnedFd` | 是 |
| `file` | `open_sync`、`close_sync`、`write_sync`、`fstat`、`file_size` | 否 |
| `dir` | `mkdir`、`unlink`、`rename`、`symlink`、`link`、`getdents` | 是 |
| `dir` | `readlink`、`dirent_*`（读取 `getdents` 的条目） | 否 |
| `tcp`、`udp`、`unix` | `connect`、`accept`、`send`、`recv`、`sendto`、`recvfrom`、`close`……以及套接字地址 | 是 |
| `dns` | `getaddrinfo`、`getnameinfo` | 是 |
| `timer` | `sleep`（毫秒） | 是 |
| `process` | `spawn`、`spawn_cwd`、`waitpid` | 是 |
| `process` | `kill`、`exit_status`、`term_signal` | 否 |
| `events` | `poll_*`（监视描述符）、`fs_event_*`（监视目录） | 回调 |
| `future` | `park`、`yield_now`、`join_wait`、`complete`：`std/async` 的基础 | 是 |
| `pipe` | `pipe`、`dup`、`dup2` | 否 |
| `iov` | `readv`、`writev`、`preadv`、`pwritev` | 否 |
| `seek`、`copy`、`fallocate`、`advise`、`lock` | `lseek`；`copyfile`、`sendfile`；`fallocate`；`fadvise`、`madvise`；`flock` | 否 |
| `perm`、`time`、`umask` | `access`、`fchmod`、`chmodat`、`fchown`、`chownat`；`utime`、`futime`、`lutime`；`umask` | 否 |
| `path`、`temp`、`statfs` | `realpath`；`mkdtemp`、`mkstemp`；`statfs` | 否 |
| `mmap`、`pages` | `mmap`、`munmap`、`mprotect`、`msync`；整页的清零内存 | 否 |
| `sockinfo`、`socketpair` | `getsockname`、`getpeername`、`getsockopt`、`setsockopt`；`socketpair` | 否 |
| `signal`、`signals` | `on_signal`、`off_signal`、`kill`；信号编号 | 否 |
| `tty` | `tty_init`、`tty_set_mode`、`tty_reset`、`tty_winsize`、`isatty` | 否 |
| `clock`、`sysinfo`、`fcntl` | `clock_gettime`；`uname`、`gethostname`；`getfl`、`setfl`、`getfd`、`setfd` | 否 |
| `constants`、`socket`、`statx` | `O_*`、`S_*`、`AT_*`、`DT_*`；`AF_*`、`SOCK_*`、`SO_*`；`Statx`，即文件元数据的各个字段 | |
| `errors` | `IoError`：作为值的错误号 | |
| `externs` | 运行时自己的函数；不供程序使用 | |

`yo context std/sys/file` 会打印一个模块的签名。

## 调用方式

需要等待的函数返回 future，并以 `Io` 作为最后一个参数。与所有 future 一样，在被 await 之前它什么也不做。结果是一个
`i32`：成功时是非负的值，失败时是**取负的错误号**。`IoError.check(r)` 把它变成 `Result(i32, IoError)`：

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ IoError } :: import("std/sys/errors");
{ AT_FDCWD, O_RDONLY } :: import("std/sys/constants");
file :: import("std/sys/file");

// 把文件开头的字节读入 `buf`。
read_start :: (fn(path : &str, buf : &mut ArrayList(u8), io : Io) -> Impl(Future(Result(i32, IoError))))({
  name := path.to_owned().to_cstr(); // C 字符串：这些字节加一个 0
  io.async({ name, buf : &mut buf.* }(io : Io) => {
    fd := try(IoError.check(io.await(unsafe(file.openat(AT_FDCWD, name.ptr().unwrap(), O_RDONLY, i32(0), io)))));
    o := file.OwnedFd.new(fd); // 无论如何离开都会关闭描述符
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

- 缓冲区和名字都是裸指针，所以这样的调用写在 `unsafe(...)` 里。在操作结束之前，缓冲区必须一直存在，并且不能移动。
- `OwnedFd` 在被丢弃时关闭它的描述符，任务在 `await` 处被中止时也一样。`o.take()` 把描述符交出去。
- 不在事件循环上等待的函数，运行时会阻塞线程。多数很短；不带 `LOCK_NB` 的 `flock` 和对大文件的 `copyfile` 则不然。
- 用描述符所属模块的 `close` 关闭它，不要用 `std/libc` 的：事件循环必须知道这个描述符已经不在了。

操作在你传入的 `Io` 的事件循环上运行（[`Io` 值](./ASYNC_AWAIT.md#io-值)）。

## 后端

每个需要等待的线程都有自己的事件循环，线程之间互不触碰。事件循环在第一个需要它的操作处启动后端：

| 系统 | 后端 | 文件 | 套接字和管道 |
| --- | --- | --- | --- |
| Linux | io_uring 或 epoll | 由内核在后台完成 | 由内核完成，或就绪时进行 |
| macOS | kqueue | 立即在事件循环的线程上完成 | 描述符就绪时进行 |
| Windows | I/O 完成端口 | 由内核在后台完成 | 由内核在后台完成 |

在所有系统上：

- 能够立即完成的操作就立即完成，不经过事件循环转一圈。数据已经到达的 `recv` 只花一次系统调用。
- 定时器是线程的一张表中的一项。启动或取消它不调用系统。单位是毫秒。
- DNS 查询没有不阻塞的形式，所以它在辅助线程上运行，同时最多四个。结果在事件循环上处理。
- 接受路径的操作（`mkdir`、`rename`、`unlink`、打开并创建文件）在事件循环的线程上运行。在缓慢的网络文件系统上，它们会拖住事件循环。

### Linux：io_uring 与 epoll

当内核具备 io_uring（5.6 或更新）并且允许使用时，运行时就使用它。例如，Docker 的默认配置会阻止它。否则运行时使用 epoll，并在每个线程上向标准错误输出说明一次：

```text
[Yo] io_uring unavailable (Operation not permitted); async I/O running on the epoll fallback
```

两者的结果相同。使用 epoll 时，普通文件在事件循环的线程上立即读写。内核有 io_uring 但缺少某个操作时，这个操作也立即完成。不需要安装任何东西：这些代码是程序的一部分。

环境变量 `YO_IO_BACKEND` 用来选择：`auto`（默认）、`uring` 或 `epoll`。指定的后端无法启动时，程序以错误结束；写成其他值也是如此。

### macOS：kqueue

`kqueue` 报告描述符何时就绪。普通文件的读写立即完成。系统会合并定时器唤醒，所以 1 ms 的 sleep 大约需要 1.25 ms。

### Windows：完成端口

`recv`、`send`、`recvfrom`、`sendto`、`accept` 以及文件读写是重叠操作，由系统在后台完成。打开和关闭文件，以及针对名字的操作，立即完成。Winsock
的错误会转换成与其他系统相同的错误号，所以 `IoError` 给它们同样的名字（`AddressInUse`、`WouldBlock`……）。

## 操作的保证

以下各点在每个系统上都成立：

- **关闭描述符会结束在它上面等待的操作**，错误为 `EBADF`。用 `dup2` 覆盖它也一样。
- **中止任务会取消它所等待的操作**，被中止的 `recv` 不取走任何数据。系统无法立即收回操作时，任务和它的缓冲区会保留到操作结束
  （[取消任务](./ASYNC_AWAIT.md#取消任务)）。
- **向已关闭的对端写入，在 `std/net` 中是一个错误**（`BrokenPipe`），绝不会是信号 `SIGPIPE`。在 `std/sys` 中，这是
  `stream_write` 的行为；`send` 则原样传递你的标志。
- **同一个流套接字上同时有两个 `recv`** 时，它们得到的字节各不相同，但在 io_uring 上，后发出的那个可能得到较早的字节。请只在一个任务中读一个流。

有一点不同：在 macOS 上以及使用 epoll 时，`accept`、`connect`，以及对管道或终端的 `read` 和
`write`，需要非阻塞的描述符（`O_NONBLOCK`）。std 创建的每个套接字和管道都是。阻塞的描述符会在调用期间一直拖住事件循环。

## Windows 上的差异

- `symlink` 需要管理员权限或开发者模式。
- 文件时间的精度是 100 ns。
- `on_signal` 对 `SIGINT`、`SIGTERM` 以及 C 库的其他信号有效。`kill` 可以探测一个进程（信号 0）和结束它（`SIGKILL`）。
- `fchown` 和 `chownat` 不改变任何东西。`fadvise` 什么也不做。
- `setfl` 只能对套接字和管道设置 `O_NONBLOCK`，`getfl` 返回 0。
- `flock` 的锁是强制性的：没有请求锁的程序也会被挡住。

## WebAssembly

| | `wasm32-unknown-emscripten` | `wasm32-wasip1` |
| --- | --- | --- |
| 任务、定时器 | 有 | 有 |
| 读写已打开的描述符 | 有 | 有 |
| 按名字访问文件 | 有 | `ENOSYS` |
| 套接字、DNS、进程、监视文件 | `ENOSYS` | `ENOSYS` |

在 `wasm32-wasip1` 下，调用了以下任一函数的程序会在启动时得到 WebAssembly 运行时的错误 `unknown import`：`pipe`、`dup2`、
`readlink`、`realpath`、`access`、`fchmod`、`chmodat`、`fchown`、`chownat`、`utime`、`futime`、`lutime`、`statfs`、
`fallocate`、`umask`。见 [WASM.md](./WASM.md)。
