# How your file is judged

1. `yo check` accepts the file.
2. A hidden test calls your function, also with the smallest and the largest arguments that its `requires` clauses allow, and compares what it returns with what the
   task says.

Every contract clause and every automatic check (an index, an overflow, a division) runs and stops the program when it fails. Nothing has to be proved.
