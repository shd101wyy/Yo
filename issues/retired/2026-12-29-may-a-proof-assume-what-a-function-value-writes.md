# May a proof assume what a function value writes?

**Kind:** design question. **Decided 2026-12-30: option 1, the prover assumes nothing about a function value** (coordinator, on the
recommendation below; the maintainer may overturn). Registry: `PROOF_KERNEL.function-values`.

## The question

The body behind a call through a function value (a function pointer, a closure, a `Dyn` method) is not at hand. So Yo's prover takes such a call for a
write through a raw pointer: after it, nothing is known of what references point at, of owned memory, or of any local that was ever lent
(PROOF_KERNEL §11.3, "Raw pointers", rule 4). The function type says what the call may write if the code behind it is safe. May the prover believe the type?

The rule would be: *a call through a function value writes what its arguments lend, what the captures of a closure lend, cells and globals, and nothing
else.* It would drop rule 4 for these calls alone.

## What is known

The question and the numbers are as they were asked. Measured on std's report of 2026-12-29 (4,462 checks for which a proof is looked for, 2,513 proved, 1,949 not; compiler of the branch `v0297/ky-unsafe`).

- **At most 16 more checks would be proved.** 463 unproved checks have such a call on their path, but 447 of them also have something else that this
  rule says nothing of (`malloc`, a body that is too long, a raw pointer in a callee). No check has it as the only thing the prover does not know; 16
  have only a loop, a global or a join beside it. This is a bound from the report. The rule was not built.
- 15 of the 16 are three sums in `MemoryPool._add_chunk` (`std/heap/pool.yo:221` and `:225`), once for each of five types. The last is in
  `std/crypto/random.yo:170`.
- **The rule is false for the calls that these 15 make.** They call an allocator through its function table. There are two such tables, both in
  `std/allocator.yo` (lines 248 and 273), and every allocator in `std/heap` is reached through the second. Their functions write the allocator's own state through a
  raw pointer: bump, arena, pool and TLSF allocators, the counters of the debug allocator. A pool that takes its chunks from another pool writes, in that call,
  memory that the type of the call does not mention.
- 46 of the 90 checks whose *first* unknown is such a call are one line, the `ensures` of `ArrayList.new`. It needs a contract on
  `ArrayList._placed`, and no assumption.
- Nothing finds a break. The code behind the value is known when the program runs and not where the call is proved, `unsafe(...)` marks a place and not what it
  may write, and a program that breaks the rule runs correctly until a check that was proved with it is erased.

Not done: a full list of the function values in `std/` and `src/` whose code writes through a raw pointer. A text search cannot tell a closure from a `match`
arm; the compiler could list them from the lowered bodies.

## Options

1. **No.** The rule stays as it is. A check behind such a call is proved when the callee's contract or the caller's own code says enough.
2. **Yes, as a promise** that whoever writes `unsafe(...)` in a function that becomes a value has to keep. std's allocators break it today.
3. **No assumption, more bodies.** Where the value is a closure literal that the caller's own instance names, its body is known, and the call can be walked
   like a direct one. This assumes nothing. How many checks it would win is not measured.

## Recommendation

**1**, and 3 as a later step if a measurement on user programs shows that it wins something. Sixteen checks are no reason to trust what nothing enforces, and
option 2 is false in std on the day it is adopted.
