# VERDICTS-78 — Q1 admit the reference-field store (v0.2.81; v0.2.80 rewords two diagnostics); Q2 handles implement `Display`/`Debug` as declared impls, with Q3, not as `ToString` in v0.2.80; Q3 the `Display`/`Debug`/`Formatter` shapes, lowering and seed plan (Fable 5.2, 2026-11-23)

Status: the verdict as delivered. Q3's direction (Rust's shape in v0.2.81, `ToString` removed) is the maintainer's decision of 2026-11-23; §Q3 designs the how. Q3 PR 3 (delete `append_to` and `Format`) is on branch `v0282/q3-pr3` (2026-11-30, lane v82-fmt); its to-file S3 (E0623 at a template part) no longer reproduces, the `Dyn(Display, , Clone)` printing half does.
Fact base: develop `4cdc10d31` read in `Yo-wt/v0280-coord`; VERDICTS-71, -73, -75, -76 and its review; `lanes/deref-f2.md`; `v0280-deref-logs/f1-template*.txt`. Yo probes ran on the develop binary of `Yo-wt/v0280-p12-base` (`f06ff5889`, tree std) and, for the post-F2 rows, on the F2 branch binary of `Yo-wt/v0280-deref-explicit` (`8abe1f5aa`). Rust rows compiled with rustc, edition 2021. Probes are in `/tmp/v78/{q1,q2,q3,rs}`. Nothing in a repository was edited.

## Q1. A reference field may be re-pointed in place: ADMIT. Confidence 0.85

### Measured today

| Program | Yo | Rust |
| --- | --- | --- |
| `h.r = &y`; `t.0 = &y` on a tuple; `h.r = y` through `h : &mut Hp(p)`, `y : &(T, p)`; `h.r = &mut b` | E0926 "reading the value it refers to" | accepted |
| `p := &mut h.r`; `setp(&mut h.r, &y)` | E0908 "Cannot write through `h.r`" | accepted |
| `h = H(r : &y, n : h.n)` | accepted; `y` is frozen, and the old target `z` stays frozen while `h` lives | the same (`z = …` is E0506) |
| the same store with `y` in an inner block; through `w := &mut h; w.* = H(…)`; through a `&mut` match binding; through a generic `set(&mut h, H(…))` | E0911 "Cannot store a reference to `y` in `h`", naming the root holder each time | E0597 |
| `h : &mut H`, `y : &Rc(X)` (elided), `h.* = H(r : y, …)`; origins `p` and `q`; a declared `Hp(z)` given `&y` | E0923 | "lifetime may not live long enough" |
| `set_r(&mut h, &y)`, `h : Hp(z)`, both parameters over one `p` | E0923 with the invariance text (O3 step 3); accepted when `h` is declared `Hp((z, y))` (g1) | accepted (the union is inferred) |
| `mut(r) := &z; setp(&mut r, &y)`, `slot : &mut &(T, p)` | accepted, `r` gains `y`; E0911 on scope and on `y = …` | the same |
| `h = S(r : &h.s, …)`, then `g := h` or `h.s.push_str(…)` | the store is accepted; both later statements are E0911 "`h` borrows `h.s`" | the same |
| `d := &h.r.*.*.s; h = H(…); use(d)` | E0911 | accepted |

- A local reference already lends as `&mut &T`, a whole-holder store is checked on every route (direct, through a local `&mut`, through an arm binding, through a `&mut` parameter, through a generic slot), and each route charges the stored origin to the root holder. The field form is the only spelling missing.
- The rejection is a special case, not a missing feature. After VERDICTS-75 §8 a place of type `&T` takes a `&T`; the E0926 arm treats a reference-typed field on the left of `=` as its referent, and the E0908 arm treats a lend of the slot as a write through it.
- Yo is stricter than Rust in one row (a borrow derived through `h.r` is live across the store). It stays that way: decision 38 A is the same rule for a local.

### Rule text

