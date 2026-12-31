# Task

Write six functions in Yo. Each returns something a `for` loop can consume, and each must be LAZY in
design (produce items one at a time; do not build the whole result in a list first).

1. `flatten(rows : &ArrayList(ArrayList(i32)))`: every element of every row, row by row.
2. `runs(xs : &ArrayList(i32))`: one `Run(value, count)` for each maximal run of equal adjacent values
   (`7 7 7 2 9 9 7` gives `(7,3) (2,1) (9,2) (7,1)`); nothing for an empty list.
3. `chunks(xs : &ArrayList(i32), n : usize)`: the elements in consecutive lists of `n` (an
   `ArrayList(i32)` each), the last one shorter if the length is not a multiple of `n`; nothing for an
   empty list. `n` is at least 1.
4. `words(text : String)`: the words of `text` in order, each a new `String`. Spaces (byte 32) separate
   words; leading, trailing and repeated spaces make no empty words. The function takes `text` by value
   (the result owns it).
5. `merge(generic(A : Type, B : Type), a : A, b : B, where(A <: Iterator(Item := i32)), where(B <: Iterator(Item := i32)))`:
   `a` and `b` each yield `i32`s in ascending order; the result yields every element of both, in
   ascending order (on a tie, `a`'s element first). Step `a` and `b` with `next`.
6. `ramps()`: the numbers 1; 1 2; 1 2 3; 1 2 3 4; ... (for k = 1, 2, 3, ... the numbers 1 to k), as
   `i32`, without end.

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");

Run :: struct(value : i32, count : i32);

// ---- your code ----
```

and a harness is appended after your code. It calls your functions like this, so their results must
work in these positions:

```yo ignore
for(flatten(&rows), v => { ... });          // v : i32
for(runs(&xs), run => { ... run.value ... run.count ... });
for(chunks(&xs, usize(3)), c => { ... c.len() ... c(usize(0)) ... });   // c : ArrayList(i32)
for(words(`  the quick  brown fox `), w => { ... w.len() ... w.as_str() ... });   // w : String
for(merge(xs.into_iter(), ys.into_iter()), v => { ... });                  // v : i32
for(ramps().take(usize(12)), v => { ... });                               // v : i32
mut(it) := ramps(); it.next();
```

Rules of this exercise:

- Write ONLY the head and your code to the output file (no `main`; the harness has it).
- Do not run `yo check`, `yo compile`, `yo test`, `yo fmt` or any other command on your file, and do
  not read any file on disk. The only commands you may run are `yo context` (the language guide; read
  it first, Yo is not like any language you know) and `yo context <query>` lookups (for example
  `yo context array_list`).
- Safe-mode Yo rejects `.unwrap()`; use `match`.
- When done, reply with one line: the path you wrote.
