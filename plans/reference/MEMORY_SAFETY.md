# Memory safety: the unsafe gate

**Status: REFERENCE, authoritative** for the `unsafe(...)` marker and what it gates. The ownership and borrowing rules
that make safe code safe are [`VALUES_AND_OWNERSHIP.md`](VALUES_AND_OWNERSHIP.md). The user guide is
`docs/en-US/MEMORY_SAFETY.md`. The decision this document states is
[`VERDICTS-112`](../verdicts/VERDICTS-112-delete-allow-unsafe.md) (UA-A in v0.2.93, UA-B in v0.2.94 and v0.2.95). The original
design with its rollout checklists is [`archive/MEMORY_SAFETY.md`](../archive/MEMORY_SAFETY.md); the phase labels A, B, D,
E and G are kept because the compiler's comments and `plans/DECISIONS.tsv` cite them. Phase C, the per-file privilege
gate, is gone.

## The contract

Code outside `unsafe(...)` cannot express undefined behaviour. A raw pointer is a value any file may hold; every
operation that uses one, or trusts one, is written inside `unsafe(...)`, so the unsafe surface is greppable per operation
and a function that has any is an *unsafe function*.

Everything else that makes safe code safe is the ownership model: unique owners, moves checked at compile time,
references with origins and an exclusivity checker, bounds-checked indexing, `Rc`/`Arc` that count in their own
`Clone`/`Drop`, and no implicit copies of owning values. The claim is not a proof: it is that every construct that causes
UB is named by a mark, and the abstractions std hands out are audited.

There is no `unsafe fn`, no function colouring, no file-level permission and no path-based one: a file under `std/` writes
`unsafe(...)` like any other. A module is safe when it has no unsafe function, and `unsafe-baseline.tsv` keeps it so
("The count" below).

## Phase A — the `unsafe(...)` marker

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

**The raw operations.** Outside `unsafe(...)` each is E1001 (`raw_operation_error`, `src/evaluator/memory-safety.yo`):

| Raw operation | Instead, in safe code |
| --- | --- |
| a pointer read or write (`p.*`, `p.* = v`, `consume(p.* = v)`), a borrow through one (`&p.*`) | `x : &mut T`, an owned collection, a slice borrow |
| `addr_of(x)` | `x : &mut T`, or pass the owner |
| **rule P**: a call whose callee's declared signature takes a type that exposes `*(T)`: `p.add(n)`, `drop_in_place(p)`, any function on a pointer | the safe wrapper of that function |
| an `extern "c"` call, and a runtime extern (`__yo_*`) called outside std | a std wrapper (`std/sys`, `std/fs`) |
| **making a function value of such a function**: `f := C.toupper`, or `C.toupper` as an argument, field, element or result (`judge_extern_function_value`, `src/evaluator/calls/function.yo`) | a Yo function that checks its arguments and makes the call |
| `asm(...)`, a `union(...)` member read | an `enum` and `match` |
| the ownership intrinsics (`__yo_drop_in_place`, the reference-count forms), the heap-cell primitives | `drop(x)`, `Rc.new(v)`, `Arc.new(v)` |
| a `Send` or `Sync` claim, `unsafe(impl(T, Send()))` | a type whose fields are `Send` |

**What needs no mark**, because an address is data: naming `*(T)` in a parameter, field or return type, holding, storing,
returning and comparing a pointer, casting one to another pointer type, and declaring an `extern(...)` or
`c_include(...)` member.

**What "exposes a pointer" means.** Rule P reads the declared type: `*(T)` itself, or a type that carries one through a
field any module can read. A `_`-private field exposes nothing, nor does a type parameter. `Io` and `Allocator` are no
exception: their two words are private to std. An `Allocator` comes from `Allocator.global()`, `Allocator.from(&STATE)`
or `Allocator.from_raw(state)`, a hand-made `Io` from `Io.from_raw(ctx, vtable)`, and `raw_ctx()` and `raw_vtable()` read
the words; the raw doors take a pointer, so the caller's `unsafe(...)` is there.

**The region is lexical.** A raw operation's token lies between the parentheses of an `unsafe(` written in the same
module. A caller's wrap admits nothing in the body of a function it calls, a generic one included.