*"A field of reference type is a place that holds a reference. `h.r = e`, with `e` a reference of the field's type, stores the reference: it is the store `h = H(r : e, …the other fields of h)` and is checked as that store is. `h` is writable (a `mut` binding or a place reached through `&mut`). No borrow of `h`, of `h.r` or of a place reached through `h.r` is live across it (E0911). `e`'s origin lies within the origin `h`'s type gives the field (E0923); a local holder with no declared origin widens to hold it until its last use, and keeps what it held. What `e` points into outlives `h` (E0911). A `&mut T` operand moves in, a `&T` copies. `h.r.* = v` writes the referent and needs a `&mut` field (E0908). `h.r = v` with `v : T` is E0926, and its help names both spellings. `&mut h.r` lends the slot as a `&mut &(T, p)`, and `p` is invariant behind the `&mut` (O3 step 3). Reading a `&mut` field out is a partial move (E0901)."*

### Edge cases

1. **Charge the root holder.** `w := &mut h; w.r = &y` and `match(&mut o, .Some(hh) => { hh.r = &y; })` register `y` on `h` and `o`, never on `w` or `hh`, which die first. The whole-holder store does this today.
2. **Self-reference.** `h.r = &h.s` is accepted, as the whole-holder form is, and `h` then borrows itself: a later move or write of `h` is E0911. Sibling fields are free at the store, so only the loan on the root rejects `g := h` afterwards. This row is the gate.
3. **Union, not replacement.** After `h.r = &y` the old target stays frozen until `h`'s last use. Rust agrees for a field and frees it only for a local; Yo keeps it for both.
4. **Declared origins.** `h : Hp(z)` given `&y` is E0923; `Hp((z, y))` accepts. Through `h : &mut Hp(p)`, `y : &(T, p)` is accepted, `&(T, q)` and an elided `&T` are E0923 with today's help.
5. **Through `h : &H`** the store is E0908, which is then true of what the code does; a binding without `mut` is E0917.
6. **`&mut` fields.** `h.r = &mut b` adds an exclusive loan on `b`; `h.r = m` consumes the binding `m` (VERDICTS-76 review row 10 is the local twin and lands first or together).
7. **The cursor in a field.** `match(h.cur, .Some(n) => { h.cur = &mut n.next; })` is VERDICTS-71's walk with the cursor in a field. The re-point exception (the derived binding the right-hand side goes through is skipped) should be keyed on the place, so it covers a field. I did not verify that the code can do this. If it cannot in v0.2.81, the row is E0911 with the "Cannot re-point" text and gets an issue document; it is a precision gap, not a soundness one.
8. **Generic `set(&mut h.r, &y)`** with `v : T` stays E0914 (`&y` at a by-value slot), as it is for a local today. The typed form `slot : &mut &(T, p), v : &(T, p)` is the test spelling.
9. **Loops and blocks.** `while(…, { y := mk(); h.r = &y; })` with `h` outside is E0911 (scope). Tuples follow the same rule (`t.0 = &y`).

### Test rows

```yo ignore
// positives (run under ASan; read the C once: one pointer store, nothing released)
mut(h) := H(r : &z, n : i32(0)); h.r = &y; use(h.r);
mut(t) := (&z, i32(0)); t.0 = &y; use(t.0);
mut(h) := M(r : &mut a, n : i32(0)); h.r = &mut b; h.r.* = i32(6);
store :: (fn(generic(p : Origin), h : &mut Hp(p), y : &(Rc(X), p)) -> unit)({ h.r = y; });
mut(h) := Hp((z, y))(r : &z, n : i32(0)); h.r = &y;
mut(h) := H(r : &z, n : i32(0)); setp(&mut h.r, &y); use(h.r);
w := &mut h; w.r = &y; use(h.r);
```

```yo ignore
// negatives
{ y := mk(); h.r = &y; }; use(h.r);                               // E0911 store outlives `y`
{ y := mk(); w := &mut h; w.r = &y; }; use(h.r);                  // E0911, names `h`
{ y := mk(); setp(&mut h.r, &y); }; use(h.r);                     // E0911
h.r = &y; y = mk(); use(h.r);                                     // E0911 `h` borrows `y`
h.r = &y; z = mk(); use(h.r);                                     // E0911 the old target is still held
h.r = &h.s; g := h;                                               // E0911 `h` borrows `h.s`
h.r = &h.s; h.s.push_str("x");                                    // E0911
w := &h; h.r = &y; use(w);                                        // E0911
d := &h.r.*.*.s; h.r = &y; use(d);                                // E0911 (Rust accepts)
mut(h) := Hp(z)(r : &z, n : i32(0)); h.r = &y;                    // E0923
bad :: (fn(generic(p : Origin, q : Origin), h : &mut Hp(p), y : &(Rc(X), q)) -> unit)({ h.r = y; });  // E0923
bad2 :: (fn(h : &mut H, y : &Rc(X)) -> unit)({ h.r = y; });       // E0923, elided origins
ro :: (fn(h : &H, y : &Rc(X)) -> unit)({ h.r = y; });             // E0908
h := H(r : &z, n : i32(0)); h.r = &y;                             // E0917
h.r = x_value;                                                    // E0926, help: `h.r.* = v` or `h.r = &place`
h.r.* = mk();                                                     // E0908 for a `&` field
```

