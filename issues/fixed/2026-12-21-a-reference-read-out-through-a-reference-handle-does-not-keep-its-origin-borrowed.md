# A reference read out through a reference handle does not keep its origin borrowed

**Severity:** S1 — `yo check` accepts a write to a place while a reference into it is still live. The reference was copied out of a field (or a cell) reached through another reference: once the handle's last use has passed, nothing keeps the origin's place frozen. With an arena whose `reset` frees or reuses its slots, or a `String` field in place of the `i32`, the later read is a use-after-free.

**Found:** 2026-12-21, by lane `v91-k1`, through K1's cycle-gate guard `k1-cycle-reset-live` (now `tests/origins/unsound/k1-cycle-reset-live.yo`, first parked as a repro): `arena.reset()` while `nb := a.link.get().unwrap()` is read afterwards was accepted. The field form reproduces on develop, with the v0.2.90 seed and without cells or K1.

## Reproducer

The field form (seed v0.2.90 and K1's stage 1 both exit 0):

```yo
pragma(Pragma.AllowUnsafe);
_N :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(v : i32, link : Option(&(i32, p))));
_Ar :: struct(n : i32, m : i32);
impl(
  _Ar,
  node : (fn(self : &Self) -> _N(self))(_N(self)(v : i32(1), link : Option(&(i32, self)).Some(&self.m))),
  reset : (fn(self : &mut Self) -> unit)({
    self.m = i32(0);
  })
);
main :: (fn() -> unit)({
  mut(arena) := _Ar(n : i32(1), m : i32(2));
  n := arena.node();
  a := &n;
  o := a.link;
  arena.reset();
  _ := o.is_some();
});
export(main);
```

`o` holds `&arena.m` (origin `arena`), and `arena.reset()` writes `arena.m` while `o` is live. Expected: E0911 ("`o` borrows `arena` … and is still live").

The cell form (K1): `o := a.link.get()` with `a : &(Node(arena), arena)` and `link : Cell(Option(&(Node(arena), arena)))`, then `arena.reset()`, then a read of `o`. It is also accepted.

The `std/heap/bump` `Arena` form (lane `v91-arena-std`, parked under G1 of `FABLE-PREEXISTING-S1-CUT-RULING-2026-12-21` §3): `b := arena.alloc(_Link(val : i64(2), next : .Some(&a.*)))`, enough further allocations to need a second chunk, `o := b.next`, `arena.reset()`, then a read of `o`. It is accepted, and the read is a heap-use-after-free under ASan, since `reset` returned the chunk `a` lives in. It was first parked as a repro and is now `tests/origins/unsound/h1-arena-reset-live-read-out.yo`; `std/heap/bump.yo`'s module doc, its `reset` doc and the Known gaps of `docs/*/EXPLICIT_ALLOCATORS.md` stated the gap until the fix.

What is rejected, correctly:
- The same read through a `&self` method that spells the origin in its result (`get_link : (fn(self : &Self) -> Option(&(Node(p), p)))`).
- A read out of a LOCAL cell (`c := Cell(Option(&(i32, x))).new(...)`, `r := c.get().unwrap()`, then `x = 2`).
- An `Option` built from the handle itself (`b := Option(&(i32, arena)).Some(a)`).

## Root cause

Traced on 2026-12-21 (lane `v91-fix-k1-origins`). The handle is not the cause: the direct read `o := n.link` and an elided holder's `o := h.r` (`h := H(r : &x)`) are accepted too, without the pragma, on K1's stage 1 and the v0.2.90 seed. Two defects in `src/evaluator/utils.yo` combine:

1. **A field read gets no look-ahead.** `local_borrow_may_bind_projection_stmt` arms the look-ahead only for a `:=` whose right-hand side is an atom or a non-infix call. A field read (`h.r`, `a.link`, `a.*`) is an infix `.`, so `bind` registers `o`'s roots with the statement-local range (`last_use` is the binding itself): `o` freezes nothing past its own statement, whatever its roots. (`YO_DEBUG_N2B`: `bind o: roots=[x(imm)]`, then `registered; range last_use=<decl>`.)
2. **A field's spelled origin is resolved in the wrong scope.** R-FIELD (`_origin_field_into`) reads the field type's origin names and resolves them in the reader's environment. A field type keeps its constructor's origin parameter (`link : Option(&(i32, p))`), which the receiver's instance binds (`n : _N(arena)` binds `p` to `arena`). Resolved as written, `p` names nothing in `main`, so `origin_of(n.link)` and `origin_of(a.link.get())` are empty (renaming the local to `p` makes the root appear). The cell form is a call, so it is armed; this half alone accepts it.

The method form is rejected because its result type spells the origin in the method's signature, which the call substitutes.

## Fix

Lane `v91-fix-k1-origins`, branch `v0291/fix-handle-origin` (`src/evaluator/utils.yo`):

1. `local_borrow_may_bind_projection_stmt` arms the look-ahead for a `:=` whose right-hand side is a field read (an infix `.`): `o := h.r`, `o := a.link`, `o := a.*` hold their roots to their own last use.
2. R-FIELD (`_origin_field_into`) reads a field type's spelled origin names through the receiver, by the receiver's shape:
   - a place chain rooted at a parameter of the body (`self._str`, `a.*.link` with `a` a parameter) holds what the parameter holds (`_origin_held_into`: its registered entries, never its own place). Its type's names are the caller's: in a specialized generic body they are the names the caller spelled, which may name a binding of the callee (`self` in `StringSplit._finish` under `Path.new`);
   - a place chain rooted at a local (`n.link`, `a.link` with `a := &n`, `n.inner.link`) is walked from the binding's type, a constructor parameter resolved to the instance's argument at each field step (`_pos_type_path_names`, factored out of `_pos_place_names`);
   - any other receiver (a call's result, an index, a `match` payload binding) is read at its own type through its references, by-value slots and a resolved type parameter (`instance_field_origin_names`);
   - a name bound to nothing here (an elided argument's position-name, or the constructor's own parameter left unresolved because the walk cannot read the receiver's instance: an arena handle `b := arena.alloc(...)`, whose slot is the allocator's generic result) names no place it is known to hold: the value holds what the receiver holds (`_field_read_receiver_held_into`), as when the instance names cannot be read at all. A first cut read such a name as an enclosing generic's origin parameter, the caller's storage, which left the arena and cell forms accepted.
3. R-READ reads a reference binding's `r.*` (N1e-1 rewrites it to the atom `r` at a deref site) as what `r`'s referents hold (`_deref_read_held_into`): each referent's entries and the joins live at the read, a referent rooted at a parameter holding nothing of this function's (the caller's storage), a referent with no entries kept itself. It used to read `r`'s referent itself: `t := a.*` of `a : &mut &(i32, r)` held `a`, so the swap `a.* = b.*` was a false E0911 once step 1 armed the binding (`tests/ref-of-ref.test.yo`, `tests/origins/reference-read-rule.test.yo`), and `t := h.*` through `h := &mut p` held `p`, not the `xs` that `p` points into. A reference PARAMETER has no referents here (it refers to the caller's storage): its read keeps the parameter as its root, whose slot names the store checks read (E0923 for `a.* = b.*` over two origin parameters), and `bind` registers that binding with the statement's own range, so it freezes nothing in this body.

The hypothesis above, grounding the read at the handle's roots, is what the elided case does; a spelled origin names the place directly.

## Test

- `tests/origins/unsound/`: `h1-field-read-elided-holder`, `h1-field-read-spelled-origin`, `h1-field-read-through-handle`, `h1-field-read-through-deref`, `h1-deref-read-of-reference`, `h1-arena-reset-live-read-out` (the `Arena` form, from `issues/repros/`) (E0911, each a heap-use-after-free under ASan before the fix) and their `-pos` controls; `k1-cycle-reset-live` (the cell form, back from `issues/repros/`); `h1-param-receiver-caller-names-pos` (`Path.new`, the specialized-body shape).
- `tests/borrow-spelling.test.yo`: three `comptime_expect_error` rows (elided, spelled, through a handle) and a positive test.
- `tests/arena-origin.test.yo`: `_bump_reset_while_read_out_live`, the `Arena` form as a `comptime_expect_error` row.

## Verification

Stage 1 of `6599710dfd` (v0.2.90 seed, nix, `--cc clang`; develop `a3cf004aca` merged):
- `check ./src` and `check ./std` (`--require-solver`) rc 0, and rc 0 with the seed.
- The `h1-*`, `k1-*` and `l-origin-*` rows match 38/38, and their 16 `-pos` controls run clean under ASan.
- `origins-unsound.sh`: 830 passed, 0 failed over 4 shards. `origins-corpus.sh today`: 152/0. `target` N2: the same 21 container and closure failures as before. `generators-corpus.sh`: 410/0.
- `check-origin-sinks.sh` and its `--totality` audit: 0 findings.
- 20 language test files and 7 `tests/internal` files pass, as does `cli-diff-test.sh`.
