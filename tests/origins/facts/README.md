# Programs and a ledger of the loan-facts pass

[`LOAN_FACTS_PASS.md`](../../../plans/backlog/LOAN_FACTS_PASS.md) §8. The pass judges each body from its lowered
form, and the tree checker must accept it too (`tests/origins/BOTH-REFUSE.tsv` lists what only the pass accepts). With
`YO_BORROW_FACTS=pass` the pass decides alone. With any other value both refuse nothing, and each body that the pass would
refuse prints one line, whose text `src/evaluator/loans/report.yo` writes:

```text
[loan-facts] <key> pass=<code>@<token>:<rule> pass-then=… [unreached=…] [needs=…]
```

## `review/`

Programs that the pass was judged on beside the tree checker, which
accepted unsound ones of them and refused right ones; what follows says what each set is about, and names that checker where
it matters. Each has the header `// expect: E0xxx | accept` of `tests/origins/unsound/`, and
`scripts/origins-unsound.sh` runs both directories.

The first set is an independent review's of 2026-12-24: 18 programs that are a use-after-free where a borrow rule
accepts them (`f*`, `extra-*`) and 4 right ones a stricter rule refused (`r*`). Each names the review's hole in its
second line; the holes of the tree checker have their `issues/` docs, named by the `hole` rows below. The pass
rejects all 18 and accepts the four right ones.

The second set (`sr-*`, 35 programs) is from the parked lane deref-store-root (`v0292/deref-store-root`), which
closed the same holes in the tree checker before the pass took them over. They are the rows of that lane, of 306,
on which the pass and the row's header disagreed on the first combined tree that judged them, plus the rows whose
header recorded the lane's own over-refusal: those four headers are `accept` here, and the second line of each
says what the lane did. `sr-param-origin-future-forwarded` and its `-by-value` twin are E0909, a rule the pass
does not own.

`element-read-loop-late` and its accepted twin `-pos` are a hole found on develop on 2026-12-25: a list read at
the top of a loop's body and pushed into below it.

Three pairs of 2026-12-25 are stores the tree checker does not see at a call, each with its accepted twin `-pos`:
`where-bound-sink-store` (through `where(S <: Sink(R))`), `where-bound-fnmut-store` (through
`where(F <: (FnMut(arg : R) -> unit))`) and `closure-param-outer-origin-store` (a closure whose parameter spells an
outer origin). The pass rejects all three (the second since the tree of combined-12).

`binder-*` (34 programs, 2026-12-25) are pairs that differ in one name: in `-p` the calling function's origin
binder is `p`, the name of the binder of the impl whose method it calls, and in `-q` it is `q`. The tree checker
read the method result's origin as the caller's binder of that name, so of the nine rejecting shapes
(`binder-list-enumerate`, `binder-method-*`) it accepted `-p` and rejected `-q`. The eight right shapes (`binder-r-*`)
are accepted under both names. The pass gives both programs of a pair one verdict (combined-12).

`r01-loop-field-text-renamed` is `r01-loop-field-text` with its origin parameter named `q`: the tree checker
accepts one and refuses the other, and both are right.

Four right programs of 2026-12-25 are entry conditions of rule O2-d (a type definition names every origin it
holds), which waits for B4 because the tree checker refuses them and the pass accepts them:
`static-field-beside-named-origin` and `static-field-beside-generic-field` (P1), `member-self-result-assigned-twice`
(P5) and `holder-copy-through-reference-returned` (P6).

`typevar-result-lends-parameter` (with its accepted twin `-pos`) and `typevar-result-lends-receiver` are the
generic-body half of the open S1 on a result written with a type variable: the tree checker accepts both and the
pass rejects both in the instance of the callee.

The sets of 2026-12-26 are pairs of a rejecting program and its accepted twin `-pos`: `capture-raw-*` (a raw pointer
captured by value, in an instance of a generic function, a nested closure, an `io.async`, a `gen` and a `coro`; the
twin captures the same place by borrow), `captured-static-reference`, `reference-local-lent-as-static` (an open S1 of
the tree checker), `two-phase-argument-read-through-a-view`, `closure-result-*` (what the result of a closure slot
holds, LOAN_FACTS_PASS §6.3) and `impl-parameter-erased-*` (a closure behind an `Impl` parameter put into a `Dyn`,
§6.6: the rejecting ones are E0909, which the pass does not own). `capture-flow-*` is what a closure's body puts from
one capture into another (§5.6): by a call, by a closure inside it, under a branch, on a loop's second turn, out of a
`match` payload, in an `io.async`, over two calls, through a captured holder's field and between two lists; the twin
has the same captures and does not mix them. `two-phase-element-pushed-again` and `annotated-reference-of-a-reference`
are two more pairs, for §5.3 (C2) and for the origin an annotation spells.

`fn-slot-hidden-lend`, `fn-slot-elided-lend` and `closure-slot-hidden-lend` are the slot half of that S1: a
function or a closure that lends its parameter fills a slot `Impl(Fn(x : &T) -> T)` at a `T` whose definition hides
its origin (`-elided-`: whose type argument elides it). The tree checker accepts all three. A closure literal has no
written signature, so its body decides, and `closure-slot-hidden-lend-pos` is its accepted twin. A function is
judged by its signature: `fn-slot-hidden-copy` copies what its parameter holds and is refused with
`fn-slot-hidden-lend`, because the two are one type; the accepted twin is `fn-slot-named-copy-pos`, where the holder
names its origin and the result is written over it (the tree checker refuses that one). The pass refuses the three
functions at the call that hands them to the slot (N5) and the lending closure in its own body (N1).

