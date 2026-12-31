# VERDICTS-112 — `Pragma.AllowUnsafe` is deleted before the freeze: a pointer is safe to hold, and every use of one goes inside `unsafe(...)` (Fable 5.2, 2026-12-11)

Status: the verdict as delivered. VERDICTS-111 answered "Should we also delete the AllowUnsafe pragma?" with "keep it", because the pragma does three jobs that `unsafe(...)` does not. The maintainer read that and decided the same day: "lets plan to delete AllowUnsafe then". This verdict designs the deletion: what replaces each of the three jobs, when it lands, and in which PRs. It replaces the keep-section of VERDICTS-111.

**Adopted 2026-12-11.** The deletion is the maintainer's decision (maintainer, 2026-12-11: "lets plan to delete AllowUnsafe then"). On the verdict's open question, the maintainer decided (maintainer, 2026-12-11) that the `unwrap`/`expect` ban (E0611) goes with the pragma: the four methods take a `requires`, and the 702 sites stay run-time asserts counted by RV-1. Rule P on the signature and default-deny through RV-1's ratchet file are this verdict's calls, adopted as written. The edits of "Edits to the other verdicts and plans" are applied: `VERDICTS-110` and `VERDICTS-111` carry the amendments, `plans/backlog/PROVED_BY_DEFAULT.md` (UW is UA-A and UA-B), `plans/backlog/DEFAULT_ON_VERIFICATION.md`, `plans/backlog/AGENT_ONLY_POSITION.md` RV-1, `plans/backlog/USER_DEFINED_IO_EXECUTORS.md`, `plans/backlog/ALLOCATOR_PLACEMENT.md`, `plans/ROADMAP.md` and `plans/DECISIONS.tsv`. `plans/reference/MEMORY_SAFETY.md`, the docs, the pack and `yo explain` change with UA-B, when the code lands; the JoinHandle issue doc gains its line when JH-A merges. The probes `raw.yo`, `ext.yo`, `hold.yo` and `unw.yo` are in [`VERDICTS-111`](VERDICTS-111-proved-by-default.md)'s appendix and `issues/repros/2026-12-11-yo-unsafe-report-misses-unwrapped-raw-operations.yo`.

Fact base: `origin/develop` `4e814846a` (v0.2.87), read. **measured** = run with the installed `yo 0.2.86`, or counted on that commit; the function counts are lexical and include closures. **read** = from source. *Judgment* = an assessment. Nothing was built.

## Verdict

**The pragma goes, in two generations, before the 0.3 freeze. Nothing replaces it in source. A raw pointer becomes a value any file may hold; reading through one, making one, and handing one to a function are raw operations and need `unsafe(...)`.**

| Part | Ruling | Confidence |
| --- | --- | --- |
| Holding a pointer | **Safe, in any file:** naming `*(T)`, storing, comparing, returning, casting between pointer types | 75% |
| Using a pointer | **Raw operations, each an error outside `unsafe(...)`:** VERDICTS-111's UW list, and one more, rule P | 75% |
| Rule P, the call-site rule | **A call to a function or inherent method whose declared signature takes a type that exposes `*(T)` is a raw operation.** The signature is the mark. No `unsafe fn`, no new syntax | 70% |
| Rule T, trait impls | A trait `impl` for a type that exposes `*(T)` contains no `unsafe(...)`: a generic caller cannot be marked, so the impl may not read through the pointer | 65% |
| Safe by default | **No pragma and no setting.** A module with no unsafe function is safe, and RV-1 holds it there: the count of unsafe functions per module, where a module that is not listed has 0 | 65% |
| `unwrap` and `expect` | **The ban goes with the pragma.** The four methods take a `requires`. The 702 sites are not rewritten: each is a run-time assert until it is proved, counted and ratcheted | 65%. *Decided (maintainer, 2026-12-11)* |
| The other gates | `extern`, `c_include` and `global_asm` declarations: legal in any file, inert until called, listed. `asm`, a union read, and the destroying and raw ownership builtins: inside `unsafe(...)` | 75% |
| Timing | **Before the freeze.** The pragma is in 565 files and in 14 doc pages per language; 0.3 should not ship it and 0.4 delete it. The freeze moves by about two releases | 75% |

## What was measured

