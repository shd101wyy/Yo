# Memory safety: the unsafe gate

**Status: REFERENCE, authoritative** for the `unsafe(...)` marker and the per-file privilege gate. The ownership and
borrowing rules that make safe code safe are [`VALUES_AND_OWNERSHIP.md`](VALUES_AND_OWNERSHIP.md). The user guide is
`docs/en-US/MEMORY_SAFETY.md`. The original design with its rollout checklists is
[`archive/MEMORY_SAFETY.md`](../archive/MEMORY_SAFETY.md). The phase labels A–G below are kept because the compiler's
comments cite them.

**Changed by UA-A, v0.2.93 ([`VERDICTS-112`](../verdicts/VERDICTS-112-delete-allow-unsafe.md)):** the per-file privilege gate is deleted. Holding a pointer is safe in any file; every raw operation, and rule P's pointer-passing call, goes inside a lexical `unsafe(...)` (E1001), an empty wrap is E1002, a trait impl for a type exposing a pointer holds none (E1003), `Pragma.AllowUnsafe` is accepted and ignored, and E0611 is gone (the four methods take a `requires`). The tree follows `.github/instructions/yo-syntax.instructions.md` ("`unsafe(...)`"); this document is rewritten in UA-B, and the text below describes the tree before UA-A.

## The contract

User code cannot express undefined behaviour. Two layers do it:

1. **The per-file privilege gate** (Phase C). A file is safe unless it declares `pragma(Pragma.AllowUnsafe);`. Safe
   files cannot name or produce a raw pointer, declare FFI, write `asm(...)` or `unsafe(...)`, or read a union member.
2. **The `unsafe(...)` marker** (Phase A). Inside a privileged file, every `extern "c"` call is wrapped in `unsafe(...)`,
   and std wraps every pointer read, write and computation, so the unsafe surface is greppable per operation.

Everything else that makes safe code safe is the ownership model: unique owners, moves checked at compile time,
references with origins and an exclusivity checker, bounds-checked indexing, `Rc`/`Arc` that count in their own
`Clone`/`Drop`, and no implicit copies of owning values. The claim is not a proof: it is that the constructs that cause
UB are absent from a safe file's vocabulary, and the abstractions std hands out are audited.

There is no `unsafe fn`, no function colouring, and no path-based privilege: a file under `std/` declares the pragma like
any other.

## Phase A — `unsafe(...)` marker

`unsafe(expr)` is a builtin call that takes exactly one expression, like `return(...)` or `consume(...)`. It is a
compile-time marker: codegen lowers it to its argument.

```yo ignore
v := unsafe(p.*);
unsafe(p.* = i32(12));
bump :: (fn(p : *i32) -> i32)(
  unsafe({
    p.* = (p.* + i32(1));
    p.*
  })
);
```

- **Enforced:** an `extern "c"` call site in a privileged file must be inside `unsafe(...)`. The pragma authorizes
  declaring the symbol; the wrap marks each call.
- **Convention (std, keyed off by `yo unsafe-report`):** a pointer dereference (`p.*`, `p.* = v`), `consume(p.* = v)`,
  pointer arithmetic (`p.add(n)`, `p.sub(n)`, `p.offset_from(q)`) and an in-place destroy (`drop_in_place(p)`).
- **Not gated** (an address is data): `addr_of(x)`, passing, storing or returning a `*(T)`, pointer comparison, pointer
  casts (`(*u8)(p)`), `asm(...)` (the keyword is the marker), and `extern(...)`/`c_include(...)` declarations.

## Phase B — what a closure may capture

A closure may not capture a value that cannot outlive the call it was lent to. Today the rule is the origin checker's:
a borrow capture carries the captured places' origin (VALUES_AND_OWNERSHIP §6, decision 38), so a closure that
captures a `&mut` lock body parameter cannot leave the critical section (`Mutex.with_lock`), and a capture of a
control-bound value (a `ctl` handler) is rejected at the capture token.

## Phase C — Privilege gate

`pragma(Pragma.AllowUnsafe);` at the top of a file makes it unsafe-capable. `Pragma` is an enum in `std/prelude.yo`;
the argument is comptime-known, so a file's privilege is fixed before its body is evaluated. Code expanded from a
derive or another compiler synthesis (`auto-generated://`) carries no privilege of its own.

**The structural rule.** In a safe file no expression may have type `*(T)` or carry one through a public field, and no
declaration may name `*(T)` in a parameter, field or return type. It is checked per expression, not per byte layout: a
value whose private representation holds pointers (`ArrayList(T)`, `String`) is fine, because its user-visible type is
not a pointer and its pointer fields are private. A plain struct with a public pointer field (a bare view) is rejected,
because a safe file could pass it to an API that reads through the pointer after the storage moved.

