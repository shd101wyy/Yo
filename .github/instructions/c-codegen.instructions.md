---
applyTo: "src/codegen/**"
description: "Use when working on C code generation, the codegen transpiler, emitting C code, or fixing C output bugs. Covers C11 standard compliance, emitter patterns, async lowering, RC/drop emission, effects codegen and allocators."
---

# C Codegen Conventions

- Stick with **C11 standard**. No GNU extensions (`__builtin_*` included): we target multiple C compilers, and MSVC makes C11 the ceiling.
- No `setjmp`/`longjmp` for state machine generation (async/await).
- Do not call `emitter.emitLine` several times when one `emitter.emitLine(multi-line string)` does.
- If a codegen bug is hard to debug from the emitter source, edit the generated C until it works, document what you found, then fix the emitter in `src/codegen/`. Never weaken the failing test; extract a minimal repro (AGENTS.md).
- `--debug-parallelism` / `--debug-async-await` turn on the runtimes' debug output.

## A function's body is printed from its lowered form (`src/codegen/yir/`)

The evaluator lowers each checked body to YIR (`src/evaluator/yir-build/`, `src/yir/body.yo`; `plans/backlog/LOWERED_IR.md`), and `src/codegen/yir/` prints C from it. No printer reads the AST, an `ExprInfo` or a table of the evaluator.

- **`src/codegen/yir/core.yo`** has the rules of the directory: which file owns what, and that a value's text never outlives the statement it was made for. `names.yo` (`CNames`) is the one door to codegen's registries: how C spells a type, a member or a symbol.
- **A wrong order, a missing drop or a wrong value is the lowering's**, not the printer's: read the body first (`YO_YIR=dump:<name>`, `debugging.instructions.md`), then its C. A printed body names its locals `__yo_l<N>` and its labels `__yo_s<N>`, after the locals and statements of the dump.
- **What a body does not say is an error, never a guess.** A printer function answers `Unprinted` with a reason (`src/codegen/shared/unprinted.yo`); a function without a text that something names ends the compile (`print_emit_report`, `src/codegen/yir/switch.yo`).
- **What is not a body** is written by `src/codegen/functions/`, `types/`, `exprs/` and `async/`: prototypes, type declarations, drop glue, vtables, constructors, a future's cell around its step, the runtimes.
- The LLVM printer (`src/codegen/llvm/`) reads the same bodies. A fact both need is data in `src/codegen/shared/` or `src/layout/`, never C text.

## `#line` directives (`--line-directives`, plans/reference/LINE_DIRECTIVES.md)

- **With the flag OFF, emission is byte-identical to the pre-flag compiler** (a standing acceptance property).
- **A line's position is its statement's**: the printer keeps the source token of each line it writes, and `switch.yo` hands it to `Emitter.set_yo_line_position` (a no-op without the flag). The emitter dedupes adjacent lines from one `.yo` line. Function boundaries call `em.clear_yo_line_position()` so scaffolding keeps honest C numbering.
- **Restore directives** are emitted as `#line 00000000 "<c>"`: the 8 zeros are a MARKER (the real number is unknowable while the declarations buffer still grows). `Emitter.patch_restore_line_numbers` (via `sections`/`print`) and `_ca_patch_chunk_markers` in `chunk-assembly.yo` rewrite the digits against the final layout. Never emit a zero-padded number yourself: a leading-zero pp-number reads as octal.
- **Pseudo-paths never map**: `_` (error nodes), `drop` (synthesized drops), `auto-generated://` (expansions). The gate is `Emitter.set_yo_line_position`.
- The **code spill is disabled** with the flag (a marker in the spill file cannot be patched in place); chunked emission rewrites markers per translation unit. `assemble_chunks` mints chunk names from the driver's `<base>_chunk` prefix: `src/cli.yo`'s `_pad3` and `_ca_pad3` must stay in sync.
- `yo compile x.yo --line-directives -g -o x && lldb ./x` steps through `.yo` files; a failing C compile re-renders the C compiler's stderr as diagnostics with `.yo` spans.

## Writing emitted C inside a Yo backtick literal

Runtime C is emitted from backtick string literals in `src/codegen/`.

1. **Write the C as ONE multi-line backtick literal**, not a right-nested `+` staircase of one-line literals (`yo fmt` renders that as an unreadable ladder). A real newline is a newline and `"` needs no escaping. Model: `src/codegen/async/runtime-io-macos.yo`'s kqueue block.
2. **A `\r` or `\n` inside the literal becomes a REAL control character in the emitted C** (`'\r'` emits `'<CR>'`, and clang reports `expected expression` on a line that looks fine). Write `\\n` / `\\r` when the C source must contain the escape (hence the doubled `ASYNC_DEBUG("...\\n")`), or compare with numeric codes and a comment (`== 13 || == 10`). Only `\n`, `\r` and `\"` are transformed; `\` + newline passes through, so `#define X \` continuations work.
3. **A backtick inside the literal must be escaped as `` \` ``**, including inside an emitted C comment: an unescaped one closes the string, the rest is parsed as Yo, and the error (`E0008: paren-less function and operator calls are not supported`) points at a word inside the C comment. Ordinary Yo comments may contain backticks freely. The escape is supported, survives `yo fmt`, and emits a real backtick:

   ```yo
   c := `// reads \`state\` first, then registers
   static int x = 1;`;
   ```

4. **A new runtime function must be DECLARED before anything that calls it.** The declarations buffer is flushed before the code buffer, so a call emitted into declarations reaching a later `static` definition fails (`static declaration of 'X' follows non-static declaration`). Hoist the state and a forward declaration into the flags block (`src/codegen/async/runtime-core.yo` does this for the waker); `generate_object_constructor_declarations` (`src/codegen/functions/declarations.yo`) forward-declares `__yo_decr_rc`/`__yo_incr_rc` and their `_atomic` counterparts for this reason.
5. **A per-type helper generated on first use goes to side buffers, never through `context.base.emitter`.** It needs the complete type (so not at the top of declarations) and is called from bodies written into declarations mid-codegen (async disposes, spawn wrappers); callers also swap `context.base.emitter` for a scratch emitter spliced into a function body, so file-scope text written through it lands inside a function. Pattern: the value-enum drop functions (`_value_enum_rc_fn`, `src/codegen/exprs/drop-dup.yo`): a `void*` prototype that names no type goes to a `CodeGenContext` buffer `compile_module` appends to the headers; the `static inline` definition, built under a scratch emitter, goes to a second buffer that closes the declarations section; dedupe by C name.

**Gate for restructuring an emitter literal:** extract every backtick literal from the function, concatenate, unescape, and diff against the same extraction from `HEAD`. Byte-identical output proves no target's C changed.

## Platform runtime C

- **Gate for platform C you cannot compile locally:** `zig cc -target x86_64-windows-gnu` (and `aarch64-windows-gnu`) compiles and links emitted Windows C against MinGW's Win32 headers with the warning flags `src/cli.yo` passes; the link proves the import libraries added to `src/cli.yo` export every symbol you call. A five-line probe with `zig cc -target wasm32-wasi` / `x86_64-linux-musl` / `x86_64-linux-gnu` / `aarch64-macos` (or `emcc`) settles "does this libc define that macro?" per toolchain.
- **Platform constants in runtime C are macro names, never one platform's literal.** `AT_FDCWD` (-2 on macOS, -100 on Linux), `AT_REMOVEDIR`, `AT_SYMLINK_NOFOLLOW` differ per kernel, and the Yo half (`std/sys/constants.yo`, re-exporting `std/libc/fcntl`'s `c_include`) emits the macro name too. The Windows template's `#ifndef AT_FDCWD`-style fallback block is the one sanctioned place for a literal (the CRT defines none). `tests/internal/uring-runtime.test.yo` pins the spellings per target.
- **Windows reparse-point structs: spell them as the kernel writes them.** `REPARSE_DATA_BUFFER` (driver-kit `<ntifs.h>` only, so runtime code defines it) is `DWORD ReparseTag; USHORT ReparseDataLength; USHORT Reserved;` with the name block at offset **8** (the often-quoted `DWORD ReparseDataLength` shifts every offset by 2). The symlink variant (`IO_REPARSE_TAG_SYMLINK`) has a `ULONG Flags` before `PathBuffer`, the mount-point variant does not: compute `PathBuffer`'s base per tag.
- **A `__yo_*` runtime function exists only where its preamble is emitted.** The threading preamble
  (`src/codegen/types/generation.yo`, defining the `__yo_thread_self()` macro) is in every program; the
  async runtime core (`src/codegen/async/runtime-core.yo`, defining `__yo_get_thread_id`) is emitted only when
  `context.uses_async` (`generate_all_functions`, `src/codegen/functions/generation.yo`). std code that calls an
  async-core symbol fails to link in every program without `io`, so std takes thread identity from
  `__yo_thread_self` (declared in `std/sync/mutex.yo`). Before calling a runtime function from std, find its
  preamble and the preamble's gate, then compile a probe whose `main` takes no `io`.
- **Winsock errors never reach `errno`:** every socket-error site translates through `__yo_wsa_to_errno` (`runtime-io-windows.yo`), or `IoError.from_errno` reports "unknown I/O error (os error 10048)".

## What a C type declaration holds: `src/layout/`

