# Task

Write nine functions in Yo. Each returns something a `for` loop can consume, and each must be LAZY in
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
7. `in_order(t : &Tree, root : i32)`: the values of a binary tree in in-order (left, node, right).
   The tree is index-linked: `t.nodes(usize(i))` is node `i`, and `left` / `right` are a node index
   or `-1` for none. `root` is `-1` for an empty tree.
8. `tokens(src : &String)`: the tokens of `src`, each a `Result(Token, LexError)`, left to right.
   Spaces (byte 32) separate tokens and are skipped. A digit (`0` to `9`) starts a number: call
   `read_number(src, i)` (in the head) at its first digit; `.Ok(l)` gives `.Num(l.value)` and the
   index `l.end` just past it, and its `.Err(e)` is the last item (the sequence ends after it). A
   lowercase letter (`a` to `z`) starts an identifier, the longest run of lowercase letters, as
   `.Ident(name)` (a new `String`). Each of `+ - * / ( )` is `.Sym(c)` with its byte. Any other byte
   is `.Err(LexError(at : i))` with its index, also the last item. Nothing for an empty string.
9. `flatten_strs(rows : &ArrayList(ArrayList(String)))`: every string of every row, row by row, each
   as a `&String` that borrows from `rows` (no copies).

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");

Run :: struct(value : i32, count : i32);
TreeNode :: struct(value : i32, left : i32, right : i32);
Tree :: struct(nodes : ArrayList(TreeNode));
Token :: enum(Num(value : i64), Ident(name : String), Sym(c : u8));
LexError :: struct(at : usize);
Lexed :: struct(value : i64, end : usize);

// The number whose digits start at `start` (a digit): its value and the index just past
// it. `.Err(LexError(at : start))` when a letter follows the digits (`7b`) or the value
// passes 1000000.
read_number :: (fn(src : &String, start : usize) -> Result(Lexed, LexError))({
  bytes := src.as_str().as_bytes();
  mut(i) := start;
  mut(v) := i64(0);
  while((i < bytes.len()) && ((bytes(i) >= u8(48)) && (bytes(i) <= u8(57))), {
    v = ((v * i64(10)) + i64(bytes(i) - u8(48)));
    i = (i + usize(1));
  });
  cond(
    ((i < bytes.len()) && ((bytes(i) >= u8(97)) && (bytes(i) <= u8(122)))) => .Err(LexError(at : start)),
    (v > i64(1000000)) => .Err(LexError(at : start)),
    true => .Ok(Lexed(value : v, end : i))
  )
});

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
for(in_order(&t, root), v => { ... });                                    // v : i32
for(tokens(&src), r => { match(r, .Ok(.Num(v)) => ..., .Ok(.Ident(name)) => ..., .Ok(.Sym(c)) => ..., .Err(e) => ... e.at ...) });
for(flatten_strs(&rows), s => { ... takes_a_ref_string(s) ... s.as_str() ... });   // s : &String
```

Rules of this exercise:

- Write ONLY the head and your code to the output file (no `main`; the harness has it).
- Do not run `yo check`, `yo compile`, `yo test`, `yo fmt` or any other command on your file, and do
  not read any file on disk. The only commands you may run are `yo context` (the language guide; read
  it first, Yo is not like any language you know) and `yo context <query>` lookups (for example
  `yo context array_list`).
- Safe-mode Yo rejects `.unwrap()`; use `match`.
- When done, reply with one line: the path you wrote.