Five sets of 2026-12-26 are about what a value of another type holds, or gives out, at a suspension:

- `gen-item-*` and `generator-item-outlives-the-list`: a generator's item is a borrow that its caller keeps while the
  body goes on. Handing out the same place twice is refused, two elements or two fields are accepted (`-pos`).
- `opaque-iterator-item-outlives-*`: an item of an iterator behind an `Impl(Iterator(Item :: &T))` holds what the
  iterator holds and never the borrow that `next` is called with, so it outlives the iterator (`-pos`) and not the list.
  An impl whose item borrows its receiver is refused itself (`impl-item-reborrows-the-receiver`).
- `rc-across-await-*`, `arc-across-await-thread-pos` and `global-across-await`: a borrow of what a counted cell holds
  is kept across an `await` when the body owns a count of the cell; it is refused when the count is in a place that
  another task can write (rules 3 and 4).
- `*-element-store`, `element-part-store*`, `field-type-spells-a-part-of-its-origins` and
  `match-binding-payload-stored-in-async`: a store that the tree checker does not relate to the container.
- `static-list-*-of-a-local`: a container declared over `static` that is given a reference to a local (E0912).

`result-holds-*` are about what an `Impl(...)` result holds, which the pass reads from the callee's body
(LOAN_FACTS_PASS §4.6): the accepted ones lend a local to a callee that copies it, or change a place the result does
not hold, for a future, a closure and a generator; each has a twin where the result does hold the place. The tree
checker refuses the two accepted generators, `result-holds-none-generator` and `result-holds-one-parameter-generator`.
`result-holds-static-*` call one function with a `static` origin and with a local, in each order; the directory
`review/modules/` has the module one of them imports, and the gate runs no program of it.

Twelve pairs of 2026-12-27 are the open S1s of the tree checker that had no row: `by-value-holder-returned-*`,
`array-element-of-another-origin-*`, `box-of-another-origin-*`, `two-origins-of-a-holder-*`, `cell-filled-while-*`,
`mut-in-a-tuple-lent-*`, `reference-read-out-of-a-holder-*`, `holder-over-static-lent-*`, `captured-cell-filled-after-*`,
`value-of-one-type-parameter-*`, `element-lent-as-a-static-*` and `element-behind-a-mut-field-*`.

`own-elided-field-*` are about a definition with a field that elides its origin and has the type that a type parameter
stands for (`struct(v : T, r : &ArrayList(i32))` at `T := &ArrayList(i32)`). The two fields hold two things when the
constructor marked the argument's origins (LOAN_FACTS_PASS §3, `_mark_told`). Rule O2-d will refuse such a definition.

`one-type-at-two-origins-*` have one type at two patterns of origins in one body (`Iter(Tok(p), p)` and `Iter(Tok(p), q)`,
in either order): what a field of it holds follows from the names, so the walk of types knows the two as two instances
(`_Node.said`, `src/evaluator/loans/relate.yo`). The `r01-*` programs have the two in different bodies.

`rule-*` (32 programs, 2026-12-28) are one program for each error site of the tree checker that no other program
reached; the second line names the site. Five are accepted (`-pos`), two of them where the checker was wrong. The
other sites and their programs are in the text of the PR that made the pass decide.

`coro-slot-that-a-callee-*`, `operand-*`, `closure-returned-over-*` and `generator-over-a-function-parameter-*` are
programs of `tests/*.test.yo` on which the two sides differed when the pass took over, each with its twin.

`claims-static-*` (2026-12-28) are programs in which a type says `static` of a value that may hold a local, one for
each place that takes a type from a value: an assignment, a join, a capture, a type argument. A generic callee and a
literal rely on it, so the value has to be `static` there
(`issues/fixed/2026-12-28-a-variable-takes-the-origins-of-the-value-stored-in-it.md`).

`narrower-static-result-*` (2026-12-28) are calls of a trait's method that lends from its receiver, by an impl that
returns `static`.

`bound-gives-*` (2026-12-28) are generic functions that return what a member of a bound gives them, and their callers
(`issues/fixed/2026-12-28-a-result-of-a-bounds-method-is-refused-as-another-type-variables.md`).

## The ablation run

With `YO_BORROW_FACTS_ABLATE=1` the pass solves each body again with each rule switched off and writes the rules
whose absence changes the body's entries as `needs=<rule>,…`. `scripts/yir-facts-ablation.sh`
prints, for each rule, how many programs need it, and fails for a rule that none needs (§8.3).
`YO_BORROW_FACTS_OFF=<rule>,…` switches rules off for a whole run. `YO_BORROW_FACTS_SHOW=<name>` prints, before the
line of each closed body of that name (`*`: of every body), a `[loan-facts-show] <key> <name>` line and the
facts the pass derived for it, one a line: the loans, the flows, the equalities, the bounds. A verdict is traced
with it: the body from `YO_YIR=dump:<name>`, its facts from this knob.

## The lowering's counts

`scripts/yir-lower-all.sh` is CK1's first item: it runs `check ./src`, `check ./std` and the language tests under
`YO_YIR=survey`, adds up the builder's `[yir] <reason>: <n>` lines and fails when a body was refused or not
lowered, when a skip has a reason §2 does not name, when rule V8 found something, or when a body that does not
suspend holds an `opaque`. `--sum <log>…` adds up logs that exist, such as the ones the two scripts above keep
under `$OUT`.