| Fact | Result | Label |
| --- | --- | --- |
| Files with the pragma line | std 147, `src/` 111, `tests/` 307 (170 test files): 565. `docs/en-US`: 14 pages mention it | measured |
| Where the compiler asks for the privilege | About 100 sites in 30 files of `src/evaluator/`, through `is_implicitly_unsafe_capable_file` and its siblings (`src/evaluator/memory-safety.yo:135`) | measured (grep) |
| What it gates, by diagnostic | Raw pointer values, `unsafe(...)`, `extern(...)`, `c_include(...)`, `asm(...)`, `global_asm(...)`, a union member read, the destroying builtins, `unwrap`/`expect` (E0611) | read |
| A safe file that holds a pointer | `p := xs.ptr();` is "Raw pointer values are not available in safe code" | measured |
| A privileged file with a bare `p.*` | Passes `yo check`; `yo unsafe-report` shows 0 sites | measured |
| Functions that take a raw pointer in a declared parameter | std 232 of 3,549 (68 contain `unsafe(`, 164 do not). `src/` 7 of 8,119 (none contains it) | measured |
| Functions that return one | std 113, `src/` 6 | measured |
| Trait impls for a pointer type | 6 live, all in the prelude and none reads through the pointer: `Comptime`, `Runtime`, `Clone`, `Copy`, `Eq`, `Ord` (`std/prelude.yo:7328–7400`). Arithmetic is three inherent methods, `add`, `sub`, `offset_from` (`:7361`); five operator impls on `*(void)` are commented out (`:7330`) | read |
| `unwrap`/`expect` sites in privileged non-test files | std 319, `src/` 383 | measured |
| The banned names | `unwrap`, `expect`, `unwrap_err`, `expect_err` (`is_class1_panic_method_name`, `memory-safety.yo:667`); none carries a `requires` (`std/prelude.yo:8660`, `:9044`) | read |
| The gate on a parameter type today | Not the rule the reference states. It walks the type's **representation** and exempts by hand: `Allocator` and `Io` by name, the unique `Box`, a value that owns a `?*E` buffer and frees it (`_type_repr_contains_raw_ptr`, `src/types/utils.yo:4498–4520`; used at `src/evaluator/types/function.yo:2886`). MEMORY_SAFETY says "checked per expression, not per byte layout" | read |
| `JoinHandle(T)` | `struct(__future : *T)` (`std/prelude.yo:13814`): one private field. A safe file cannot write `fn(h : JoinHandle(i32))`: "Raw-pointer-carrying types ('JoinHandle(i32)') are not available in safe code" (S2, filed 2026-12-11 on `origin/v0288/jha`) | read |
| `Io` and `Allocator` | Two **public** pointer fields each, `ctx : ?*void` and `vtable` (`std/prelude.yo:349`, `:14012`). Built by a struct literal at 9 sites in 5 files (3 std, 2 tests); the fields are read outside the prelude in 6 std files and 3 of `src/`; `src/codegen` names them on 49 lines | measured (grep) |
| Field privacy | A field named `_x` is private to its module (`plans/reference/MEMBER_VISIBILITY.md:9`) | read |
| CLI cases that name the gate | 72 | measured |
| `yo fix` today | `--generic-bounds`, `--module-names`; `--future-io-row` was added for one sweep and retired (#2399) | read |

## Job 1: who may hold and pass a pointer

**The design: the pointer is a value, and every way of acting on it is marked.**

| Construct | After the deletion |
| --- | --- |
| `*(T)` in a parameter, field, return type or `size_of`; holding, storing, returning, comparing a pointer; a cast between pointer types | Legal in any file, no wrap |
| `p.*` read or write, `consume(p.* = v)`, pointer arithmetic (`add`, `sub`, `offset_from`), `addr_of(x)`, an integer cast to a pointer | Inside `unsafe(...)` (UW) |
| A call to an `extern` or `c_include` function; `asm(...)`; a union member read; `drop_in_place` and the raw ownership builtins | Inside `unsafe(...)` |
| **Rule P:** a call to a function, an inherent method or a function value whose declared signature has a parameter or receiver type that exposes `*(T)` | Inside `unsafe(...)` |
| **Rule T:** a trait `impl` for a type that exposes `*(T)` | Contains no `unsafe(...)` |
| An `extern`, `c_include` or `global_asm` declaration | Legal in any file; listed by `yo unsafe-report` |
| An `unsafe(...)` with no raw operation inside | An error |

**"Exposes" is decided by what a caller can name, never by layout.** A type exposes `*(T)` when it is a pointer, or an `Option`, tuple, array or enum payload of one, or a struct with such a field that is not `_`-private. A struct whose pointer fields are all private exposes nothing: only its own module can put a pointer in it. A parameter declared as a type parameter exposes nothing, whatever it is instantiated with. This is the rule MEMORY_SAFETY states ("the structural rule"). It is not the predicate the compiler runs today, and the next section is about the difference.

The case from VERDICTS-111:

```yo ignore
p := xs.ptr(); // legal in any file: a pointer is a value
drop(xs);
v := read_at(p, usize(0)); // error: `read_at` takes `*(i32)`; passing a raw pointer goes inside unsafe(...)
w := unsafe(read_at(p, usize(0))); // compiles, and this function is now unsafe: not proved, listed, counted
```

**Why this is sound.** A dereference is inside a token. The pointer it reads came from the function's own work, from a private field its module maintains, or from a parameter. In the third case rule P put a token in the caller, which is the function that knows where the pointer came from. So every path from a pointer's origin to a read crosses a token in a function that can vouch for it. That is Rust's contract, with one difference: Rust asks the author of `read_at` to write `unsafe fn`, and a forgotten mark is silent (it has a lint for it, `not_unsafe_ptr_arg_deref`). Here the signature is the mark, so nothing can be forgotten and no person has to review it.

**With origins and borrows.** Nothing changes for `&T` and `&mut T`. A raw pointer carries no origin, which is exactly why making one from a place (`addr_of`) and turning one back into a place (`p.*`) are both raw operations: they are the two points where the origin checker stops seeing.

**Why not `unsafe fn`.** It adds syntax and a judgment per function, and MEMORY_SAFETY rules out function colouring. Rule P colours by type, which the reader of a signature already sees.

**What rule P costs.** 164 std functions take a pointer and contain no token today. Under P most of them gain one, because they pass the pointer on. A function that only compares or stores its pointer is over-marked: its callers wrap a harmless call.

**What stays the author's duty,** as in Rust: an `unsafe(...)` may not rely on state that code without a token can write, such as a public pointer field or a writable global. Privacy is the tool, and rule T is the one place the compiler enforces it.

### The opaque-handle list goes too, and with it the S2 filed today

The parameter gate asks whether a type's bytes hold a pointer, and then exempts the types someone remembered: `Allocator`, `Io`, `Box`, a buffer owner. `JoinHandle` was not remembered, so a file without the pragma cannot hand a task's handle to a helper (`issues/fixed/2026-12-11-a-safe-file-cannot-take-a-joinhandle-as-a-parameter.md`). The lane's fix adds it to the list. That is right for v0.2.88, and it puts a third name on a list that will need a fourth. *Note at adoption (2026-12-12):* the fix that landed (#2433) did not add a name. It applied this verdict's privacy predicate to the parameter gate: a `_`-private pointer field does not count. UA-A extends that predicate to rule P and deletes the by-name list; `Io` and `Allocator` stay on it until UA-B makes their fields private.

**Under rule P there is no list, because the predicate is privacy.**

| Type | Under the predicate above | What UA does |
| --- | --- | --- |
| `JoinHandle(T)` (`__future`), `ArrayList(T)` (`_ptr`, `std/collections/array-list.yo:51`), and every type built the same way | Private pointer field: exposes nothing. Any file takes one as a parameter and passes it with no token | UA-A deletes the parameter gate and `parameter_type_contains_raw_ptr`. The S2's test stays as the regression test |
| `Io`, `Allocator` | **Public `ctx` and `vtable`: they expose a pointer.** Every call that takes an `Io` would need a token | The fields become `_ctx` and `_vtable`. `Io.from_raw(ctx, vtable)` and `Allocator.from_raw(ctx, vtable)` build one; they take pointers, so rule P puts a token on every hand-made executor and allocator |
| A view struct with a public pointer field | Exposes one: a call that takes it needs a token | Nothing. This is the bare view MEMORY_SAFETY already rejects |

**Why `Io` and `Allocator` cannot stay on a list.** The list is sound today only because a safe file cannot hold a pointer at all. Once holding is legal, a file with no token can write `Io(ctx : .None, vtable : p)` from any `p` it holds and call `io.spawn(...)`, which jumps through `p`. An exemption by name would let that through. Privacy does not: the literal no longer compiles outside the prelude, and `from_raw` is marked by its signature.

**As built (UA-B, v0.2.94).** Three differences. (1) `Allocator.from_raw` keeps the signature of [`ZIG_STYLE_ALLOCATORS`](../backlog/ZIG_STYLE_ALLOCATORS.md) §8.3 T5, `state : *T` over an `AllocOps` impl, which landed after this verdict was written: a `(ctx, vtable)` form would be a second raw door beside it. A hand-written `AllocatorVTable` therefore has no way in. `Io.from_raw(ctx, vtable)` is as written here, until EX-3's `IoOps` ([`USER_DEFINED_IO_EXECUTORS`](../backlog/USER_DEFINED_IO_EXECUTORS.md) §15). (2) `raw_ctx()` and `raw_vtable()` read the two words outside the prelude. (3) UA-A did not teach codegen the new labels, so the v0.2.93 seed cannot build a std that spells the fields `_ctx` and `_vtable`: in v0.2.94 the fields are private by declaration (E0405, `private_field_blocked`) and keep their spelling, and the rename follows the next seed ([`SEED_VERSION_AUTOMATION`](../backlog/SEED_VERSION_AUTOMATION.md)). A program sees no difference between the two.

**The seed.** `src/codegen` names the two fields on 49 lines. If the emitted C reaches them by member name, the rename needs the compiler that knows the new names, so it is UA-B's. UA-A then keeps `Io` and `Allocator` as the predicate's last two names for one release, and still rejects their struct literal outside `unsafe(...)`.

## Job 2: safe by default

**Nothing in source says a module is safe. A module is safe when it has no unsafe function, and a ratchet keeps it so.**

- `yo unsafe-report` lists unsafe functions per module (VERDICTS-111, PD9), and `yo context`'s index marks them.
- RV-1's file, which lands with S6a, carries the count of unsafe functions per module. `yo build` fails when a count rises and the file was not edited. **A module the file does not list has 0**, also in a package with no file. So the first `unsafe(...)` in a module is a build failure until one line is added to a file beside `yo.toml`, and `yo diff` shows that line.
- That is the pragma's permission, moved from a line in each of 565 files to one line per unsafe module in one file, with a number in it that can only fall without an edit.
- The docs' sentence changes from "a file is safe unless it declares the pragma" to "code outside `unsafe(...)` cannot express undefined behaviour, and a package's ratchet file names every module that has any".

Not chosen: a build setting (it would let an invocation decide, which VERDICTS-105 rules out) and a `forbid` pragma (the maintainer has just removed the verification pragmas).

## Job 3: `unwrap` and `expect`

**The ban is deleted with the pragma, and the four methods get a precondition.**

- `unwrap` and `expect` take `requires(self.is_some())` or `requires(self.is_ok())`; `unwrap_err` and `expect_err` the mirror. E0611 and `is_class1_panic_method_name` go. This is AGENT_ONLY_POSITION's own ruling: "a panic is declared by a `requires`".
- **The 702 sites are not rewritten.** A `requires` keeps its entry assert in every mode, so each site behaves as it does today.
- **What keeps the ban's pressure.** From S6a the lenient mode reports a call whose `requires` it did not prove, and RV-1 counts them. The count may not rise, so new code cannot add an unproved `unwrap` without an edit that shows. At S7 each one is proved or its function is unsafe.
- Why not the alternatives. Rewriting 702 sites to `match` and `panic` is the same abort in three lines. Wrapping them in `unsafe(...)` would make `unsafe` mean two things. Keeping the ban in every file would need the rewrite first.

**What is lost until S5 puts `Option` in the subset:** a safe file can call `unwrap`, and the only brake is the count. Today it is a compile error.

## Timing and steps

**Before the freeze**, for the reason VERDICTS-110 gave for the verification pragmas: a name 0.3 ships and 0.4 deletes. Here the name is on the first line of most std files and in the first page of the safety docs. UW was already placed before the freeze, and it is the same sweep.

| Step | Content | Seed |
| --- | --- | --- |
| **UA-A** (Generation A) | The compiler: UW, rules P and T, the empty-wrap error; each of the roughly 100 privilege checks becomes "inside `unsafe(...)`" or nothing; `pragma(Pragma.AllowUnsafe);` is accepted and does nothing; E0611 deleted and the `requires` added in the prelude; `yo unsafe-report` by function; RV-1's unsafe count; the parameter gate and its opaque-handle list deleted, except `Io` and `Allocator` for this one release. `yo fix --unsafe-wraps` wraps every flagged site. The tree: std, `src/` and `tests/` are swept with it; **the pragma lines stay**, because the seed still rejects a raw construct in a file without one | The seed accepts every new wrap: they are all in files it sees as privileged |
| **UA-B** (Generation B) | The 565 lines are removed by `yo fix`; `Io`'s and `Allocator`'s fields become private behind `from_raw`, and the last two names leave the predicate; the variant leaves the prelude, and the registry and `is_implicitly_unsafe_capable_file` leave the compiler; `plans/reference/MEMORY_SAFETY.md`, the 14 doc pages in both languages, the pack and `yo explain`; the 72 CLI cases re-recorded. `yo fix --unsafe-wraps` is retired one release later, as `--future-io-row` was | needs the release that carries UA-A |

The wraps `yo fix` adds are mechanical, and they assert nothing new: every one is in a file that was privileged as a whole.

| Release (*Judgment*) | Verification and safety content |
| --- | --- |
| v0.2.88 to v0.2.90 | As in VERDICTS-110, revised: SF, S2b, SE-A, SE-B |
| v0.2.91 | S6a, with RV-1's file |
| v0.2.92 | **UA-A**. It replaces the UW row of VERDICTS-111 |
| v0.2.93 | **UA-B** |
| v0.2.94 | S6c; the 0.3 feature freeze |
| v0.3.0 | The label release |

UA-A is the large one: a compiler change across 30 files, a `yo fix` mode, and a sweep whose size is not known until the new checks run once. If it takes two releases, the freeze follows it.

## Edits to the other verdicts and plans

- **VERDICTS-111:** the section "Should `Pragma.AllowUnsafe` go too?" is replaced by a pointer here. In "What marks a function unsafe", the row "`Pragma.AllowUnsafe`: unchanged" becomes "deleted (VERDICTS-112); RV-1's count per module is the lock", and rule P and rule T join the table. Stage UW becomes UA-A and UA-B. PD9 stands.
- **VERDICTS-110:** the staged plan's freeze row moves to v0.2.94, and the v0.2.90 note about the wrap rule points here.
- **`plans/reference/MEMORY_SAFETY.md`:** "Two layers" becomes one. Phase C, the privilege gate, is replaced by the table of Job 1; the `unwrap` section by Job 3.
- **The S2 of 2026-12-11** (`issues/fixed/2026-12-11-a-safe-file-cannot-take-a-joinhandle-as-a-parameter.md`): its lane fix lands in v0.2.88 as written. Its doc gains one line: the list it extends is deleted by UA-A. *Note at adoption (2026-12-12):* not applied. The fix (#2433) landed the privacy predicate itself, so there is no list entry to delete; UA-A extends the predicate to rule P.
- **USER_DEFINED_IO_EXECUTORS and ALLOCATOR_PLACEMENT:** a user executor or allocator is built with `from_raw` inside `unsafe(...)`, not with a struct literal.
- **AGENT_ONLY_POSITION RV-1:** the unsafe count is per module, and a missing entry is 0.
- **ROADMAP:** rows v0.2.92 and v0.2.93; the freeze in v0.2.94.

## What would change my mind

- **Rule P on the signature.** The sweep showing that more than about a fifth of P's wraps are on callees that never read their pointer. P would then key on "takes a pointer and contains `unsafe(...)`", which is exact and is no longer readable from the signature alone.
- **Privacy as the only exemption.** UA-A's first run listing more than a handful of std types with a public pointer field that ordinary code must pass around. Each one is a rename and a constructor; past about ten, P would take the cost in tokens instead.
- **Rule T.** A std type that must free or read through an exposed pointer in a trait method and cannot make the field private.
- **The ratchet as the default.** RV-1 not landing with S6a. The freeze would then ship the report only, and the default-deny would follow.
- **The ban going.** The maintainer wanting `unwrap` to stay a compile error in 0.3. The cost is a `yo fix` rewrite of 702 sites to `match` and `panic`, in UA-A.
- **Before the freeze.** UA-A's sweep running past three releases. I would still hold the freeze: after it, the deletion breaks every file that uses a raw construct.
- **`addr_of` as a raw operation.** The sweep showing most of the 424 sites are arguments of calls that P or the extern rule already wraps. Nothing changes then.

## Findings

- **Data:** the pragma is consulted for more than pointers. The same predicate gates union reads, the destroying builtins, `global_asm` and the `unwrap` ban. UA-A's first task is the list of all of them, one row each in MEMORY_SAFETY.
- **Data:** pointer arithmetic is three inherent methods on `*T` (`std/prelude.yo:7361`), so rule P covers it by itself: their receiver is a pointer. The six trait impls for `*T` satisfy rule T as written.
- **Carried from VERDICTS-111, to file (S3):** `yo unsafe-report` shows 0 sites for a file with a bare `p.*`. UA-A closes it.
- **Data:** the parameter gate does not implement the rule the reference states. It walks the representation and exempts four kinds of type by hand, and the S2 of 2026-12-11 is the first type the list missed. A user type with a private `*T` field and a `Drop` hits the same error as a parameter of a safe file today.
- **To check in UA-A:** whether std has other types with a public pointer field that safe code passes by value. A lexical pass finds candidates in `std/collections/hash-map.yo` and `std/sys/`; it was not classified.
- **Not measured:** how many raw operations and pointer-passing calls are unwrapped today; which of the 164 pointer-taking std functions only hold their pointer.