### The implementer must not

- Add a second checker path. Route the field store through the whole-holder store's origin and scope checks with the field's declared origin; edge 1 and edge 2 follow from that and fail if a new path is written.
- End the old loan at the store, or treat the store as an access of the referent.
- Let `&mut h.r` on a `&` field through to a callee without the invariance check.

### Placement

- **v0.2.80: diagnostics only.** The two arms keep their codes and say what the code does: E0926 at a reference-field store whose right side is a reference ("stores a reference into the field `r`; write the whole holder: `h = H(r : &y, n : h.n)`"), E0908 at `&mut h.r` of a `&` field ("lends the reference field itself"). The issue stays open. No new accept surface enters the release that claims (S).
- **v0.2.81: the admission**, one PR, after VERDICTS-76's Q1 fix. The issue moves to `fixed/`; the respell manifest's rows for it flip to positives.

## Q2. `${err}` on a handle: option (b), as `Display` and `Debug` impls, in v0.2.81 with Q3. v0.2.80 ships (a). Confidence 0.85

### Measured

- On develop, `${err}` with `err : Box(Dyn(Error, Clone))` is accepted only through forwarding, and `println(&err)` is already E0602 ("does not implement required trait ToString"): a bound never forwarded. Rust has `impl<T: Display + ?Sized> Display for Box<T>`, and the same for `Rc`, `Arc` and `Debug`.
- Handles carry declared value impls already: `Rc(T)` and `Box(T)` implement `Hash`, `Eq`, `Clone` and `Default` in the prelude; `Arc(T)` only `Clone`. `pack/context.md`'s own example of a generic impl is `impl(generic(T : Type), where(T <: ToString), Box(T), ...)`.
- F1's regeneration respells 53 template sites automatically and 2 by hand: 51 in `tests/` (47 `${err}`, 3 other error names, one `${s.*}` to `${s.*.*}`), 4 in `src/` (`${gv.*.name}`, `${rv.*.name}`, two module paths), none in `std/`. The pushed `origin/v0280/deref-f1` (`66764572b`) predates that pass and holds one.
- A handle impl cannot land before F2. With forwarding alive, `b.to_str()` on a `Box(Point)` that has the impl is E0616 (probe `q3/p1.yo`, develop binary). `${handle}` lowers to the same method call, so I expect the same there; that part is not run.
- On the F2 binary the shape of §Q3 works as a user-declared pair (`Disp`, `Fmt`) with `Box(T)` and `Rc(T)` impls: `b.to_str()`, a `Box(Dyn(Err))` and an `Rc(String)` print correctly (`q3/p4`–`p6`, compiled and run).

### Verdict

- **VERDICTS-73's line.** Forwarding was a lookup rule: an open set of names, a second namespace under `.`, silent shadowing. A trait impl on `Box(T)` is a member of the handle's own type: one name, declared in std, bounded on `T`, coherence-checked against a user impl (E0612), and it satisfies `where(T <: Display)`. VERDICTS-73 §3.5 accepts `w.clone()` as the handle's on the same ground.
- **Rule text.** *"`.` never reads through a handle (E0623). A handle is a value in its own right, and std implements for `Box(T)`, `Rc(T)` and `Arc(T)`, over `T : ?Sized`, the traits whose meaning is the payload's value: `Display`, `Debug`, `Eq`, `Ord`, `Hash`. Each is a declared impl bounded on `T`. Every other member of the payload is reached through `.*`."*
- **Consistency.** `Arc(T)` gains `Eq` and `Hash`, and all three gain `Ord`, in a std-only PR of v0.2.81. `Clone` and `Default` keep their own meanings.
- **Not in v0.2.80**, for four reasons: the impl must follow F2; F1 has already written the 55 sites and `${err.*}` stays valid afterwards; the trait it would implement is deleted one release later; and `println(&err)` at a `Box(Dyn(…))` emits invalid C today (§To file, 1). F1 and F2 ship as they are.
- **Cost.** #2036's `&T` pair measured +0.67e9 allocations in `check ./src`. The handle impls' heads are `Box`, `Rc` and `Arc`, not every reference, so I expect less, but `src/` is dense with `Rc`. The PR reports the allocation count before and after; the ratchet is the gate.
- The 51 `${err.*}` test sites need no revert. Docs and the pack show `${err}`.

