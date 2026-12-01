# Task

Write four functions in Yo. Each returns something a `for` loop can consume, and each must be LAZY in
design (produce items one at a time; do not build the whole result in a list first).

1. `flatten(rows : &ArrayList(ArrayList(i32)))`: every element of every row, row by row.
2. `runs(xs : &ArrayList(i32))`: one `Run(value, count)` for each maximal run of equal adjacent values
   (`7 7 7 2 9 9 7` gives `(7,3) (2,1) (9,2) (7,1)`); nothing for an empty list.
3. `in_order(t : &Tree, root : i32)`: the values of a binary tree in in-order (left, node, right).
   The tree is index-linked: `t.nodes(usize(i))` is node `i`, and `left` / `right` are a node index
   or `-1` for none. `root` is `-1` for an empty tree.
4. `chunks(xs : &ArrayList(i32), n : usize)`: the elements in consecutive lists of `n` (an
   `ArrayList(i32)` each), the last one shorter if the length is not a multiple of `n`; nothing for an
   empty list. `n` is at least 1.

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

Run :: struct(value : i32, count : i32);
TreeNode :: struct(value : i32, left : i32, right : i32);
Tree :: struct(nodes : ArrayList(TreeNode));

// ---- your code ----
```

and a harness is appended after your code. It calls your functions like this, so their results must
work in these positions:

```yo ignore
for(flatten(&rows), v => { ... });          // v : i32
for(runs(&xs), run => { ... run.value ... run.count ... });
for(in_order(&t, root), v => { ... });      // v : i32
for(chunks(&xs, usize(3)), c => { ... c.len() ... c(usize(0)) ... });   // c : ArrayList(i32)
```

Rules of this exercise:

- Write ONLY the head and your code to the output file (no `main`; the harness has it).
- You get ONE attempt. Do not run `yo check`, `yo compile`, `yo test`, `yo fmt` or any other command on
  your file, and do not read any file on disk. The only commands you may run are `yo context` (the
  language guide; read it first, Yo is not like any language you know) and `yo context <query>` lookups
  (for example `yo context array_list`).
- Safe-mode Yo rejects `.unwrap()`; use `match`.
- When done, reply with one line: the path you wrote.
