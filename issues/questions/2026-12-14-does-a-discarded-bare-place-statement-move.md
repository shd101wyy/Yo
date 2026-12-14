# Does a discarded bare place statement (`t;`, `h;`) move its value?

**Kind:** design question — an open decision, not a defect. Filed 2026-12-14 from the second reader's review of
lane `v0289/armref` (the discarded-statement move of
`issues/fixed/2026-12-14-a-mut-reference-binding-yielded-by-an-arm-is-not-moved.md`).

## The question

A statement whose value is discarded moves what it yields when it is a block, `cond` or `match`, and moves
nothing when it is the bare binding itself:

| Statement                         | Owned move-only `t` (`Tok` implements `Drop`) | `&mut` binding `h` |
| --------------------------------- | --------------------------------------------- | ------------------ |
| `t;` / `h;` (also `(t);`, `(h);`) | nothing moves; `use(t)` after is accepted      | nothing moves      |
| `{ t };` / `{ h };`               | `t` moves; `use(t)` after is E0901             | `h` moves (E0901)  |
| `cond(c => t, true => mk());`     | `t` moves (E0901 after)                        | `h` moves (E0901)  |

```yo ignore
t := Tok(n : i32(0));
t;          // nothing happens
use_tok(t); // accepted
{ t };      // `t` moves into the block's result, which is dropped
use_tok(t); // E0901
```

So `t;` and `{ t };` differ, although both discard the same value. The `&mut` rows follow the owned rows (the
ruling applied on `v0289/armref`, 2026-12-14): a leaf a discarded block, `cond` or `match` yields moves, as an
owned move-only leaf does; a bare `m;` moves nothing, as `t;`.

Rust has one rule: an expression statement evaluates its expression and drops the value, so `t;` moves `t` and
drops it (a later use is E0382), and `m;` on `m : &mut T` moves the reference.

## Options

1. **Keep today's split.** A bare place statement is a no-op; any composite statement moves its leaves. Simple to
   state, but `t;` vs `{ t };` is a distinction no reader expects.
2. **A discarded bare place statement moves and drops, for every move-only type** (Rust's rule). `t;` runs `t`'s
   `Drop` there; `h;` ends `h`. A later use is E0901.
3. **No discarded statement moves.** `{ t };` would keep `t`; this contradicts the block's own result transfer
   and needs a special case in every chain form.

## Recommendation

Option 2, in v0.2.90: a discarded bare place statement is a move (and a drop) for every move-only type, as in
Rust, so `t;` and `{ t };` agree. Land it with a `plans/DECISIONS.tsv` row, the rule in
`docs/en-US/OWNERSHIP_AND_BORROWING.md` and `docs/zh-CN/OWNERSHIP_AND_BORROWING.md`, and flip
`tests/origins/reference-read-rule.test.yo`'s `_rr_bare_stmt_keeps` and `_rr_bare_owned_keeps` to E0901 rows.