## Q3. `Display`, `Debug`, `Formatter`: the shapes

```yo ignore
Display :: trait(
  fmt : (fn(self : &Self, f : &mut Formatter) -> unit),
  (to_string : (fn(self : &Self) -> String)) ?= (self -> { mut(f) := Formatter.new(); self.fmt(&mut f); f.finish() })
);
Debug :: trait(
  debug_fmt : (fn(self : &Self, f : &mut Formatter) -> unit),
  (debug_string : (fn(self : &Self) -> String)) ?= (self -> { mut(f) := Formatter.new(); self.debug_fmt(&mut f); f.finish() })
);
Formatter :: struct(_out : String, _spec : FormatSpec);
impl(
  Formatter,
  new : (fn() -> Self),
  from : (fn(out : String) -> Self),                 // continue an existing String, moved in
  finish : (fn(self : Self) -> String),
  write_str : (fn(self : &mut Self, s : &str) -> unit),
  write_rune : (fn(self : &mut Self, r : rune) -> unit),
  write : (fn(generic(T : ?Sized), self : &mut Self, v : &T, where(T <: Display)) -> unit),        // `{}`: v under an empty spec
  write_debug : (fn(generic(T : ?Sized), self : &mut Self, v : &T, where(T <: Debug)) -> unit),   // `{:?}`
  spec : (fn(self : &Self) -> &FormatSpec),          // width, precision, flags: read by the numeric impls
  pad : (fn(self : &mut Self, s : &str) -> unit),    // write s under the current spec and consume it
  pad_numeric : (fn(self : &mut Self, sign : &str, prefix : &str, digits : &str) -> unit),
  spec_begin : (fn(self : &mut Self, spec : &str) -> SpecFrame),
  spec_end : (fn(self : &mut Self, frame : SpecFrame) -> unit)
);
```

Where this departs from Rust, and why:

1. **`debug_fmt`, not a second `fmt`.** A type with two traits that both declare `fmt` makes `x.fmt(f)` E0616, and a `Dyn` may not carry both at all. Rust hides the clash behind `write!`; Yo has no such macro. `Display` keeps the name a model writes by hand; `Debug` is mostly derived.
2. **`-> unit`.** The sink is memory. `fmt::Result` exists for I/O sinks, and Yo's I/O is async, so a `fmt` could not write to one.
3. **`Formatter` owns its `String`.** No reference field, so no origin parameter in a trait signature or a vtable, and no new borrow surface. The fields are private: a borrowed sink can replace the representation later without touching an impl. `finish` consumes through a `match`, as `StringBuilder.into_string` does. `x.fmt(f)` delegates and passes the spec through, as in Rust; `f.write(&x)` gives the child an empty spec.
4. **`to_string` is `Display`'s provided method.** `String` and `str` override it. `x.to_string()` (2,821 call sites) is unchanged, and `where(T <: Display)` gives it.
5. **Width always applies.** `spec_end` pads what was written since `spec_begin` unless the impl consumed the spec through `pad` or `pad_numeric`. That is today's `Format` default; Rust's silently ignored width on a user type is not copied.

### Lowering (the parser names methods only, as today)