- **The member list of a declared type is data**: `declared_shape(ty)` (`src/layout/shape.yo`) for a struct, a tuple, a union, an enum or a future interface, `array_shape`, `dyn_box_shape` and `future_value_shape` for the wrappers. `src/codegen/types/generation.yo` prints from it, and the layout engine (`layout_of`, `src/layout/layout.yo`) computes sizes and offsets from it. A change to what a declaration holds (a field added, erased or reordered) is made there, never in the printer.
- **`YO_LAYOUT_CHECK=1 yo compile …`** (or `yo test`) ends the C declarations with a `_Static_assert` on the size, the alignment and each member offset of every declared type, and on the number `size_of` or `align_of` folds to where it differs. CI's language suites run with it on every platform. A failure names the C type and the number: the shape, the scalar table or `get_size_of_type` (`src/types/utils.yo`) is wrong, not the C.
- **A new target, or a scalar type**, needs its row in `scalar_table` (`src/layout/layout.yo`): `scripts/check-layout.sh <yo>` puts every type of `tests/layout/corpus.yo` to `clang --target` for each supported triple.
- **How a value crosses a call** is `lower_signature` (`src/codegen/llvm/abi.yo`), the C ABI for the LLVM backend; the C backend leaves it to the C compiler. `scripts/abi-oracle.sh <yo> [program.yo …]` compares it with clang on random shapes and on every prototype of the programs. A failure prints both signatures. `YO_ABI_CHECK=dump yo compile …` is the dump it reads, noted where a prototype is declared (`generate_function_declaration`).
- An `io.async` state machine and its frame are still printed as text (`src/codegen/exprs/async.yo`); they have no shape.
- **A newtype is a typedef of its field's C type, except a newtype of `unit`**: C's `void` declares no variable, so it is `typedef struct { uint8_t _zst[0]; }` (no byte, as `Array(T, 0)`: `size_of` is 0, and 4 on the MSVC ABI, where C has no struct of 0 bytes; `size_of` (`src/types/utils.yo`) and the layout (`declared_shape`, a record with no member) say the same) and a construction is `((T){})`.

## Spelling a Yo name in C: `__yo_v_` (src/codegen/utils/index.yo)

Every Yo-derived LOCAL, PARAMETER, FIELD and enum VARIANT payload member is emitted with the prefix `__yo_v_` (`x` is `__yo_v_x`, `opt.value` is `opt.data.__yo_v_Some.__yo_v_value`): a header may define a macro of any spelling, so no Yo name is emitted bare (issues/fixed/emitted-c-identifiers-collide-with-header-macros.md).

| Name | Function |
| --- | --- |
| Yo local, parameter, capture, field label, union member | `sanitize_for_c_identifier(name, false)` |
| A field of a struct that may be ADOPTED from a header (`Point : Type`) | `c_field_name(owner_type, label)` (raw header spelling when adopted) |
| An enum variant's member in the `data` union | `c_variant_member_name(variant)` |
| A real C symbol (`c_include`/`extern("c")` function or global) | `sanitize_for_c_identifier(name, true)` |
| An ABI or a fragment: exported/extern "Yo" function names, function ids, pieces of type/static names | `c_symbol_name(s)` (no prefix) |

- `sanitize_for_c_identifier(_, false)` is idempotent and leaves compiler-generated shapes alone (names starting with `_`, `fn_yo_id_…`, `yo_id_…`, `closure_yo_id_…`, `var_…`). Apply it at the DECLARATION and at EVERY USE; sets keyed by emitted names (`declared_c_var_names`, `declared_scopes`, `local_shadowed_variables`) are queried with the sanitized spelling. A raw Yo name pasted into C (`.${label} =`, `closure_context->${name}`, a hard-coded `self` or `.Some`/`.value`) is a C compile error.
- A local of a body is `__yo_l<N>`, numbered by the lowered body, so two locals of one Yo name never collide. Only parameters, fields, captures and globals carry their Yo names.

## A codegen fix does not license the source form until the seed has it

`yo build` compiles `std/` and `src/` with the SEED's codegen (`SEED_VERSION` in `.github/workflows/test.yml`). After fixing a miscompile, keep every workaround spelling in `std/`/`src/` until `SEED_VERSION` carries the fix. Tests do not catch a premature rewrite (test binaries use the tree's codegen); a seed-built stage 1 scoring the cli-cases (`scripts/bootstrap/gates_fast.sh`) does, as does comparing a suite run's file count with `find tests -name '*.test.yo'` (issues/fixed/seed-built-compiler-read-dir-reports-every-entry-as-the-zero-file-type.md).

## Async/await threading model

The model (one single-threaded event loop per OS thread; parallelism is separate) is in AGENTS.md. Worker threads from the parallelism runtime that share an OS thread share its event loop.

**Platform implementations:**

