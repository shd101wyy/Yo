# How your file is judged

1. `yo check` accepts the file.
2. A hidden test calls your function, also with the smallest and the largest arguments that its `requires` clauses allow, and compares what it returns with what the
   task says.
3. **The compiler proves every check.** `yo check --report` has to print `proved` (or `nothing to prove`) for each line: each `ensures` and `invariant`, each `requires` of
   a function that is called, each index, overflow, division, shift and narrowing cast. The one exception is the line of a function's own `requires`, which always
   says `runs`. A check that is true and not proved counts as a failure: write the code or the clauses so that the compiler finds the proof. The chapter "What is
   proved" of the manual above says what helps it.

Every check also runs, and stops the program when it fails.

## What the prover knows

Write the plain program first, and add a clause only for what is missing below. These need no help:

- `+`, `-` and comparisons of integers of every width, conversions between the widths, and a product with a constant;
- `/` and `%`: that `(t / u32(60)) * u32(60) + (t % u32(60))` is `t`, that `i % n` is below `n`, that `a / n` is at most `a`;
- the condition of each `if`, `cond`, `match` and `while` on the way to a check, with its `&&` and `||`, and what an early `return` leaves out;
- the length of a list that nobody writes to; that an index from `for(xs.indices(), i => …)` is in bounds; that a counter which goes up by 1 while it is below a bound never
  passes that bound.

These need a clause of yours, or another way to write it:

- a value that a loop builds up (a sum, the best so far) needs an `invariant` that says how large it can be after each turn, such as `sum <= (u32(i) * u32(255))`;
- a function that calls a helper with a contract knows only what the helper's `ensures` says;
- the product of two variables, and a list after `push` or after a write to an element, are not understood.