| Rejected in a safe file | Instead |
| --- | --- |
| `*(T)` in a parameter, field or return type | an owned collection, `x : &mut T`, `Rc(T)`/`Arc(T)`, a std wrapper |
| `addr_of(expr)`, or any expression of type `*(T)` | `x : &mut T`, or pass the owner |
| holding a raw pointer value an API returns (`s.ptr()`, a pointer iterator's `Option(*(T))`) | the safe API (`len()`, indexing, ranges), `for(&xs, …)` / `for(&mut xs, …)`, a slice borrow (`&mut [u8]`) |
| `unsafe(...)` | the std API, or the pragma |
| `asm(...)` | the pragma |
| `extern(...)` / `c_include(...)` | a std wrapper (`std/sys`, `std/fs`) |
| pointer arithmetic | indexing |
| `consume(p.* = v)` on a pointer | `:=` |
| reading a `union(...)` member | an `enum` and `match` |

Every error names the construct and the safe alternative. The principle: a user who cannot construct a raw pointer
cannot dereference one.

**`unwrap` is not safe-code vocabulary.** `unwrap`, `expect`, `unwrap_err` and `expect_err` on an `Option`/`Result` are
E0611 in a safe file: the receiver's type says the operation may fail, and safe code handles the failure (`match`, the
non-panicking combinators).

### Destroying in place

`drop_in_place(p : *(T))` is the prelude's in-place destructor, Rust's `ptr::drop_in_place`: it runs the drop glue of
the value `p` points at without moving it out, and leaves dead bytes behind (initialize the slot with
`unsafe(consume(p.* = v))` or free it). A collection uses it on the elements it owns through a raw buffer. Safe code ends
a value early with `drop(x)`, which moves `x` in. `drop_in_place`'s body is the intrinsic `__yo_drop_in_place`. The
compiler's own drop, `__yo_drop`, is not source vocabulary in any file: it is accepted only in code the compiler
synthesizes, and rejected in an `AllowUnsafe` file, the prelude, a user macro and a derive rule's code string.

## Phase D — the std boundary

std's public API carries no raw pointer in a signature a safe file can call. Receivers and parameters are `&Self`,
`&mut Self` or by value; a byte range is a slice (`&[u8]`, `&mut [u8]`); an API that exposes storage returns a raw
pointer, which the value gate then rejects in a safe file. std never hands a safe file a bare view struct. Construction
with arbitrary pointer contents is impossible from a safe file, and every index is bounds-checked (a trap, or an
`Option`). This is the abstraction-as-safety pattern of Rust's `Vec<T>` and Swift's `Array<T>`: the implementation is
privileged, the interface is safe. `yo public-safe-report [path]` flags a public function whose signature exposes
`*(T)` outside an `extern(...)` block.

## Phase E — Tooling

- `yo unsafe-report [path]` lists every `unsafe(...)` site, `asm(...)` block, `extern(...)`/`c_include(...)`
  declaration and pragma'd file, as `file:line:col`, with the `// SAFETY:` comment of the three preceding lines under
  each `unsafe(...)` finding.
- `--allocator debug` reports leaks and heap misuse at run time; it is the leak oracle now that a strong `Rc`/`Arc`
  cycle leaks by design (VALUES_AND_OWNERSHIP decision 48).

## Phase G — file-level flags are `pragma(...)`

Every file-level compiler flag is a `pragma(Pragma.X);` call: `AllowUnsafe`, `AllowMacroDef`, `SkipPrelude` and the
`SkipWasm*` target skips. The test runner reads the `SkipWasm*` pragmas with a text scan before evaluation;
`SkipPrelude` is detected from the AST shape before the prelude loads. There are no comment directives.

## FFI

An `extern("c", …)` or `c_include(...)` declaration needs the pragma, and each call site is wrapped in `unsafe(...)`.
std wraps the C library in safe functions (`std/sys`, `std/fs`, `std/libc/*` behind safe callers), so a safe file reaches
the system through std. A name starting with `__yo_` cannot be bound by an FFI member outside std (E0407,
VALUES_AND_OWNERSHIP §9).

## Audit discipline

- Each `unsafe(...)` site in std carries a `// SAFETY:` comment stating the invariant it relies on.
- std's unsafe surface is the set of pragma'd files `yo unsafe-report std` lists; a release reviews its diff.
- The adversarial safe-code probes (`scripts/test7.sh`) exercise the claim from user code.

## What this does not guarantee

- Integer overflow is never UB: `+`, `-`, `*`, unary negation, division by zero and oversized shifts abort with a
  diagnostic; wrapping, checked and saturating arithmetic are spelled methods (`wrapping_add`, `checked_add`,
  `saturating_add`). A panic or an abort is not a memory error.
- A strong `Rc`/`Arc` cycle leaks; leaks are not unsafety.
- A privileged file can still write UB, and so can a C function called with a violated precondition: the gate
  localizes the audit, it does not remove it.
- Deadlock and logic races between threads are not memory errors and are not prevented.
- Soundness holes in the checker itself are bugs, filed as S1 issues; whether the soundness claim (S) is made for a
  release is recorded in its notes.