- **Linux**: `io_uring` (the ring layer `__yo_kring_*` is Yo's own, written from `<linux/io_uring.h>` and the man pages; **never open or copy liburing to change it**: every Linux program with async I/O contains this layer, so a copied part would oblige its author to carry a notice), with an epoll fallback where the ring cannot exist (`plans/reference/LINUX_ASYNC_IO_PERFORMANCE.md`). An op that can finish now finishes inline (socket ops try `MSG_DONTWAIT` first; metadata ops and creating/truncating opens, which io_uring always punts to io-wq, are plain syscalls). Sleeps are a userspace timer heap whose earliest deadline bounds the wait. Reserve SQEs through `__yo_io_get_sqe` (it flushes a full SQ), never `__yo_uring_get_sqe`. An inline attempt must not run ahead of a queued op of the same direction on that fd (`__yo_io_fd_busy`). Any path that closes a descriptor (including `dup2` over an open fd) calls `__yo_io_close_hook` first.
- **macOS**: `kqueue`, same rules (`plans/reference/MACOS_ASYNC_IO_PERFORMANCE.md`).
  - Regular file I/O is synchronous: `pread` first (`ESPIPE`/`ENXIO` → the readiness path), and `F_GETFL` before a write (macOS `pwrite` honors the offset on `O_APPEND`).
  - Pipes and sockets try inline (`MSG_DONTWAIT`) and park only on would-block, on a per-(fd, filter) **registration**: a FIFO of waiters in the per-fd slot table `__yo_kq_slots`.
  - **One knote per (ident, filter)**, registered `EV_DISPATCH` and re-enabled per park with `EV_ADD|EV_ENABLE` (XNU's `EV_ADD` alone does NOT re-enable a dispatched knote). Events match registrations by **(ident, filter), never udata**.
  - Every parked op sets `cancel_fn`/`backend_link` and holds a future reference; an inline attempt must not run ahead of a parked op of the same direction (`__yo_kq_dir_busy`).
  - A zero-timeout `kevent()` that finds nothing is expensive (~12 µs): non-blocking passes probe with `select()` on the kqueue fd first (`__yo_kq_has_events`), and `__yo_io_poll` skips the kernel when the next step blocks anyway.
  - Timers are a userspace heap; poll/fs-event handles live in one watch kqueue nested in the loop's.
  - Any path that closes a descriptor (including `dup2`) calls the per-thread `__yo_kq_close_hook` first (the sys runtime is emitted for every program, so it cannot name kqueue symbols directly).
- **Windows**: IOCP, per-thread `GetQueuedCompletionStatus` with `NumberOfConcurrentThreads = 1`.

**Implications for runtime code:**

- No mutexes, atomics or other synchronization on async runtime variables (`__yo_pending_io_count`, timer lists, future state).
- All per-thread event loop state is `_Thread_local`, on every target, Windows included (`__declspec(thread)` is ignored by the MinGW front ends): `__yo_pending_io_count`, `__yo_active_watch_count`, `__yo_io_initialized`, `__yo_async_scheduler_initialized`, the backend handle (`__yo_io_ring`, `__yo_kq`, `__yo_io_iocp`), and lists like `__yo_active_fs_events`, `__yo_active_polls`, `__yo_win_timer_head`.
- Process-global state (signal handlers, WSA init, TTY/console settings, umask) stays `static`.
- **Thread exit releases what no loop driver ended** (`__yo_async_thread_exit_release`, installed by `__yo_async_arm_thread_exit`, `runtime-core.yo`). A test body or plain `main(io)` is driven by synchronous awaits, so this is where its pending work is freed.
  - Every backend teardown first aborts the tasks parked on its pending futures (`__yo_io_teardown_abort_waiters`: aborts the waiter through its ordinary path, then fails a still-pending future so the aborted task is enqueued); the hook then drains the ready queue by running each task's aborted-entry guard, never its body. A new backend teardown that strands a pending future must call the helper first, walking a SNAPSHOT of the futures (the abort can free registrations under the walk).
  - It quiesces the cross-thread inbox first, as a loop driver does, and runs a queued `__yo_join_wait_fire` even when the wait is already Completed (that entry owns a reference). A new waiter callback whose payload is not a task needs the same treatment.
  - The full-GC runtime's `__yo_cleanup_thread_gc` calls the hook BEFORE its dispose/free passes (after them it would drop captures the GC already freed); keep that order.
- **Two runtime records are recycled per thread** (AFA-9a, `plans/reference/ALLOCATION_FREE_ASYNC.md` §5 "AFA-9, measured"): the timer node (`__yo_timer_free`: `__yo_timer_arm` takes one, and expiry, cancel and `__yo_timer_teardown` give it back; Linux and macOS) and the park token (`__yo_waker_token_free`, `runtime-core.yo`). The token's list is its **owner's**: `__yo_waker_token_unref` gives a token back only when `__yo_this_loop_ready && t->owner == &__yo_this_loop` (a thread that never ran a loop compares no address and initializes none), because a cloned `Waker` handle may drop the token's last reference on any other thread, and that release keeps `__yo_free`. A new node pool follows the node pools' rule (the continuation, epoll pending and registration, kqueue, ring fd, IOCP overlapped lists): a node is taken and given on ONE thread, and the list is drained where that thread's backend teardown or `__yo_async_free_cont_pool` runs, which the thread-exit hook calls (`issues/fixed/2026-10-17-the-epoll-backend-leaks-its-recycled-pendings-and-registrations-at-thread-exit.md`). A record whose last release can run on another thread is recycled by its owner only, as the park token is.

## The C of an `io.async` body

- **Shape: a frame and its step** (plans/reference/ALLOCATION_FREE_ASYNC.md §3, AFA-3). The body goes into `int <cell>_step(<cell>_frame* sm, T* __yo_res, __yo_future_header_t* __yo_task)`. It answers `__YO_STEP_PENDING`, `_READY` (`*__yo_res = v; sm->__yo_fs = -1;`) or `_ABORTED` (`sm->__yo_fs = -2;`). `sm` is the FRAME and `__yo_task` the block it runs in: a waiter registration and a budget yield name `__yo_task->vt->resume` and `__yo_task`, never `sm`. `<id>_resume(void*)` is the task's entry: the aborted-entry guard, one step of the root frame, then the completion, wake and release from its answer.
- **The step's statements are printed like any body's** (`src/codegen/yir/steps.yo`, through `TaskPrinter`, `src/codegen/exprs/async.yo`); a `gen` or `coro` step is printed by the same code (`src/codegen/exprs/gen.yo`). The lowered body says which locals are fields of the frame (`Body.frame`, `src/yir/frames.yo`) and what a suspended frame drops, in order. The field of local `N` is `frame_local_field(N)` (`src/codegen/shared/step.yo`). To keep a local across a suspension, or out of the frame, change `frames.yo`, never the C.
- **The cell is the task prefix, the result, the walk gate and the root frame.** `struct <cell>_struct { __YO_FUTURE_PREFIX; T result; void* __yo_walk_gate; union { struct { <frame fields> }; <cell>_frame __yo_root; }; }`. The prefix `state` is the TASK's (0 cold, 1 running, -1, -2, -3, -4); the frame's own state is `__yo_fs`. Both structs are emitted after every body (`flush_sm_struct_definitions`, `src/codegen/exprs/async.yo`), from `SmStructText`, each after the frames it embeds: the frame's union of children is known only then.
- **An await of an `io.async` instance embeds its child** (`_embeddable_child`, `src/codegen/async/state-machine.yo`; AFA-7: no cell fallback): the operand's C type names a `FrameInfo` (`CodeGenContext.frame_infos`, registered by `define_async_future`). An instance (`future_values`) with no registered frame, a missing `Io` argument, or a child frame that reaches the parent (`_frame_reaches`; the evaluator's E0936 rejects every await and `io.spawn_scoped` cycle) is a `codegen_fatal`, never a cell. Any other operand (a box, an `IoFuture`, a join's future) is a block already and goes through `sm->__yo_await_slot`, which owns an anonymous future; a named one is awaited in place.
- **An await outside `io.async` keeps the task's cell on the C stack** (`src/codegen/yir/starts.yo`) when the operand is an `io.async` value, decided from its type alone. Every exit releases it with `__yo_sm_stack_release(cell, <cell>_dispose_in_place, sizeof(<cell>))`, which panics unless the awaiter's reference is the last, runs the dispose and unpoisons the bytes.
- **The abort walk descends into the embedded child.** `<cell>_frame_abort(frame)` aborts what the frame is suspended on in its state, through the embedded child's own `_frame_abort`: -1 when an operation is still in flight (the hook leaves the task -4), else the resumes the task is owed. `<cell>_frame_walk(frame)` releases the slot, walks the live child, then drops the frame's locals newest first (`LoweredTask.drops`), with a linger check after each; captures that hold a `ScopedJoinHandle` are the walk's last, oldest entry, and `_frame_release` drops them only while `__yo_walk` is below that entry (the AFA-4c ruling, §4).
- **The future prefix points at a per-type vtable** (`__yo_future_vtable_t`: `resume`, `cancel_pending`, `io_offset`). A raw I/O future's `vt` is NULL; every read tests `X->vt && X->vt->op`. `io_offset` is where the task's `Io` is (`future_vt_io_offset`, `src/codegen/exprs/async.yo`; `(size_t)-1` for a body that never reads it): an await or spawn that starts a cell gives the task the receiver with `__yo_future_set_io(f, &io, sizeof io)` (`_emit_io_injection`, `src/codegen/async/state-machine.yo`).
- **`__yo_box_future_new(f)`, the erased future** (AFA-4): `f`'s value constructor allocates the task block cold, and the result is that block as the generic `Future(T)` interface pointer. An await of the box starts it in its block through the erased path; a spawn makes the block the task, with no second allocation. `alloc : a` on `io.spawn` or the box starts the value with its placed twin `<constructor>_in(__yo_alloc_scope_t, value)`: `__yo_rc_alloc_in` plus `__YO_RC_TAG`, so the release goes back to `a` through `__yo_rc_free`.
- **An `io.async` future's value is its captures; its cell is made when it starts** (AFA-2). The pre-pass registers each instance's `FutureValueInfo` (`_register_io_async_future_value`): `struct <block>_fut_t_struct { <capture> __capture; <T> __yo_lent_<x>…; }` is the future type's C type, and `__yo_new_<block>(<block>_fut_t)` makes the cell. Every site that needs a cell starts the value through `future_start_code_of_c_type` (`src/codegen/utils/index.yo`).
- **A capture is identified by its declaration site, never its name** (a pattern binding may shadow a captured name): `is_capture_field_binding(<capture struct id>, name, decl_site)`, recorded per field by `create_capture_type_and_value`.
- **Released machines go back to a per-type pool.** A constructor allocates with `__yo_sm_take(<pool>, sizeof)` (`_sm_alloc_call`); `__yo_dispose_dispatch` returns 1 when it gave the memory to `__yo_sm_give`, and every caller must then skip `__yo_free`. Pools are thread-local, capped at 32 blocks, drained by `__yo_async_free_cont_pool` (the thread-exit hook), and off under ASan (`__YO_SM_POOLS`), so they are tested by the CLI case `async-state-machine-pools`. **A pooled block is always untagged and global-allocator-owned:** `_sm_alloc_call` takes from the pool only when no explicit allocator is current, `__yo_sm_give` refuses a block with `ref_count & __YO_RC_TAG`, and `__yo_sm_pools_drain` frees with `__yo_free`.
- **A `-DYO_ASYNC_STATS` build counts what the lowering allocates and starts.** Without the define every hook is `((void)0)`. Build with `yo compile -D YO_ASYNC_STATS` (or `exe.add_c_flags("-DYO_ASYNC_STATS")` in `build.yo`), then run with `YO_ASYNC_STATS=1`: an `atexit` report on stderr, `yo: async-stats sm_cells=… sync_cells=… io_cells=… cell_starts=… embedded_starts=… spawns=… roots=… ops_in_place=… cells_per_task=…`. A new site counts with `__YO_ASYNC_STAT(__YO_AS_<COUNTER>)`.

## Recorded envs are released at scope exit: look names up through `scope_variables`

`compile` releases recorded environments (`plans/backlog/CODEGEN_MEMORY_REDUCTION.md` §6.1): when an outermost function body finishes evaluating, every `ExprInfo` recorded during it gets a **husk** env (a copy of the body's entry frame list); the body's frames are freed. What codegen needs was recorded then: an atom's `source_variable`, and per-info lists of the variables of its names (`variable_name`, deferred drop/consumed targets, a binder's bound name, a property atom's token).

Rules for the lowering and for the evaluator analyses codegen calls late (`mutation-summary.yo`, `await-analysis.yo`):

- **Never call `get_variables_from_env(ei.env, name)` on a recorded env.** Call `scope_variables(key, env, name)` (`src/expr-info.yo`), or `get_variable_name_for_codegen_at(key, name, env)` for a C name. A live env falls through to the plain lookup; a husk answers from `key`'s records.
- **`key` is the node whose record holds `name`**, not always the node being read: a binding site uses the bound name atom (the `:=` lhs, a destructured field atom, `y` in `y := &mut place`, the pattern binding); a cleanup drop uses the drop target atom; a place's base uses its binder.
- **A new name source needs a record**: the evaluator notes it with `scope_release_note_binding` (a binding) or `scope_release_note_query` (a name the node reads); otherwise a husk answers from the entry frames only.
- **A binding note belongs to its id, not to one info.** One node can carry several infos in a body: the shorthand field `{ a } := p` is `_(a : a)` with ONE atom as label and name, and the destructurer records an info for each. `scope_release_body` lets every info of the id released in the pass answer the note and drops it when the pass ends; a release that took it on the first info left the later one (which replaces the id's records) without the variable, and codegen declared a C local for a name whose reads used the task slot (issues/fixed/2026-12-16-a-record-destructure-after-an-await-in-an-async-body-binds-a-c-local-the-reads-never-see.md).
- **Whole-env scans cannot be answered from records.** A new whole-env reader must keep its nodes' envs out of `scope_release_body` (`src/expr-info.yo`).
- **Verify with shadow mode.** `YO_SCOPE_RELEASE=shadow yo compile src/main.yo --skip-c-compiler -o /tmp/x` answers codegen from kept envs and prints `[scope-release] ... mismatch=N` with a per-kind breakdown; a new site must not raise `mismatch`. The C of `YO_SCOPE_RELEASE=off` and the default must be byte-identical.
- **A body whose evaluation fails is released like any other** (`evaluate_begin_expression`): a definition-time trial swallows its error, so the depth goes back before the error leaves. Until 2026-12-28 it stayed raised, and no later body of that module was released (issues/fixed/2026-12-16-a-swallowed-error-in-a-function-body-turns-off-the-scope-release-for-the-rest-of-the-module.md).
- **`compile` forgets what the trial of a deferred definition recorded** (`forget_trial_records`), except inside the function literals of its body: a generic function that declares a type with methods emits those from the trial's nodes. A stub that says `whose body failed to transpile` for a body that evaluates: run with `YO_DROPPED_RECORDS=1`, which stops codegen at a function whose body has no records because they were dropped, and names the position.

## The global allocator

- No compile flag chooses the heap: the ROOT module's `global_allocator :: <value>;` does (`std/heap`: `System`, `Mimalloc`, `Tlsf`, `Debug`; E0960–E0966). Codegen routes `__yo_malloc`/`__yo_free`/… to the declared value's `alloc`/`realloc`/`free`; with no declaration they are the C library's `malloc`/`free`. A declared heap other than `System` may not link a Yo library (E0966: a library's blocks are the C library's, `yo build` passes each linked Yo library as `--linked-yo-library`).
- `Mimalloc` (`std/heap/mimalloc`): its `link_bundled("mimalloc")` links `<std>/../vendor/mimalloc`. With `vendor/mimalloc/src/static.c` missing, `compile` fails after evaluation and before codegen, naming the path (`_require_bundled_mimalloc`, `src/cli.yo`, called when `is_bundle_linked("mimalloc")` and the C compiler is not skipped). Under `--skip-c-compiler` nothing is checked: the emitted C includes `<mimalloc.h>` through the module's plain `c_include`, so a C compile without mimalloc's include path fails at that `#include`. No fallback to `malloc`. Compile such C by hand with `vendor/mimalloc/src/static.c -Ivendor/mimalloc/include -DMI_BUILD_RELEASE`, or on the C library's heap with `-I scripts/bootstrap/libc_mimalloc`. The link names an object, not the source: `_mimalloc_object` (`src/cli.yo`) compiles `static.c` with the program's flags into `<cache>/objects/<key>.o`, keyed as `object_key` (`src/shared-cache.yo`) does: the C compiler and its version, the flags, the variables it reads and the output of `cc -E -P -dD`; `-v` prints `mimalloc: compiled|cached <object>`, and `YO_BUILD_NO_CACHE=1` puts the source back on the link line.
- `Tlsf(region : addr_of(_HEAP), report_at_exit : …)` (`std/heap/tlsf.yo`): `TlsfHeap` over a root `::` static `Array(u8, N)`, behind a spin lock; the region's size is checked at compile time (64 KiB to 4 GiB − 17 bytes). `Debug(backing, report_at_exit : …)` (`std/heap/debug.yo`) wraps another `GlobalAlloc` with a header check word, fills and counts. Both are plain Yo: no codegen arm.
- `yo test --allocator debug` (internally `compile --test-debug-allocator`, valid only with `--test-harness`): a tracking allocator over the system heap or over the declared heap (`src/codegen/c/allocator-debug.yo`, header/code split; `__yo_aligned_free` IS `__yo_debug_free`).
  - Each block has a header (system pointer, size, allocation number, address-keyed canary), sits on a live list and in a block table keyed by payload address; free/realloc consult the table BEFORE reading the header, so a foreign or evicted pointer never crashes the check. Freed blocks are poisoned 0xDD and quarantined (64 MiB FIFO; the newest always stays).
  - `main` calls `__yo_debug_alloc_init()` first so its atexit report runs LAST; the body marks a normal return with `__yo_debug_alloc_main_returned()`, and only then does a leaked block exit 23 (`yo test` calls it a leak).
  - Roots: `__yo_main_module_init` registers each module global with `__yo_debug_alloc_root`, and a runtime static holding heap for the process's life (the worker array, the GC-state list) is registered the same way. A running thread's stack is NOT a root: threads are counted (`__yo_debug_alloc_thread_enter` before `__yo_raw_thread_create`, `__yo_debug_alloc_thread_leave` as the entry's last statement); the report waits up to 1 s, then lists without judging. A new thread-creation site must call the pair.
  - The program reads the mode through `__yo_debug_alloc_on()` (extern "Yo").

**Out-of-memory policy (all allocators):** runtime sites that cannot propagate failure (RC constructors, async/parallelism runtimes) allocate through `__yo_rc_alloc`, which panics via `__yo_alloc_fail`. Never use a bare `__yo_malloc` result without a NULL check (an explicit `if (!p) return -ENOMEM;` path is preferred where one exists).

## Safe-mode runtime guards (`plans/backlog/SAFE_MODE.md` phases 1–3)

Every guard is a `check` statement of the lowered body (`CheckKind`, `src/yir/body.yo`; made by `src/evaluator/yir-build/`), which the verifier reads too. The C is a comparison and a call of the cold `__yo_ir_check_failed` (`src/codegen/yir/context.yo`), which prints `<what> (at <file>:<line>:<column>)` and aborts:

- **A new operation that can be out of range gets its check in the lowering**, never in the printed text: a printer writes the operation as if its operands were right. An index into a fixed array or a `str`, a division, an overflow, a shift count and a pointer distance over a type of size 0 have one each.
- Only a float-to-integer cast has a C helper, `__yo_sat_*` (`src/codegen/c/collection.yo`): it saturates.
- **`integer_layout` (`src/types/utils.yo`) is the one reading of an integer type's signedness, width and bounds**, fixed-width and C interop alike; a guard or a compile-time range check takes them from it, never from its own list of types. A C type's bounds are the `<limits.h>` names and its width is `sizeof`, so the C compiler decides `long` and the sign of `char`.

Derive width bounds from the type, never hard-coded 61/63 (`usize` is 32 bits on wasm32, i686 and 32-bit Arm). Use `--sanitize undefined` to check the guards themselves are UB-free.

**Every runtime trap is `fflush(stdout); fprintf(stderr, …); __yo_abort();`** Never emit a bare `abort()`: it discards a piped stdout's buffer, so a panicking program's output vanishes from logs. `__yo_abort()` (emitted right after the includes, `src/codegen/c/collection.yo`) flushes and aborts; a site that prints flushes stdout BEFORE its `fprintf` to keep terminal order.

**The Windows main wrapper owns the console code pages.** The Windows arm of `generate_main_wrapper` brackets the body with `__yo_win_console_cp_enter()` / `__yo_win_console_cp_exit()`: enter saves both console code pages and switches them to `CP_UTF8` (Yo emits UTF-8; a legacy ANSI page mojibakes non-ASCII), exit flushes stdout/stderr and restores them (aborts skip the restore). No-ops when the pages are already UTF-8 (a parent Yo process switched them) or no console is attached. `WIN32_LEAN_AND_MEAN` excludes `<wincon.h>`, so the wrapper includes it itself. Test: `tests/internal/main-wrapper-console-cp.test.yo`.

## RC and pointer layout

### RC headers: one layout

Every counted cell starts with `__yo_ref_header_t`, aliased `__yo_rc_prefix_t` (`src/codegen/types/generation.yo`): a `uint32_t` count at offset 0 (top bit = the explicit-allocator tag, below), a 16-bit type id, and a 16-bit word holding the `Weak` count on an `Rc`/`Arc` cell. No cycle collector, no `traverse_fn` (`plans/archive/WEAK_AND_UNCOLLECTED_RC.md` §6). `tests/internal/gc-runtime-atomics.test.yo` pins the runtime text.

The runtime helpers are `static inline`, emitted into every file (`src/codegen/functions/gc-runtime.yo`):

- `__yo_incr_rc` / `__yo_decr_rc`, and `_atomic` variants for atomically counted cells (`Arc`);
- `__yo_dyn_retain` / `__yo_dyn_release` / `__yo_dyn_clone`: a `Dyn` payload's count, through its vtable;
- `__yo_rc_weak_retain` / `__yo_rc_weak_release` / `__yo_rc_weak_upgrade`: `Weak` / `ArcWeak`;

There is no runtime borrow flag: a cell header's 16-bit word is the `Weak` count alone, and no emitted call acquires, releases or asserts a borrow. Aliasing is rejected statically (E0901, E0910, E0913) or checked by `RefCell`.

At count zero, `__yo_dispose_dispatch` switches on the type id to the payload's drop glue, then frees the cell. A type id of 0 frees without a dispose, so a payload whose constructor stamps no id leaks its fields (`debugging.instructions.md`, "Leaks").

Explicit allocators (`plans/reference/EXPLICIT_ALLOCATORS.md`):

- The TOP BIT of `ref_count` is `__YO_RC_TAG`: every count read masks with `__YO_RC_COUNT` (`(ref_count & __YO_RC_COUNT)`), never the raw field.
- A tagged block carries a 16-byte `__yo_alloc_prefix_t` owner prefix AHEAD of the RC header: free through `__yo_rc_free` (routes to the owning allocator), never a bare `__yo_free`.
- There is no allocation scope (no `__yo_current_allocator`). Only a cell primitive's constructor (`__yo_cell`/`__yo_atomic_cell`, the box of `Rc`/`Arc`) is placed: it takes `__yo_alloc_scope_t __yo_sc` first and allocates with `__yo_rc_alloc_in(__yo_sc, …)` (a NULL vtable is the global allocator); the call site passes `alloc`'s `{ctx, vtable}` or `{0, 0}`, and a `Dyn` clone passes `__yo_scope_of_object(self_ptr)`. Every other RC block (a `ref` constructor, `dyn`'s box, an `io.async` state machine, the runtime's own blocks) is global: `__yo_rc_alloc` or the SM pool. A container's `alloc : .Some(a)` hands the `Allocator` straight to its buffer allocation.
- **The allocator interface** (`std/allocator.yo`'s `AllocatorVTable`, mirrored field for field by the emitted `__yo_alloc_vtable_t`): `alloc(ctx, size, align)`, `realloc(ctx, p, old, new, align)`, `free(ctx, p, size, align)`. A placed RC block's prefix is `max(32, align)` bytes, the owner in the last 16 and the extent `{size, align}` in the 16 before. Spell a placed allocation through `CodeGenContext.rc_alloc_in_call` (it passes `_Alignof(T)`), never a literal `__yo_rc_alloc_in(...)`. Changing the vtable's shape changes the runtime text in `_emit_type_runtime_preamble` (`src/codegen/types/generation.yo`) with it; the compiler does not detect a mismatch, because the runtime reaches the vtable through `void*`.
- **`align_of(T)` of a layout only C knows** (an `extern` type, or a struct holding one) folds to a typed unknown, and the C is `_Alignof(T)` (as `sizeof` for `size_of`).

### A `Box` payload projection masks the handle's placed bit

`Box(T) :: newtype(_cell : *T)` is C-transparent, and bit 0 of the cell pointer is the handle's "placed" bit (`plans/reference/ALLOCATOR_PLACEMENT.md` "Related: `Box`'s layout"). Every payload projection (`b.*`, `b.*.field`, `b.*.method()`, `&b.*`, `addr_of(b.*)`, a `Box(p)` pattern) is a step of a place in the lowered body, and `src/codegen/yir/places.yo` writes it with the bit masked; never spell `(*b)` for a `Box`. `tests/box-layout.test.yo` covers every projection.

### A pointer to an unsized type is the fat `__yo_slice_t`

`[T]` and a struct whose last field is `[T]` are unsized (decision 49, `plans/reference/VALUES_AND_OWNERSHIP.md`). Every pointer to one (`&[T]`, `&mut [T]`, `*[T]`, same over a tail struct) is the erased C type `__yo_slice_t { void* ptr; size_t len; }`, emitted once with the type declarations. Spell a pointer's C type with `pointer_c_type_string` (`src/codegen/utils/index.yo`), never `get_type_string(pointee) + "*"`. A `?Sized` generic slot stays thin until specialized (`_pointee_is_fat`, `src/types/utils.yo`, is false for a type variable).

- **An unsized place has no C lvalue**: `CPlace.fat` (`src/codegen/yir/core.yo`) is true and its text is the fat pointer to it. A local bound to `unsize(&a)` is a reference binding declared `__yo_slice_t`.
- **A projection call's place type comes from its callee's declared result**, never the call's recorded type: the read rule (`_projection_result_as_reference`) retypes a call read where a reference is expected (`(bs : &[u8]) = s.as_bytes()`, a `&U` payload, a chain's leaf) as the reference `&U`, which is sized (issues/fixed/2026-12-18-a-str-method-returning-a-slice-is-dereferenced-at-an-annotated-binding.md).
- **A tail struct's `[T]` field is a C flexible array member** (`E items[];`). Other fields are read through the fat pointer's `ptr`, the tail through a fat pointer with the outer `len`. The declaration-order walk (`src/codegen/types/generation.yo`) orders the struct after `E`.
- **`unsize(&a)` is a projection call**: its ExprInfo type is the unsized place, its mode in `unsize_reference_mode` (`src/expr-info.yo`), so the evaluator's `projection_call_mode_of` treats it like a function returning `&T`. Never give a call's ExprInfo a reference type for a reference it yields (a generic `&T` would bind `T` to the reference).
- **`size_of_val`** of a tail struct is `round_up(offsetof(tail) + len * sizeof(E), alignment)`; of `[E]`, `len * sizeof(E)`.
- **`drop_in_place` of an unsized place** (`_emit_unsized_place_drop`, `src/codegen/exprs/rc-fns.yo`) drops a tail struct's fields, then loops over the elements; the loop variables are declared before the element drop is emitted (its code names them).

## Type declaration order: collect before the passes, never declare ahead of them

`generate_type_declarations` (`src/codegen/types/generation.yo`) declares every collected type after the types it holds. A type first met by `get_type_string` is recovered by the on-demand hook (`_on_demand_collect_and_declare`, `src/codegen/codegen-c.yo`): before the passes start (`CodeGenContext.type_declaration_passes_started`, e.g. a frame `preregister_gen_frames` lays out for a generator nobody calls) it only collects the type, and the passes declare it; during them it emits the body at once. `collect_type` does not follow a pointer field, so a phase that collects types after `collect_pointer_pointees` (the async and generator preregistration) is followed by another `collect_pointer_pointees`: a `HashMap(K, V)` collected there points to a `Tuple(K, V)` nothing else collects (issues/fixed/2026-12-17-an-uncalled-generators-frame-declares-a-map-entry-tuple-ahead-of-its-fields.md).

Array wrappers (`Array_<elem>_<n>`) are forward declared first (`_forward_declare_array_wrappers`: a list of arrays points to a wrapper before its element exists) and defined by `_drain_ready_array_wrappers` as soon as their element is defined, and it waits only for the names in `_deferred_decl_cnames` (the structs, complex enums, tuples and unions the topological pass defines). So every LEAF typedef a wrapper can hold by value is emitted before the first drain: `__yo_str` and `__yo_slice_t`, the simple enums and the Dyn fat-pointer structs. A new type kind either joins those leaf passes (it names nothing this pass defines later) or goes into `_deferred_decl_cnames` and drains after its definition (issues/fixed/2026-12-18-a-static-array-of-str-emits-its-wrapper-before-the-str-typedef.md). A union is a node of the topological pass, with a forward typedef of its own (issues/fixed/2026-12-18-a-union-held-by-value-in-a-struct-is-emitted-after-the-struct.md).

## Emission rules that sanitizers enforce

Sanitizer flags (`--sanitize address|leak|undefined`, UBSan non-recovering) and leak testing: `testing.instructions.md`.

- **Never load a value you have not written as its type.** macOS hands out zeroed fresh heap, so a UBSan run there misses uninitialized `bool` loads Linux reports; reproduce with `MallocScribble=1`. A new emitter that SAVES or COPIES an unwritten value (a by-value copy of `MaybeUninit(T).new()`, the old-value save of `consume(p.* = v)`) uses `memcpy` (issues/fixed/consume-assignment-loads-the-uninitialized-old-value.md).
- **A function VALUE is called through exactly the type it was defined with** (`-fsanitize=function`; a `(void*)` cast only hides the mismatch). A `-> Impl(Future(...))` function returns its concrete future value (`<block>_fut_t`), while a `fn(...) -> Impl(Future(...))` slot spells the generic Future pointer, so the thunk starts the value. So every `FuncVal` that becomes a runtime value goes through `fn_value_c_name` (`src/codegen/functions/declarations.yo`), which hands out an erased-signature `__yo_fnval_thunk_<fn>` when the spellings differ, and a call through a function pointer casts to the erased result (`erased_future_result_type_string`). Never use `get_function_entry(..).c_name` in VALUE position.
- **Operands run in the order written**: a call's callee first (`get()(x)`), then its arguments; a constructor's operands follow the labels the call writes, not the field order (issues/fixed/2026-12-23-a-callee-that-is-a-call-runs-after-the-arguments.md, issues/fixed/2026-12-24-labelled-constructor-arguments-run-in-field-order.md). The lowering makes each operand a statement of its own, so the printer has no order to keep.
- **An assignment evaluates its place once**, after the right side: a place whose evaluation runs a call (an Index dispatch `m(k)`, a method in its base chain) is one address in the lowered body, read for the old value and written for the new one.

## Drop glue and the cell runtime

The cell header and runtime helpers: "RC headers: one layout" above.

### Drop glue

Per type the compiler derives a drop glue, the method labelled `__yo_drop_glue` (`DROP_GLUE_METHOD_LABEL`, `src/expr.yo`): it runs the payload's `Drop` and then drops its fields (`_synthesize_and_register_dispose`, `src/codegen/functions/collection.yo`). The label lives only in the method registry; the glue's C name is a `yo_id_…` like any function's. `generate_drop_code_for_value` (`src/codegen/exprs/drop-dup.yo`) lowers a drop by kind:

- a value owning a buffer or with a `Drop` impl (`String`, `ArrayList`, `Box`, `Rc`, `Arc`, a user `Drop` type): its drop glue, then its fields inline. `Rc`'s and `Arc`'s `Drop` impls decrement the cell (VERDICTS-70 row 15);
- a cell primitive (`__yo_cell(V)`, `__yo_atomic_cell(V)`): nothing. It is inert storage; the handle over it releases it in its own `Drop`;
- a value aggregate holding handles: walk its fields, inline or through `__yo_venum_drop_<T>`;
- a `Dyn`: release through its vtable.

Under `--emit-chunks` every translation unit gets its own `static` copy of these helpers (they are the hot path).

The evaluator places each drop; codegen emits it there:

- **Scope end.** `_schedule_scope_end_drops` (`src/evaluator/exprs/begin.yo`) drops a block's owning, unconsumed locals in reverse declaration order, then (for a function body) the by-value parameters.
- **Early exit.** A local the block moves later still owns its value on a `return`/`break`/`continue` taken before the move: the begin epilogue's M3 driver attaches that drop to each such exit; `attach_consumed_binding_exit_drops` does the same for a consuming `match` arm's bindings.
- **Old value.** An assignment, to a local or to a field, drops the value it replaced right after the store (`_drop_unused_old_value_now`, `lookup_immediate_old_value_drop`); the save of that value stands right before the store, after the right side has run, because the right side may replace the same place (`s = f(&mut s)`), so the right side's value is in a temporary first; a value that needs a drop is never implicitly copyable, so nothing can still share it.

### Where a count is taken

A new count is a second owner of counted data. `Rc.clone(h)` / `Arc.clone(h)` take it in the prelude: the statement `consume(__yo_incr_rc(cell))` (`__yo_incr_rc_atomic` for `Arc`) retains the cell, and `Self.from_raw(cell)` reads the handle that owns that count (`Rc.from_raw`, a `__yo_ptr_read` of the cell's address). The release is the handle's `Drop` impl: codegen emits no decrement of its own for a handle. The compiler takes one count on its own: a borrow pin (decision 25), which holds the cell a borrow reaches its place through. There is no dup glue: no `___dup`, no per-type copy function. A `downcast` that copies an owning payload out of a `Dyn` calls the payload's `clone` from the `Dyn`'s `Clone` evidence, which the evaluator requires (`evaluate_downcast`). A place lent to a call takes no count: a `&` argument borrows it, and the checker keeps its owner alive for the call (E0910, E0911, E0913, E0916; an `Rc`/`Arc` payload is read-only through the handle, decision 46). No implicit copy takes a count: every store (`transfer_value_into`, `src/evaluator/utils.yo`) moves a value that needs a drop (`type_needs_drop_glue` is part of `type_requires_explicit_copy`) or rejects the copy (E0901), and copies any other value bitwise. A type that still mentions an open type variable is judged at its instantiation. A last-use move has no count traffic; plain data copies without a count; a `Box` moves and is never counted.

### Where a count is read

Codegen reads no count. `Rc.strong_count(&h)` / `Arc.strong_count(&h)` are prelude methods over the runtime externs `__yo_rc_weak_strong_count` / `__yo_arc_weak_strong_count` (`gc-runtime.yo`; the atomic twin is an acquire load, masked with `__YO_RC_COUNT`), and the emitted call is an ordinary method call with a lent `&h`.

### Owning result temps

A VALUE literal with RC-typed fields passed straight to a call (a tuple `(i32(1), list)`, an array literal, a struct constructor) must carry an OWNING RESULT TEMP (`attach_temp_variable_to_expr` in its evaluator path): the callee does not consume the argument, so the caller's scope-end drop of the temp releases it. A path that skips the attach leaks one reference per RC field per call.

### Move-only values ride the RC machinery

A move-only value type (a value `struct`/`enum`/`newtype` with a `Drop` impl, or an aggregate holding one; `type_is_move_only`, `src/types/utils.yo`) makes `type_needs_drop` true: owning temps, scope-end drops and flow joins like an RC value. `transfer_value_into` moves every value that is not implicitly copyable (`type_requires_explicit_copy`; `transfer_explicit_copy_value`, `src/evaluator/utils.yo`) or rejects the copy (E0901); a closure capture consumes it.

- Its drop (`generate_drop_code_for_value`) calls the type's drop glue first, then drops fields inline. For a `Drop` impl the drop glue is a synthesized `(Self <: Drop).drop(self)` (`destructor_method_name`, `src/evaluator/values/drop-glue.yo`, where `yo check` asks for the same glue; registered by `collect_dispose_methods` → `_synthesize_and_register_value_dispose`); its source is `auto-generated://`, the one caller E0915 (explicit destructor call) exempts.
- Over a `Drop` impl the drop glue takes `self : &mut Self` (a C pointer): `dispose_call_on_value` emits `X(&(value))` so the destructor's writes reach the storage the field drops read; a reference type's header goes through `dispose_fn_thunk`, which passes the address of a local holding the handle (`dispose_function_takes_pointer` decides; a drop glue with no user destructor keeps the by-value ABI).

### A capture's reference is taken once, by whoever decided it

- **A capture-list entry is a field store.** The evaluator decides it on the entry's initializer (`transfer_value_into`): a move consumes its source, a copy is bitwise.
- **An implicit capture is a field store too** (`transfer_captured_variables`, `src/evaluator/utils/closure.yo`). A capture that is not implicitly copyable (`type_requires_explicit_copy`: every value that needs a drop) was MOVED; retaining it leaks it.
- **Every drop an `FnOnce` body schedules for its own capture must carry the tag.** In a closure body, the lowering skips any drop whose target names a capture unless it is tagged `mark_fnonce_capture_drop`. The capture-frame scope-end and early-exit drops (`begin.yo`) carry it, as do the drops for a capture moved on some paths only (`_drop_in_arms_that_keep`, `drop_moves_of_skippable_operand`, tagged when `is_own_fnonce_capture` holds). A new evaluator path that drops a value a sibling path moved must tag it, or the keeping path leaks the capture.

### When a value is dropped (for leak tests)

A temporary is released at the end of its statement, or as long as something borrows from it (`TEMPORARIES.statement-end`): a `match` or `for` holds what it borrows from its subject, a condition's temporary ends once tested. `temporary_of_statement` and `statement_start_token` (`src/expr-info.yo`) decide it for the lowered body's drops and storage ends (`src/evaluator/yir-build/drops.yo`). `_ := v` is a binding and releases at the scope's end. An assignment's old value is released right after the store, so a `Drop` counter read on the next line already sees it.

A missing or a double drop is in the lowered body: read its `drop` statements (`YO_YIR=dump:<name>`). Each stands where the C runs it, on every path out of the scope.

### Call arguments take no count

The evaluator decides one ownership rule for every call form (`consume_argument_for_parameter`, `src/evaluator/calls/helper.yo`): a by-value argument moves or is copied bitwise, and a place lent to a borrowing parameter takes no count (the checker keeps its owner alive for the call). Check a new call form by comparing `f(x.field)`, `T.f(x.field)` and `x.field.g(...)` under `--sanitize address`.

Constructor arguments are stores (`transfer_value_into`, `src/evaluator/calls/type.yo`) for struct and newtype field arguments alike.

### A value without bytes still runs

A `unit` field has no C field and a `unit` argument no C parameter, but the expression that makes it runs: a call that returns `unit` has effects, and a `try` in it returns the error (`issues/fixed/2026-12-07-a-unit-typed-enum-constructor-argument-is-not-generated.md`). In the printer it is `CValue.Effect` (it has to run) or `CValue.Nothing` (`src/codegen/yir/core.yo`).

## `&mut T` parameters

`name : &mut T` lowers to `T*`: the callee reads `(*name)` and writes `(*name) = v`. `comptime(name) : &mut T` is erased.

## `&T` parameters

`name : &T` reaches C **by value** (decision 34) unless the borrow may outlive the call. `fn_param_is_ptr_borrow` (`src/types/utils.yo`) makes it a `T*` when the result may point into a parameter (`-> &T`, an origin-carrying result, any `Impl(...)` result, a future's included: an iterator or a closure that may hold a copy of the reference), when a parameter may store a reference, when the pointee is unsized (`[T]`, `str`) or a `Box` of an unsized payload, and when the slot spells its origin (`name : &(T, q)`, `name : &(T, static)`), since what keeps the reference need not show in the signature (a closure's state, what a `Dyn` hides); a `&Dyn(T)` is its fat pair, by value, and a `&` over a function (`f : &Impl(Fn(...))` filled by a named fn or a `->` literal) is the function pointer, by value. A capture of such an `f` stores the function pointer, not an address (`reference_is_function_pointer`, `src/evaluator/utils.yo`). Only then is `addr_of(name.*)` the caller's place; on a by-value `&T` parameter it is E0921. A function that needs a state's own address through a shared borrow therefore names the origin, or takes a raw `*T` (`plans/backlog/ZIG_STYLE_ALLOCATORS.md` §8.4).

A value built once per type belongs in a `generic(T : Type)` function body (`table :: Table(…)`, then `addr_of(table)`: one C static per specialization). A function that runs while compiling is not collected (`_find_function_calls_in_node`, `src/codegen/functions/collection.yo`): a function literal in its body is emitted where the value it gave holds it.

### What is called by its type alone

An origin is no part of a type's identity, so the type `fn(v : &T) -> R` does not say how a function behind it takes `v`. A call that knows its callee by the type alone passes each `&T` by pointer, whatever its origin (`fn_value_param_is_ptr`, `c_value_params` in `src/codegen/shared/prototype.yo`): a call of a function value, the `call` slot of a `Dyn(Fn(...))`, and, after the receiver, the slot of a `Dyn`'s method (`dyn_method_slot_is_ptr`). The address of a function that takes the value is a thunk's (`__yo_fnval_thunk_<name>`, `fn_value_c_name`), and a `Dyn`'s wrapper dereferences. `fn_abi_param_is_ptr` is only for the signature of a function whose definition is known: its prologue, and a direct call of it.

## Index trait codegen

`value(arg)` dispatched through the Index trait is a call of the impl's method in the lowered body, or a place:

- An `Array`'s element is a step of the place (the builtin `__yo_array_index`), after its bounds check. Index methods backed only by a builtin are detected by `is_function_value_with_only_builtin_yo_inline_function_call` (`src/codegen/utils/index.yo`) and get no C definition.
- Other methods (ArrayList, HashMap, …) are a named call. A range of an `ArrayList` or an `Array` is its `Index(Range(usize))` impl, a `[T]` place; a `str` range is `str`'s `Index(Range(usize))` projection, whose receiver is passed as its fat pair, and a `String` range is `String`'s, a sized receiver passed by address.
- A zero-sized element (`Array(unit, N)`) has no `data` member: its value has no C text, its address is `((void*)0)`.

## Dyn codegen: `dyn_impls` is the whole-program registry, and it decides

`context.base.dyn_impls` holds one entry per `dyn()` CREATION site, keyed by `(dyn_type, concrete_type, convention)`. The collection pass fills it (`collect_required_functions`, `src/codegen/functions/collection.yo`), `fixup_dyn_impl_keys` re-keys it to C names, and everything that emits dyn machinery reads it: box typedefs (`generate_dyn_box_types`), box ctor/dispose and wrapper functions, vtables with their `__yo_typeid_<concrete>` statics (`src/codegen/functions/dyn.yo`). Collection runs before any body is emitted (`src/codegen/codegen-c.yo`), so a body emitter can treat it as complete. Before touching `src/codegen/exprs/downcast.yo`:

- **A registry MISS is a decision, not a fallback.** The is-check is `dyn.vtable->__yo_type_id == &__yo_typeid_<T>`, and that address only lands in a vtable built from an entry, so no entry for `(Dyn, T)` means `downcast` lowers to a constant `.None` (operand still spliced for effect). Falling through to an object cast emits invalid C.
- **Every key carries the convention suffix `dyn_impl_key_suffix`** (`_P` for a `dyn(&v)` instance whose data word is the payload's address, `_A` for a legacy `Arc(V)` cell, empty for the legacy cell), in collection, the fixup's re-key, an upcast target and the `dyn(...)` site alike; without it a `dyn(&c)` and an owned `dyn(Box.new(...))` of one Dyn share an entry and an upcast slot goes NULL.
- **Resolve `concrete_type` through `resolve_some_type_to_concrete` before keying or comparing**, as `generate_dyn_box_types` does: an unresolved `SomeT` turns a real match into a miss.
- A fieldless enum target hides bugs here (it lowers to a C integer, so a bad pointer cast compiles); reproduce with a payload-carrying variant or a struct-shaped value type (`String`).
- **`is_void_type` is false for `unit`, which still renders as C `void`.** An emitter that keeps a call result in a temp (the `Dyn(FnOnce(...))` call slot's `__yo_once_r`) must also test the rendered return type (`return_str == "void"`).

## Function-typed parameters

A function leaves only through its own `return` (ERRORS_AS_VALUES E-5), so no call is followed by a flag test and no frame is left by another function's code: there is no `__yo_effect_escaped`, no unwind value buffer and no escape path in a state machine. A capability is an ordinary parameter (`docs/en-US/CAPABILITIES.md`):

- A function-typed parameter or struct field (`report : (fn(code : i32) -> unit)`) lowers to a C function pointer, and a call through it is an indirect call. A function literal written with `->` is a standalone C function with no capture struct (a capture is E_FN_DEFINITION_CAPTURES); a closure (`=>`) is the capture-struct path.
- **Probe "still generic" with `type_contains_some_type_for_codegen_param`** (`src/evaluator/trait-checking.yo`), never the strict `type_contains_some_type`: a `Function`-typed struct field is an erased fn pointer, so its inner generic does not make the struct still-generic.

## JoinHandle(T) codegen

A task that `JoinHandle.abort()` stops enters `FutureState.Aborted`, state -2. C's `abort()`, which ends the process on a panic, has nothing to do with it.

`JoinHandle(T)` is returned by `io.spawn`; it is a move-only value struct in the prelude that OWNS one reference to the future.

**`io.spawn(task)`** (`src/codegen/yir/starts.yo`):

1. Start the future (an `io.async` value's constructor makes its cell, `future_start_code_of_c_type`) and store the cell pointer in a local.
2. Give the task the receiver `Io` (the call's second dispatched argument).
3. Cold-start only a cold future (state 0): `__yo_incr_rc` (the execution reference), then `vt->resume`. An already-aborted future is not started; its handle reads `.None`.
4. Move the caller's reference into the handle, `(JoinHandle cname){ .__future = fut }` (allocates nothing), materialized into the spawn's own temp so a discarded handle is dropped. Its `Drop` calls `__yo_join_handle_release_raw`; a dropped, never-awaited handle detaches the task (the running task holds its own reference).

**An operation started in place** (AFA-8): `__yo_io_op_new()` (an extern "Yo" call) inside an `io.async` body lowers to `__yo_io_op_place(sm->__yo_op, (void*)__yo_task)` (`emit_io_op_place`, `src/codegen/async/state-machine.yo`) and records the frame in `CodeGenContext.frame_op_slots`; outside a body it stays the runtime's call, a cell of its own. A recorded frame gets one field `__yo_op[__YO_IO_OP_SLOT_SIZE]` (one pending await per frame), zeroed by the frame's initializer, and its `_frame_release` checks it is empty (`__yo_io_op_slot_release`). The placed operation is an `__yo_io_future_t` laid out like an allocator-placed cell (extent and owner prefix, `__YO_RC_TAG`); the owner's ctx is the task, which the operation holds a reference to until its last release (`__yo_io_op_slot_vtable`): that reference is the lingering rule. The operation reaches `io.await` as an `IoFuture` (`__yo_io_op_future`), so it goes through `__yo_await_slot` like any I/O future, and every backend's reference counting and cancel path is unchanged. The native table fills a `sleep`/`park`/`yield_now` field of the in-place shape (`op : *IoOp` after `ctx`, unit result) with `__yo_async_sleep_op`/`_park_op`/`_yield_op` (`native_io_entry_c_name(label, in_place)`); the prelude's three fields have that shape, so `std/sys`'s `sleep`, `park`, `yield_now` and `join_wait` start their operation in the awaiting frame and cost no cell.

**`io.spawn_scoped(f)`** (AFA-4d) lowers the same way and returns a `ScopedJoinHandle(T)`, also one `__future` pointer; its `Drop` aborts the child and releases the reference. When `f` is an `io.async` instance, the child's whole cell is a field of the parent's frame (AFA-6, `emit_scoped_child_place` in `src/codegen/async/state-machine.yo`; `ScopedSlot`, `frame_scoped_slots`). Each site gets one field `__yo_scoped_<id>`, outside the await slot's union, because the child runs while the parent awaits. `__yo_scoped_slot_place` writes the extent and the owner prefix in front of the cell, `<cell>_init` builds it there, and `__YO_RC_TAG` sends its last release to `__yo_scoped_slot_vtable`, whose free empties the slot (count 0, poisoned) and frees nothing. The parent's `_frame_release` checks each slot is empty (`__yo_scoped_slot_release`). The join ends in `__yo_scoped_join_release`, which runs the dispose directly. An embedded child that is aborted with a resume still owed reads -4 until that resume releases it (the abort hook's `__yo_task_in_frame_slot` branch), so a join or a walk never resumes while the child's bytes are live. Any other operand (an erased future, an `IoFuture`) starts as its own block; a recursive instance is E0936 (the await graph records `io.spawn_scoped` as an edge, `AwaitGraphSite.scoped`), so a frame that would contain itself here is a `codegen_fatal`. The evaluator never schedules a drop of a value that holds one (the AFA-4c ruling's rule 4, D3): only the abort walk drops one. `ScopedJoinHandle.join` (`std/async`) ends in `__yo_scoped_join_handle_await(h)`, printed like `handle.await()`.

**`handle.await()`** (`src/codegen/yir/starts.yo`; the wait takes no `io`, USER_DEFINED_IO_EXECUTORS §16.4 X2) reads the handle's `__future`, casts it to an inline struct of `__YO_FUTURE_PREFIX` + `result`, and, when the task is not terminal (`state` not -1 and not -2), reads the task's own `Io` out of its root frame with `__yo_task_io(fut, &io, sizeof(io))` (the slot at `vt->io_offset` that `__yo_future_set_io` wrote) and calls that `Io`'s `run_until`, or `__yo_io_run_until` for an operation cell, which has no slot; a terminal task calls no entry. On completion it moves the result out as `Option(T).Some` and marks the future `-3` (result taken); on abort (`JoinHandle.abort()`, state -2) it yields `.None`. It consumes the handle: it releases the handle's reference (`__yo_join_handle_release_raw`), and the evaluator marks the handle moved, so no scope-end `Drop` follows. For `Option(unit)` the `.Some` variant has no data field, only the tag. `__yo_task_io` is emitted only in a program with such a wait (`uses_task_io`, `emit_task_io_reader`), so a program without one emits the C it did before.

### The future prefix

Every future (async-block state machine, sync-closure future, the generic Future interface, the raw I/O future `__yo_io_future_t`) starts with the `__YO_FUTURE_PREFIX` macro (`src/codegen/types/generation.yo`):

```c
__yo_ref_header_t header; int state; const __yo_future_vtable_t* vt; void (*continuation_fn)(void*); void* continuation_sm;
```

`result` comes AFTER the prefix (its size varies). `__yo_future_header_t` is the prefix alone and is all the type-erased runtime reads (JoinHandle helpers, waiter list, abort). `__yo_io_future_t` spells the prefix with `_Atomic` fields, with `_Static_assert`s pinning its offsets. Emit a new future struct with the macro; never re-spell the fields or put anything ahead of them.

The protocol on the prefix lives in `src/codegen/async/runtime-core.yo`:

- **Waiters.** `continuation_fn`/`continuation_sm` is one inline waiter slot. Register with `__yo_future_add_waiter(fut, fn, sm)`, never by storing into the slot; a second waiter turns the slot into a list (`__yo_waiters_dispatch`). Complete or wake with `__yo_future_wake_waiters(fut)` (registration order).
- **Abort.** `__yo_future_abort(fut)` marks a non-terminal future -2 and calls `fut->vt->cancel_pending(fut, prev_state)` (a future with no vtable just wakes its waiters). Each async block emits that hook beside its resume function (`generate_async_block_cancel_pending_function_inline`): it aborts its root frame (`<cell>_frame_abort`, switching on the frame's `__yo_fs`: an I/O await cancels the operation through `__yo_async_io_cancel` → the backend's `cancel_fn`; a child-future await aborts the child, structured cancellation; an embedded child frame is aborted through its own `_frame_abort`), walks the frames, then wakes the waiters. A park's hook is `__yo_park_cancel`, so a cancelled park reads `is_woken() == false`, and `Mutex`/`Channel` pass the wake to the next waiter.
- **Wake.** `__yo_async_wake(fn, sm)` hands the first wake made while a task runs to a same-step LIFO slot that `__yo_async_run_task` drains (capped at 64) instead of the run queue. An await that finds its future already complete continues inline, within the inline budget (1024).

## The native `Io` (`plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md` §2, §3)

Codegen reads the prelude `Io` once per compile (`std_io_type`, `CodeGenContext.io_type`); it must be `{ ctx : ?*void, vtable : *IoVTable }`, or the same with the labels `_ctx` and `_vtable` (`handle_word_label`), and any other shape is an internal compiler error (`_std_io_vtable`, `src/codegen/functions/generation.yo`):

- `__yo_io_native()` returns `{ ctx = __yo_async_loop_self_ptr(), vtable = &__yo_io_native_vtable }`. `io.spawn`, a sync-context `io.await` and `JoinHandle.await` call the receiver's table entry `spawn` / `run_until` after the compiler-owned `Io` injection; there is no inline fallback, and a lowering with no prelude-`Io` receiver is an internal compiler error. Inside a task `io.await` stays inline. A program whose types include `Io` always links the async runtime (`io_native_needs_reactor`).
- Every entry point hands its `io : Io` parameter `__yo_io_native()`, called on the thread that runs the body: the main wrapper (`_main_call_args`) and the `Thread`/pool spawn wrappers (`_closure_runtime_arg_zeroinits`), both through `entry_param_c_value`. Other runtime parameters stay `(T){0}`.
- `__yo_io_native_vtable` is BUILT from the prelude's `IoVTable`: one `__yo_io_vt_<label>` wrapper per field, typed by the field's Yo signature, passing everything after `ctx` to the entry `native_io_entry_c_name` (`src/codegen/async/runtime-core.yo`) maps the label to. Filled by label, so the prelude alone decides fields and order. An unmapped label is an internal compiler error; every mapped entry must exist on every backend (`tests/internal/io-native-runtime.test.yo`). Under chunked emission the table is `extern` in the shared header, defined in chunk 0.
- The executor entries (`__yo_io_spawn_task`, `__yo_io_run_until`, `__yo_io_now_ns`, reached through the table) are emitted after the backend (`generate_async_runtime_io_entries`). std reaches every operation through `io.raw_vtable().*.<label>(io.raw_ctx(), op, …)` in `std/sys` only, with the `op` its body places (`__yo_io_op_new()`). Every operation exists only in the in-place shape, `__yo_async_<label>_op(op, …)`, on every backend: there is no `__yo_async_<label>_start` cell entry and no completed-future constructor (AFA-8 Generation C for `sleep`, `park` and `yield_now`, AFA-9 Generation C for the backend's), so a field of the cell shape maps to no entry and is an internal compiler error. The only cells left are `__yo_io_op_new()` outside an `io.async` body and the wait on several tasks (`__yo_join_wait_new`), both `__yo_io_cell_new()`. The §3 ABI comment block above `__YO_FUTURE_PREFIX` changes only together with §3 and the async suite.
- `impl(Io, async : __yo_io_async, …)` binds the builtins as methods that take **no receiver**: the property access types the callee as the builtin's own function type (`_io_builtin_method_type`, `src/evaluator/exprs/property-access.yo`) and the call skips method dispatch (`_io_builtin_method_marker`, `src/evaluator/calls/function.yo`); the receiver only names the `Io` the lowering goes through. The prelude's `Io` is an opaque handle in safe code, like `Allocator` (`parameter_type_contains_raw_ptr`).

## Extern functions and `#include` emission

- The header for a `c_include`d symbol comes from extern-function REGISTRATION during codegen collection, not module evaluation: `FuncMeta` has no `c_include` field; the header lives in an evaluator side table keyed by extern symbol name (`src/evaluator/exprs/c-include.yo`, `get_c_include_for_extern`), looked up by `_register_extern_fn_callee` (`src/codegen/functions/collection.yo`).
- **A `c_include`/extern callee's expr-info VALUE is `Some(UnknownVal)`, not `None`.** Collection logic that dispatches on the callee value treats "present but not a FuncVal" like "no value".
- **A renamed extern-C GLOBAL keeps its C symbol through an ALIAS registry.** `{ stdout : out } :: c_include(...)` records `out → stdout` (`register_extern_c_global_alias`, `src/expr-info.yo`, called from the destructurer when the RHS is a `c_include` module, `is_extern_c_module_id`); `get_variable_name_for_codegen_at` emits `extern_c_global_c_name(name)` and `_register_extern_global_header` looks the header up by it. A module-qualified read (`c.stdout`) has no variable: the property atom is matched by name + declared type (`is_accessing_property`) in `property-access.yo` (raw C name, no reserved-word prefix) and in the header registration.
- **A `c_include` pointer parameter must match the header's type**; the C compile enforces `-Werror=incompatible-pointer-types` at every optimization level. Yo emits no prototype for a `c_include` function; the mismatch is E0638 at the declaration. Spell a pointer-to-C-struct parameter `*void` (C converts implicitly; the `_localtime64_s` idiom in `std/libc/windows.yo`) or `*Opaque` with `Opaque : c_type("struct name")` (docs/en-US/FFI.md), never a pointer to the buffer's element type.
- **Every C file starts with `#pragma GCC optimize ("no-tree-pta")`, for a gcc with a known fault: before 14.4, 15 and 16** (`NO_POINTS_TO_ANALYSIS_IN_GCC`, `src/codegen/constants.yo`; `C_CODEGEN.gcc-points-to`). gcc's points-to analysis makes wrong code of valid C: before 14.4 and 15.2 it loses the pointer field of a struct copied out of a larger one (PR 120358), which deleted the increment of a cloned `Option(Id)`'s count at plain `-O2`, and 15 and 16 have PR 128198. It stands before the first `#include`, in each unit too, so it also covers a published `yo.c` that somebody compiles by hand. `warn_of_gcc_fault` (`src/gcc-fault.yo`) says so once per command. The condition in the C and `gcc_is_affected` name the same versions: change both, and only after some hundred random programs that clone nested values are right with the version that is let out.
- **The C compiler checks every used `c_include` declaration against its header (E0638, VERDICTS-121 Q4).** `emit_ffi_header_checkers` (`src/codegen/functions/ffi-checkers.yo`) emits one never-called `static inline void __yo_ffi_chk_<i>_<name>` line per entry of `context.ffi_checks`: a function called (`Call`) or used as a value (`Value`, spelled `(f)(…)`), a global, a field of an adopted struct. The entries are recorded in the collection pass: `_check_ffi_callee` and `_register_extern_global_header` (`src/codegen/functions/collection.yo`), `_add_ffi_field_checks` (`src/codegen/types/collection.yo`). The declaration's token comes from the evaluator's `FfiDecl` table (`src/evaluator/exprs/c-include.yo`).
  - The block is inside a `#pragma GCC diagnostic` push/pop that makes `-Wconversion`, `-Wsign-conversion`, `-Wfloat-conversion`, `-Woverflow` (gcc: a constant that does not fit), `-Wint-conversion` and `-Wincompatible-pointer-types` errors, and each checker is ONE line under a `#line` naming its Yo declaration, with or without `--line-directives`. The block is the last C emitted, because on Windows the async runtime includes some headers (`<direct.h>`) and defines names they lack (`O_CLOEXEC`). In chunk mode it is in chunk 0, whose functions follow it, so a restore directive ends it.
  - Checker `i`'s E0638 is element `i` of `get_ffi_check_errors()`, which `CcPlan.ffi_checks` carries to the process that runs the C compiler. `_run_c_compiler` (`src/cli.yo`) captures the compiler's stderr; `_ffi_check_failures` finds the checker's name in clang's excerpt or gcc's `In function` line. So keep a checker on one line and keep its name's shape.
  - `FfiCheckForm.Address` asks whether a lent field has an address at all (E0968, a bit-field): only the header says which integers of an adopted struct are bit-fields. It asks of a `bool` field whether it is a `_Bool` there, for the address of an `int` is none of a `bool`. The YIR printer records it where it takes the address (`CNames.takes_address`), and the YIR builder lends a copy where no reference is kept (`_addressed`, `src/evaluator/yir-build/calls.yo`).
  - `YO_DEBUG_FFI_CHECK=all` checks every declaration of every loaded module (`register_all_ffi_decls`): emit per `--target` with `--backend c --emit-c-to f.c --skip-c-compiler` and run `cc -fsyntax-only -ferror-limit=0` to check a binding against a platform's headers. Run it over `std/libc` when a signature there changes.
  - **The value of a header's object, macro or field is `((T)(NAME))`**, `T` the C type of its Yo type (`place_value`, `src/codegen/yir/places.yo`; a record is `(NAME)`, for C casts none): C computes with the name at the header's own type, and a macro is text. `CPlace.foreign` says that a place is one; writes and addresses take `CPlace.code` bare. The LLVM printer reads a `bool` over an integer with `_truth_at` (`src/codegen/llvm/places.yo`).
  - **The compiler has no size of an adopted type** (`get_size_of_type` and `get_alignment_of_type` are `.None`, as for a C `int`): `size_of` of it, or of a type that holds one, is a `ConstKind.SizeOf`, which C prints as `sizeof` and the LLVM printer takes from the probe. Do not add a fold of the Yo fields. A variant of an adopted enum is its number, `((Heat)1)`.
  - A name of `Name : Type` lowers to the bare `Name`: a C struct without a typedef needs `c_type("struct name")`.
- **Missing-header failures are MASKED for common headers:** `emit_c_includes` (`src/codegen/c/collection.yo`) always adds `<unistd.h>`/`<sys/stat.h>`/`<sys/random.h>` (POSIX) or `<bcrypt.h>`/`<io.h>`/`<sys/stat.h>` plus `<windows.h>` (Windows), and the sys-runtime templates carry their own includes. Test a new `c_include` binding with a header outside those sets by compiling a user all the way through the C compiler, not `--skip-c-compiler`.
- Platform-unique headers (e.g. `<mach-o/dyld.h>`) go into the target-filter sets in `src/codegen/c/collection.yo` (posix-only / windows-only / macos-only): an include can leak from a comptime-eliminated platform branch, which the collection walk still sees.
