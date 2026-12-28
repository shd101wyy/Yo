# Bodies that do not suspend and that `YO_EMIT_VIA=auto` leaves to the old emitter

**Severity:** S3: the program is right, because the old emitter writes these functions; the fallback cannot be deleted before they are gone.

`plans/backlog/LOWERED_IR.md` §14.4, step 2, wants "the body suspends" to be the only reason left in `./src`, `./std` and the tests. The CI leg that enforces it (branch `v0296/yir-print-ci`) moves to v0.2.97 and waits for this list.

## What is left

Counted over the 504 files of the language and std tests, each by itself, with `YO_EMIT_REPORT=1 YO_EMIT_VIA=auto` on Linux, with the compiler of `8b9c83daf4` (on `try/batch8`): 105,223 of 108,944 functions are printed, 148 more have no lowered form at all, and 37 are left for a reason that is not a suspension. They are the open kinds below. 29 of the 37 are "abstract trial".

The PR that files this fixes these kinds, which the count before it had (`f731d45978`):

- a function that no body names: the instance of a generic body's own trial, a literal inside `comptime_expect_error`. The report has a line of its own for these;
- two instances of a literal written with its type in a generic body ("two instances share the root", `tests/async/io-async-operand.test.yo`);
- a function whose body is `unsafe(e)` and that is evaluated twice (`Arc.from_raw`, `tests/arc.test.yo`);
- the identity over a generator ("mistyped body", `Iterator.into_iter`);
- `n :: size_of(int)`, a size only the C compiler knows (`tests/allocator.test.yo`);
- a call through a variadic C function value (`tests/c-function-value.test.yo`);
- `const_val(0o17)`, an untyped literal (`tests/asm-operands.test.yo`);
- `u32(i32(-1))`, a constant that was not cut to its type (`tests/type-soundness.test.yo`).

Open:

1. `(a : str) = s.slice(1, 3)` with `s :: "abc"`: the lowering gives a `&str` to a slot of type `str`, and rule V4 refuses the body (`tests/s2-triage.test.yo`, "a comptime_str method result binds as str").
2. `check_bounded(i32(50), i32(0), i32(100))`: "nothing binds `ctfe_result_1` of `check_bounded` at this call", so the body is refused (`tests/spec/refine-types.test.yo`, "Bounded(T, lo, hi) gates both ends at runtime").
3. A constant `1` of type `comptime_int` in `tests/rc-cell.test.yo`: the lowering did not give it the type of its slot.

4. A C function given to a `comptime(f)` parameter: the instance is counted as an abstract trial (`_apply_known`, `tests/c-function-value.test.yo`).
5. `size_would_overflow` at a struct with an extern C field: an abstract trial too (`_HoldsExtern`, `tests/allocator.test.yo`).
6. `__yo_box_cell` at a closure's type in some instances (`std/prelude.yo`; `tests/arc.test.yo`, `tests/closure-param-forwarding.test.yo`): an abstract trial.
7. `_make_counter`, whose result is an alias of `Impl(Fn(...))` (`tests/closure.test.yo`): "unresolved Impl".
8. A write through `addr_of` of a constant (`unsafe(addr_of(_METHOD).* = i32(8))`): "not judged" (`tests/constant-address-store.test.yo`). `doubled` of a struct made by a compile-time function is "not judged" too (`tests/comptime.test.yo`, `_ct_doubler`).
9. A place reached through a cast to an owner, `unsafe(unsafe.cast(&ud, W)).*` and `Rc.clone(&unsafe(unsafe.cast(&ud, W)))`: "unlowered: (call)" (`tests/unsafe-cast-rc-borrow.test.yo`).
10. `(&v.*.*, usize(6))` with `v : &ArrayList(i32)`: "unlowered: `.`" (`tests/unsized-places.test.yo`).

A body refused by the lowering prints its rule only without the knob: `YO_YIR=survey <binary> test <file>` writes `[yir] fault <rule>: …`.

## Expected

Each of them lowers, `YO_EMIT_VIA=yir` compiles these files, and the CI leg passes with no reason but `suspend`.