| Source | Today | v0.2.81 |
| --- | --- | --- |
| one part, `${e}` | `e.to_string()` | unchanged |
| several parts | `{ mut(t) := "".to_string(); t.push_str("lit"); e.append_to(&mut t); t }` | `{ mut(f) := "".formatter(); f.write_str("lit"); e.fmt(&mut f); f.finish() }` |
| `${e:spec}` | `e.format("spec")` | `fr := f.spec_begin("spec"); e.fmt(&mut f); f.spec_end(fr);` |
| `${e:?}` | none | `e.debug_fmt(&mut f)` |
| `println(v)`, `print`, `eprintln`, `eprint` | `where(T <: ToString)`, `v.to_string()` | `where(T <: Display)`; one `Formatter`, then `fwrite` |
| `derive(Debug)` | `"P(".to_string() + self.x.debug_string() + …`, a `String` per field | `debug_fmt` writing `f.write_str("P(")`, `f.write_debug(&self.x)`, …; the text is byte-identical |
| `derive(Error)` | `ToString(to_string : (self -> match(self, …)))`, `Error()` | `Display(fmt : ((self, f) -> f.write(&match(self, …))))`, `Error()` |
| `derive(ToString)` (32 uses) | the structural render | deleted: `derive(Debug)` with `${x:?}`, or a written `Display` |

- `"".formatter()` is a `str` method declared where `Formatter` is. If an inherent `str` method outside `std/string` is not admitted, `Formatter` lives beside `StringBuilder` and `std/fmt` re-exports it.
- `Error` keeps `where(Self <: Display)` only.
- **References and handles.** `impl(generic(T : Type), where(T <: Display), &T, Display(fmt : … T.fmt(self.*, f)))` and its `Debug` twin replace `ToString(&T)`; `Hash(&T)` is unchanged. The `Box`, `Rc` and `Arc` impls of Q2 are written `self.as_ref().fmt(f)`. The type-qualified `T.fmt(…)` is E0610 at `T := Dyn(…)` (measured), and `self.*.fmt(f)` is the handle's own impl, so it recurses.
- **`Format` and `FormatSpec`.** `FormatSpec` stays as the formatter's spec type. The `Format` trait, its 26 `impl(_, Format())` lines and `x.format(spec)` go; the numeric radix, sign and zero-padding logic moves into the numeric `fmt` impls, which read `f.spec()`. `${x:spec}` is the one spelling; a computed spec calls `spec_begin` directly.
- `ComptimeToString` is a different trait and keeps its name.

### PRs and the seed

- **PR 0, now, on develop:** the invalid-C bug of §To file 1. `println(&err)` depends on it.
- **PR 1, v0.2.81 (seed v0.2.80), the rename.** `Formatter`, `Display`, `Debug`; `ToString` and `derive(ToString)` deleted; the `&T` and handle impls; `derive(Debug)`, `derive(Error)`, the printers; the parser's lowering for plain parts; the sweep; docs in both languages and the pack.
  - **The seed half.** The seed's parser lowers every template in `src/` and `std/` to `.to_string()`, `.append_to(&mut s)` and `.format("spec")`, so stage 1 needs those names in the tree's std. For this one release `Display` carries a third provided method, `append_to(self : &Self, out : &mut String)`, with today's default and the `String`/`str` overrides, and `Format` stays with its bound changed to `Self <: Display`. Both are undocumented and are the seed's only.
  - **The sweep** is generated by a script and regenerated on the tip, as F1 was: 143 `ToString(` occurrences and 62 bounds across 34 std, 21 src and 49 test files, plus 18 doc files. `ToString(to_string : (self -> E))` becomes `Display(fmt : ((self, f) -> f.write(&E)))`, which is mechanical and allocation-neutral. The std impls on hot paths (numbers, `String`, `Option`, `Result`, tuples, collections) are rewritten by hand to write their parts.
  - Gates: stage 1 with the seed and `--std-path ./std`, the fixpoint, cli-diff, and the allocation count before and after.
- **PR 2, v0.2.81:** spec-aware numeric `fmt`, `spec_begin`/`spec_end`, the lowering of `${x:spec}` and `${x:?}`, the 59 `.format(` call sites rewritten as templates, `Format`'s impls reduced to one helper over `fmt`. `src/` and `std/` do not use `${x:?}` yet: the seed would lower it to `.format("?")`. Tests may, except in seed-run workflow steps.
- **PR 3, v0.2.82 (seed v0.2.81), first PR after the bump:** delete `append_to` and `Format`.

### Tests