**The mark is honest.** An `unsafe(...)` that admits no raw operation is E1002; a body evaluated once per instance (a
generic function, a trait's default member) is not judged, because one instance may need the wrap and another not. A trait
`impl` for a type that exposes a pointer holds no `unsafe(...)` (**rule T**, E1003): a generic caller reaches the member
through the trait and cannot be marked.

**The compiler follows no raw pointer.** A value that holds one privately (a handle, a buffer owner) is stored, pushed and
returned like any other, and no lifetime is inferred for the pointer: whoever wrote `unsafe(...)` answers for it
([`VERDICTS-133`](../verdicts/VERDICTS-133.md)). `unsafe(...)` does not turn the borrow checker off either: a reborrow through
a reference is a loan there as anywhere, and only a `*` hop over a raw pointer has no owner to hold.

**`unwrap` and its siblings are ordinary functions.** `unwrap`, `expect`, `unwrap_err` and `expect_err` state a
`requires`, checked at run time.

## Phase B — what a closure may capture

A closure may not capture a value that cannot outlive the call it was lent to. The rule is the origin checker's: a borrow
capture carries the captured places' origin (VALUES_AND_OWNERSHIP §6, decision 38), so a closure that captures a `&mut`
lock body parameter cannot leave the critical section (`Mutex.with_lock`).

## Destroying in place

`drop_in_place(p : *(T))` is the prelude's in-place destructor, Rust's `ptr::drop_in_place`: it runs the drop glue of
the value `p` points at without moving it out, and leaves dead bytes behind (initialize the slot with
`unsafe(consume(p.* = v))` or free it). A collection uses it on the elements it owns through a raw buffer. Safe code ends
a value early with `drop(x)`, which moves `x` in. `drop_in_place`'s body is the intrinsic `__yo_drop_in_place`. The
compiler's own drop, `__yo_drop`, is not source vocabulary in any file: it is accepted only in code the compiler
synthesizes.

## Phase D — the std boundary

std's public API carries no raw pointer in a signature its users are meant to call without a mark. Receivers and
parameters are `&Self`, `&mut Self` or by value; a byte range is a slice (`&[u8]`, `&mut [u8]`); an API that exposes
storage returns a raw pointer, which the caller can hold and cannot use outside `unsafe(...)`. Every index is
bounds-checked (a trap, or an `Option`). This is the abstraction-as-safety pattern of Rust's `Vec<T>` and Swift's
`Array<T>`: the implementation is marked, the interface is safe. `yo public-safe-report [path]` flags a public function
whose signature exposes `*(T)` outside an `extern(...)` block.

## Phase E — Tooling

- `yo unsafe-report [path]` lists every `unsafe(...)` site, `asm(...)` block and `extern(...)`/`c_include(...)`
  declaration as `file:line:col`, with the `// SAFETY:` comment of the preceding lines under each `unsafe(...)` finding,
  and the unsafe functions per module.
- `yo fix <path> --unsafe-wraps` wraps every raw operation written outside `unsafe(...)` and removes every empty wrap.
- `--allocator debug` reports leaks and heap misuse at run time; it is the leak oracle now that a strong `Rc`/`Arc`
  cycle leaks by design (VALUES_AND_OWNERSHIP decision 48).

**The count.** `unsafe-baseline.tsv` beside `yo.toml` (`yo unsafe-report <dir> --write-baseline`) lists each module's
number of unsafe functions, and a module it does not list has 0. `yo build` fails when a count rises, so a module's first
`unsafe(...)` is a line somebody added to that file.

## Phase G — file-level flags are `pragma(...)`

Every file-level flag is a `pragma(Pragma.X);` call, and each is a directive to the module loader or the test runner:
`SkipPrelude`, the `SkipWasm*` and `SkipWindows` target skips, `NeedsLeakVerdict`. None changes what compiles or what is
checked. The test runner reads the skips with a text scan before evaluation; `SkipPrelude` is detected from the AST shape
before the prelude loads. There are no comment directives. A pragma that named a variant once and does not now
(`AllowUnsafe`, `Verify`, `VerifyOrAssert`) is E0402, and `yo fix` deletes the line.

## FFI

Any file may declare an `extern("c", …)` or `c_include(...)` member, and each call site is wrapped in `unsafe(...)`. A
call through a function value needs the mark only by rule P, never by which function the value holds: `unsafe(C.f)`,
where the value is made, answers for the C function. `g :: C.f` and `type_of(C.f)` make none. std
wraps the C library in safe functions (`std/sys`, `std/fs`, `std/libc/*` behind safe callers). A name starting with
`__yo_` cannot be bound by an FFI member outside std (E0407, VALUES_AND_OWNERSHIP §9).

**The rule holds in a dependency's modules too.** A fetched package with an unwrapped raw operation is E1001 in the
building package's own check, naming the package and its version; the repair is a release of that package.

## Audit discipline

- Each `unsafe(...)` site in std carries a `// SAFETY:` comment stating the invariant it relies on.
- std's unsafe surface is the functions `yo unsafe-report std` lists; a release reviews its diff.
- The adversarial safe-code probes (`scripts/test7.sh`) exercise the claim from user code.
- An `unsafe(...)` may not rely on state that code without one can write, such as a public pointer field or a writable
  global. Privacy is the tool, and rule T is the one place the compiler enforces it.

## What this does not guarantee

- Integer overflow is never UB: `+`, `-`, `*`, unary negation, division by zero and oversized shifts abort with a
  diagnostic; wrapping, checked and saturating arithmetic are spelled methods (`wrapping_add`, `checked_add`,
  `saturating_add`). A panic or an abort is not a memory error.
- A strong `Rc`/`Arc` cycle leaks; leaks are not unsafety.
- An unsafe function can still write UB, and so can a C function called with a violated precondition: the mark localizes
  the audit, it does not remove it.
- Deadlock and logic races between threads are not memory errors and are not prevented.
- Soundness holes in the checker itself are bugs, filed as S1 issues; whether the soundness claim (S) is made for a
  release is recorded in its notes.
