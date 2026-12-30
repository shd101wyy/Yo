# How your file is judged

1. `yo check` accepts the file.
2. A hidden test calls your function, also with the smallest and the largest arguments that its `requires` clauses allow, and compares what it returns with what the
   task says.
3. **The compiler proves every check.** `yo check --report` has to print `proved` (or `nothing to prove`) for each line: each `ensures` and `invariant`, each `requires` of
   a function that is called, each index, overflow, division, shift and narrowing cast. The one exception is the line of a function's own `requires`, which always
   says `runs`. A check that is true and not proved counts as a failure: write the code or the clauses so that the compiler finds the proof. The chapter "What is
   proved" of the manual above says what helps it.

Every check also runs, and stops the program when it fails.