1. `tests/fmt-display.test.yo`: a written `fmt`; the provided and an overridden `to_string`; a several-part template; `${x:>8}` on a number, a `String` and a user type that ignores the spec; `${x:?}`; `Dyn(Display, Debug)` calling both.
2. `derive(Debug)` and `derive(Error)` outputs compared with v0.2.80's strings.
3. References and handles: `&T`; `Box`, `Rc`, `Arc`; `${err}` and `println(&err)` with `err : Box(Dyn(Error, Clone))`; a `where(T <: Display)` function at `T := Box(Dyn(…))`, compiled and run.
4. Negatives: `impl(X, ToString(…))` is an unbound name; a user `impl(Rc(i32), Display(…))` beside the std impl is E0612; a `fmt` body that yields a `Result` is E0601.
5. An internal parser test for the four lowering rows; cli-diff goldens re-read before `--record`.

## To file, and not verified

1. **To file, S2 (blocks Q2 and Q3's printers).** A generic `x : &T` binder calling a bound's method at `T := Box(Dyn(S))`, when `Box(T)` has a blanket impl of `S`, passes `check` and emits C that passes `&x` where `x` is expected. Reproduced on `f06ff5889` and on the `v0280-s1-test7b` binary. Probably the family of `issues/fixed/2026-11-21-a-reference-binder-whose-type-is-the-methods-own-slot-is-lent-once-too-often.md`, but that document says nothing miscompiles.

   ```yo ignore
   S :: trait(n : (fn(self : &Self) -> i32));
   A :: struct(v : i32);
   impl(A, S(n : (self -> self.v)));
   impl(generic(T : ?Sized), where(T <: S), Box(T), S(n : (fn(self : &Self) -> i32)(self.as_ref().n())));
   via :: (fn(generic(T : ?Sized), x : &T, where(T <: S)) -> i32)(x.n());
   // main: (d : Box(Dyn(S))) = dyn(Box.new(A(v : i32(7)))); println(via(&d));   -> incompatible pointer types
   ```

2. **To file, S3 (F2 diagnostics).** E0623 at a template part says "no member \"append_to\"" and "write `err.*.append_to(...)`"; the user wrote `${err}` and the repair is `${err.*}`. The same message prints the type as `Dyn(ToString, , Clone)`, with an empty slot.
3. The `&T` blanket at `T := &U` through a generic binder is still E0601 on the F2 binary (the open 2026-11-21 document). The `Display(&T)` rows of test 3 need the receiver-riders fix.
4. Not verified: that the whole-holder store's checks can be called with a field's declared origin without a new path (Q1); edge 7's re-point exception on a field place; the handle impls' R-PROBE cost; where `"".formatter()` may be declared; that `spec_begin`/`spec_end` reproduce `FormatSpec.pad` and `pad_numeric` byte for byte (the `Formatter` in my probes had no spec); the sweep script.
5. Open, for `issues/questions/`: a template's spec is always a literal, so it could be validated at compile time (`spec.yo` lists the total `parse` as unsettled). Recommendation: decide it with PR 2, not before.

---

## Adopted by the coordinator (Claude Opus 5.5), 2026-11-23

Adopted in full, under the maintainer's standing rule that design questions go to Fable and its recommendations are adopted, plus the maintainer's 2026-11-23 decision that `Display`/`Debug` replace `ToString` and `ToString` is removed.

- **v0.2.80:** reword E0926 and E0908 for a reference-field store or lend (codes unchanged, no new accept surface). File the S2 (generic `&T` binder, `T := Box(Dyn(S))`, invalid C) and the S3 (E0623 template-part wording and `Dyn(ToString, , Clone)` printing). F1/F2 ship option (a): `${err.*}`.
- **v0.2.81:**
  - PR 0: the S2 fix.
  - Q1: admit the reference-field store.
  - Q3 PR 1: the atomic `ToString` → `Display`/`Debug` rename, keeping a provided `append_to` and `Format` for the v0.2.80 seed.
  - Q3 PR 2: spec-aware `fmt`, `${x:spec}`, `${x:?}`.
  - Q2: `Display`/`Debug` for `Box`/`Rc`/`Arc` over `T : ?Sized`, plus `Arc` gaining `Eq`/`Hash` and all three gaining `Ord`.
- **v0.2.82:** Q3 PR 3 deletes `append_to` and `Format`.
- Probe sources were copied to `fable/v78-probes/`.
