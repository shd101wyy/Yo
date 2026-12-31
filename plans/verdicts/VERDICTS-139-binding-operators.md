# VERDICTS-139 — `::` binds while compiling and `:=` when the program runs, in every position: an applied trait fixes an associated type with `::` (2026-12-31)

**Status: adopted by the maintainer, with one change of his (§0 item 6), which this text states.** v0.2.98 accepts
`Tr(Item :: T)` beside `Tr(Item := T)`, so that it can be the seed of the release that writes std with `::`; v0.2.99
does the rest. "Today" is v0.2.97. **Taste** marks a choice that could have gone the other way and is the maintainer's to
overturn. The registry's rows are `BINDING_OPERATORS.*` in `plans/DECISIONS.tsv`.

## 0. The ruling

1. **One rule, and no position suspends it.** `name :: value` binds the name while compiling. `name := value`
   makes a run-time binding, unless the name itself is marked, `comptime(name) := value`. No context makes `:=`
   compile time: the two positions that did, an applied trait and a trait body, go.
2. **A trait applied with an associated type fixed is written `Iterator(Item :: i32)`.** Today's
   `Iterator(Item := i32)` becomes an error whose repair writes `::`. So do `Item = i32` and, outside an `impl`,
   `Item : i32`, which today get a message about a missing receiver. (**Taste**: `::` against Rust's `=`, §4.)
3. **An `impl` does not change.** Every member is given with `:`: `Item : i32`, `BYTES : usize(4)`,
   `next : (fn(...) -> ...)(...)`. An `impl` entry is a call that gives each declared member its value, as
   `Point(x : 1)` gives each field.
4. **The constant field of a struct keeps `::`.** `tag :: i64(7)` is the same form as a definition in a module, and
   a module is a struct whose definitions are such fields. `:=` there would say that a value is made when the
   program runs, which is the opposite of what the field is. The field is in no manual today and gets written
   down. (**Taste**: keeping it at all, §4.)
5. **A trait body declares members and fixes none.** `trait(id := "Comptime")` is the only use of `:=` or `=` in a
   trait body. The value is thrown away: two traits with the same `id` are different traits, two with none are
   too, and the released compiler accepts a prelude without any of them. The 27 `id` members are deleted, and
   `:=`, `=` and `::` in a trait body are an error. (**Taste**: deleting against renaming to `id :: "…"`, §4.)
6. **`comptime(x) := v` and `comptime(mut(x)) := v` stay** (the maintainer, 2026-12-31). They are
   `(comptime(x) : T) = v` with the type left out: the left side says that the name is compile time.
   `comptime(x) :: v` says it twice and is an error, E0009, with the repair `x :: v`; `comptime(mut(x)) :: v`
   likewise, `mut(x) :: v`.
7. **It is worth doing, and it is cheap.** 1,173 places in code take one token; the compiler reads the form in
   four places; a script rewrites the tree, and `yo fix` repairs what is written
   afterwards. **v0.2.98 takes the acceptance alone, and v0.2.99 does everything else in one release**.

The audit of every use of the two operators also found nine faults, each filed under `issues/` (2026-12-31).

## 1. What each operator means

| Operator | One sentence |
| --- | --- |
| `a : b` | **Labels a slot.** Where something is declared (a parameter, a field, a trait member, a `generic` binder, the left of `=`), `b` is the type the slot `a` takes; where something is built or matched (a call, a record, an `impl` entry, a capture list, a pattern, an import list), `b` is the value or pattern that goes to the slot `a`. |
| `a := b` | **Makes a run-time binding**, unless the name is marked `comptime(a)`. The new name `a`, or the names of the pattern `a`, hold the value `b` computed when the program runs; the type comes from `b`. It is `(a : T) = b` with the type left out. |
| `a :: b` | **Binds while compiling.** `a` is `b`, known to the compiler and stored nowhere at run time: a definition in a module or a block, a constant member inside `struct(...)`, an associated type fixed inside an applied trait. |
| `a = b` | **Stores into what is already declared.** `b` goes to the place `a`: an assignment, the first value of a typed declaration `(a : T) = b`, a variant's discriminant, a compile-time parameter pinned in a signature. It declares nothing, and the left side says whether the place is compile time. |
| `a ?= b` | **Gives a default.** After a typed slot `(a : T)`, `b` is the compile-time-known value the slot takes when the caller or the `impl` gives none. |

Where the forms of v0.2.97 break these sentences:

| Break | Today | Rule broken |
| --- | --- | --- |
| `Iterator(Item := i32)` | the only accepted form | `:=`: nothing runs and no name is made. As a statement the compiler refuses the same text: "Expected "::" instead of ":=" for compile-time known value assignment: `Item := i32`" |
| `trait(id := "Comptime")` | accepted; `id :: …` is refused with "Use ":=" instead" | `:=`: the same. `=` is accepted there as a synonym |
| `comptime(x) :: v` | accepted | `::`: the marker says it a second time |
| `struct(x : i32, (tag : i64) :: 7)` | accepted | the statement `(N : i64) :: 7` is refused: a field and a statement disagree |
| `extern("C", f :: T)` | refused with "Use ":=" instead", and `:=` is then refused too | the message recommends a form that does not exist |
| a default on a trait member that is no function | `(Item : Type) ?= i32` is accepted and ignored | `?=`: the slot does not take the default |
| `mut(c) :: v`, assigned inside a run-time branch | accepted; the write happens while compiling whether or not the branch runs | `::` holds, but the text reads as a variable of the program |

## 2. Every place a name is bound: today, after, and what the other form reports

"Same" means no change. Codes: **E0645**, **E0646** and **E0647** are new; E0009 (deleted spelling), E0640 (impl
argument) and E1104 exist. §6 has the texts.

| # | Place | Form today | Form after | What the other form reports |
| --- | --- | --- | --- | --- |
| 1 | definition in a module, a block, a test body | `N :: 3;` | same | `N := 3;` is a run-time global or local, which is legal. A value that exists only while compiling (`T := i32`) keeps today's "Expected "::" instead of ":="", which gains the repair `::` |
| 2 | import | `{ a, b } :: import("m");`, `m :: import("m");` | same | `:=`: the same message as row 1, with the repair |
| 3 | destructuring of a compile-time value | `{ a, b } :: R;`, `(x, y) :: (1, 2);` | same | as row 1 |
| 4 | run-time binding | `x := v;`, `{ a, b } := v;`, `(a, b) := v;` | same | `x :: v;` with a run-time `v`: today's "Got runtime value. Please consider using ":="", which gains the repair `:=` |
| 5 | local borrow | `y := &place;`, `y := &mut place;` | same | `::` is refused today |
| 6 | mutable run-time binding | `mut(x) := v;`, `thread_local(mut(x)) := v;` | same | – |
| 7 | compile-time variable | `mut(x) :: v;` | same | a write under run-time control flow is E0918 (`CONTROL_FLOW.compile-time-writes`) |
| 8 | typed run-time declaration | `(x : T) = v;`, `(mut(x) : T) = v;`, `x : T;` | same | `(x : T) := v;` is **E0647**, repair `(x : T) = v;` |
| 9 | typed compile-time declaration | `(comptime(x) : T) = v;`, `comptime(x) : T;` | same | `(x : T) :: v;` is **E0647**, repair `(comptime(x) : T) = v;` (today's help says `(x : T) = v`, a run-time global) |
| 10 | compile-time binding under a marker | `comptime(x) := v;`, `comptime(mut(x)) := v;` | same | `comptime(x) :: v;` is **E0009**, repair `x :: v;`; `comptime(mut(x)) :: v;` likewise, repair `mut(x) :: v;` |
| 11 | local of a function that returns a compile-time value | `x :: v;` | same | `x := v;` is E1104 with the repair, as today |
| 12 | stored field of a struct | `x : i32`, `(x : i32) ?= i32(7)` | same | – |
| 13 | constant of a struct type | `tag :: i64(7)`; typed `(comptime(tag) : i64) = 7` | same, **documented** | `tag := v`: today "(1) Expected type for element", becomes **E0647** with the repair `tag :: v`. `(tag : i64) :: 7`, accepted today, is **E0647** with the repair `(comptime(tag) : i64) = 7` |
| 14 | compile-time field of one value | `comptime(k) : i32` | out of scope | – |
| 15 | enum variant, discriminant | `V`, `V(x : T)`, `V = 10` | same | `V := 10` reports an unbound name today |
| 16 | member declared by a trait | `next : (fn(...) -> ...)`, `Item : Type`, `BYTES : usize`, `(m : (fn(...) -> T)) ?= body` | same | – |
| 17 | member fixed by a trait | `id := "X"`, `id = "X"`, `LIMIT := usize(3)`; `id :: "X"` is refused | **gone**: a trait fixes nothing | **E0646** for `:=`, `=` and `::`; the repair deletes a member named `id`, and there is none for another name |
| 18 | member given by an impl | `next : (fn(...) -> ...)(...)`, `Item : i32`, `BYTES : usize(4)` | same | `::`, `:=`, `=`, `?=` are E0640 ("a member is given with `:`"), as today |
| 19 | **associated type fixed in an applied trait** | **`Iterator(Item := i32)`**, `Add(T)(Output := T)`, `Coroutine(R)(Yield := Y, Return := T)` | **`Iterator(Item :: i32)`**, `Add(T)(Output :: T)`, `Coroutine(R)(Yield :: Y, Return :: T)`; in `where(...)`, `Impl(...)`, `Dyn(...)`, `Type.impls(...)` and a trait alias | `:=`, `=`, `==`, and `:` where no `impl` is being read: **E0645**, repair `::`. v0.2.98 accepts both |
| 20 | trait parameter | `Add(T)`, `Add(Rhs : T)` | same | a label that does not match its position is E0615, as today |
| 21 | value for a slot | `Point(x : a)`, `.{ x : a }`, `f(x : a)`, `{ h : Rc.clone(&h) }(p) => …` | same | `:=` or `::` there is E0601 or E0007, as today |
| 22 | pattern | `{ x : y } := p`, `(w := p)`, `.V(w := p)`, `.V(x : p)` | same | `(w :: p)` is E0609 today, and gains the help "a pattern binds with `:=`" |
| 23 | compile-time parameter | `comptime(T) : Type`, `generic(T : Type)` | same | `:=` in a parameter list keeps its message |
| 24 | parameter pinned in a signature | `(comptime(To) : Type) = BigNat` | same | – |
| 25 | binding inside a builtin form | `ghost(s := e)`, `unsafe(p := e)`, `if(c, _ := e)` | same | – |
| 26 | member of `extern(...)`, `c_include(...)` | `f : T` | same | `f :: T`, `f := T`, `f = T`: one message, "a member is declared `f : T`", with the repair |

After the change a reader needs no list of exceptions:

```yo ignore
Iterator :: trait(Item : Type, next : (fn(self : &mut Self) -> Option(Self.Item))); // declares
impl(Counter, Iterator(Item : i32, next : (fn(self : &mut Self) -> Option(i32))(...))); // gives
sum :: (fn(generic(I : Type), it : &mut I, where(I <: Iterator(Item :: i32))) -> i32)(...); // fixes
evens :: (fn(n : i32) -> Impl(Iterator(Item :: i32)))(...);
(b : Box(Dyn(Iterator(Item :: i32)))) = dyn(Box.new(c));
twice :: (fn(generic(T : Type), a : T, b : T, where(T <: Add(T)(Output :: T))) -> T)(a + b);
```

## 3. Reasons

**3.1 The language already states the rule, and the compiler already enforces it everywhere else.** The pack says
"`::` binds at compile time, `:=` at run time". The compiler refuses `T := i32` with "Expected "::" instead of
":="", and `k :: f(x)` with "Got runtime value. Please consider using ":="". An applied trait
is the one accepted place where a type stands on the right of `:=`. When that text reaches the ordinary evaluator,
the compiler rejects its own form: `impl(Cnt, Iterator(Item := i32)(next : …))` answers "Expected "::" instead of
":=" for compile-time known value assignment: `Item := i32`".

**3.2 Why the trait took `:=`, and why that reason is gone.** The manual derives the operators: `x := v` is
`(x : T) = v` and `x :: v` is `(comptime(x) : T) = v`, both with the type left out. A trait's members are all
compile time, so the evaluator said "no need for `comptime`", and `(Item : Type) = i32` with the type left out is
`Item := i32`. That is why the trait body refuses `::` with "All trait fields are compile-time only by default"
(`src/evaluator/types/trait.yo`), and the applied trait copied the trait body. It is a context that turns
`:=` into compile time without a mark. The maintainer's principle is the other one: the site says what it is.

**3.3 Why `::` is exact for an applied trait.** `struct(x : i32, tag :: 7)` forms a type in which the member `tag`
is the same for every value. `Iterator(Item :: i32)` forms a trait in which the member `Item` is the same for every
impl that satisfies it. In both, `a : T` leaves a slot open and `a :: v` closes one with a constant. With a type
variable, `where(I <: Iterator(Item :: A))`, `A` is whatever the impl of `I` makes true, and it is fixed at each
instantiation, which is compile time.

**3.4 The operator has to differ from `:`.** One head takes both: `Iterator(Item : i32, next : …)` is a value, the
impl's members; `Iterator(Item :: i32)` is a type, a narrower trait. The evaluator tells them apart by the operator
today.
With `:` in both, `Marker(Tag : i64)` would be an impl inside `impl(...)` and a bound elsewhere, by position alone.
`:` is also the label of a positional trait parameter: `Add(Rhs : T)(Output := T)` is accepted today, so
with `:` nothing would tell a parameter, which chooses the trait, from an associated type, which the impl decides.
`Sink(A)` against `Iterator(Item :: i32)` stays visible: a parameter is positional and applied to the constructor,
an associated type is named with `::` and applied to the trait, and both in one call is E0603.

**3.5 It is the smallest change for the compiler.** The passes that walk code and test for `:=` test for `::` in
the same branch, so a `::` nested in a type expression goes where today's
`:=` goes. `=` would be a new meaning for the operator that the assignment checks (E0917, E0918, the mutation
summary, the verifier) look for in every body.

**3.6 The diagnostic matters more than the operator.** A model writes Rust's `Item = i32` or, by analogy with the
impl, `Item : i32`. Both answer "Receiver type is undefined when implementing trait. Please use "impl" to specify
the receiver type explicitly", which names neither the mistake nor the form. Whatever the
operator, the wrong ones need one coded error with a repair, so `yo fix` ends the loop in one step.

## 4. The alternatives, why not, and the three matters of taste

| Form | Verdict | Why |
| --- | --- | --- |
| `Item := i32` (no change) | rejected | The only compile-time `:=` a program needs. The pack's one-line rule gets an exception a model must memorise. Costs nothing, gains nothing |
| `Item : i32` | rejected | Collides twice (3.4): with the impl entry of the same head, and with a labelled parameter. Inside `where(...)` it also reads as "Item has type i32", the reading that E0624 and E0625 have just fixed for `:` there |
| `Item = i32` | **Taste**, second best | Rust's spelling, so the form a model guesses first, and `=` does mean "what is declared gets a value" (`(comptime(To) : Type) = BigNat`). I choose `::` for 3.5, because `::` says compile time at the site, and because two `=` of different meaning would stand in `(b : Box(Dyn(Iterator(Item = i32)))) = v`. The E0645 repair makes the Rust guess cost one `yo fix` |
| `Item == i32` | rejected | The exact reading of a `where` (Swift's `where I.Item == A`), but `==` is an `Eq` method that any type implements, and it would become structure in one position. `where(I <: Iterator), where(I.Item == i32)` is not accepted today either |
| `impl` members with `::` (`next :: (fn…)(…)`) | rejected | It would match module definitions, but about 9,400 members change, E0640 was decided this month, and an impl entry is a call that fills declared slots: the trait declares `next : T` and the impl gives `next : v`, as `struct(x : i32)` and `P(x : 1)` do |
| struct constant with `:=` | rejected | The maintainer's first question. `tag := i64(7)` would read as a field made from a value at run time: a stored field with a default and an inferred type, which is what that text means in Jai. The field is the opposite: not stored, one for the type. The compiler refuses it today |
| delete the struct constant field | **Taste**: keep | Nine uses, all in tests; none in std, src, the docs or the example repositories. `impl(S, TAG : v)` gives the same `S.TAG` and is what std writes 61 times. I keep it because it is the written form of what a module is (`plans/archive/UNIFY_MODULE_AND_STRUCT.md`), and deleting it is a separate question. If nothing outside tests uses it when v0.3.1 is cut, delete it then |
| rename to `id :: "X"` instead of deleting | **Taste**: delete | A member the compiler evaluates and drops is not a constant. A constant that every impl shares is a `::` beside the trait, and nothing uses one |
| delete `comptime(x) := v` | rejected by the maintainer | The adviser took it for a second spelling of `x :: v`. The mark stands on the name itself, so the site says what it is, and the form is the typed one with the type left out |
| accept `(N : T) :: v` as the typed constant | rejected | It would be a third typed spelling. `(comptime(N) : T) = v` exists, is what the manual defines `x :: v` as, and std writes it 23 times in signatures |

## 5. Cost

Counted at `253790f0e2`. "Prose" is inline code in Markdown outside fenced blocks.

| What | std | src | tests | docs (both languages) | pack | `.github` | example repositories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Tr(Item := T)` in code | 107 in 12 files (82 in the prelude) | 0 | 1,005 in 408 files | 60 in 12 files | 0 | 1 | 0 |
| the same in comments, strings and prose | 3 comment lines | 82 comment lines, about 59 in strings (39 in `yo explain` texts) | 15 comment lines, message texts in fixtures | 63 spans | 3 spans | 9 spans | 0 |
| `id := "…"` in a trait | 17 | 0 | 10 | 0 | 0 | 1 span | 0 |
| struct `(tag : T) :: v` | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

- By position, the code uses are 899 in `Impl(...)`, 277 in `where(...)`, 30 in `Dyn(...)`, 5 in `Type.impls(...)`.
  By name: `Item` 703, `Yield` 335, `Return` 332, `Output` 82, nine others 40.
- **The compiler**: four readers of the form, about ten places that print it, and the trait body. The
  lexer, the parser and the formatter know neither operator by position and need nothing. At least nine CLI
  goldens under `tests/cli-cases` hold the printed form.
- **The example repositories need nothing**.
- `plans/`, `issues/` and `code-reviews/` are records and are not rewritten. Their blocks still parse, because the
  form changes for the evaluator only. `plans/OLD_NAMES.md` gets two rows.

## 6. The diagnostics

| Code | Raised for | Text | Repair |
| --- | --- | --- | --- |
| **E0645** | an argument of an applied trait that is `Label := T`, `Label = T`, `Label == T`, or `Label : T` where no `impl` is being read | "An associated type is fixed with `::`: write `Iterator(Item :: i32)`. `Item : i32` gives the member in an `impl`, and `:=` makes a run-time binding." | the operator becomes `::` |
| **E0645** | `Label :: v` where `Label` is a member that is no associated type (today "Field "next" is not an associated type…"), and an impl entry whose head is an applied trait, `impl(T, Tr(Item :: X)(…))` | "`next` is not an associated type of `Iterator`: only an associated type is fixed in an applied trait." / "An `impl` gives an associated type as a member: `Tr(Item : X, …)`." | none / `Tr(Item : X, …)` |
| **E0646** | `name := v`, `name = v`, `name :: v` in `trait(...)` | "A trait declares its members and gives none a value: "name" has one." | deletes a member named `id`; none otherwise |
| **E0646** | `name ?= v` without a type, `(Item : Type) ?= T` on an associated type, a constant's default that names `Self` | says which, and the form that is accepted | none |
| **E0647** | `(x : T) := v`, `(x : T) :: v`, struct `(tag : T) :: v`, struct `tag := v` | "A typed binding is written `(x : T) = v`, and a typed compile-time one `(comptime(x) : T) = v`; `:=` and `::` take the type from the value." | the operator, and `comptime(...)` where it is needed |
| **E0009** | `comptime(x) :: v`, `comptime(mut(x)) :: v` | "`comptime(x) :: v` is spelled `x :: v`." | `x :: v`, `mut(x) :: v` |
| E0640 (exists) | `::`, `:=`, `=`, `?=` in an `impl` or an impl entry | unchanged | unchanged |
| E1104 (exists) | `:=` in a body that returns a compile-time value | unchanged | unchanged |

`yo explain E0645` shows the three lines "declares, gives, fixes" of §2. The messages of rows 1, 4 and 26 of §2
keep their text and gain a repair; giving them codes is a separate chore (they have none today).

## 7. A trait's defaults

`(name : Type) ?= value` stays, for a function and for a constant: an `impl` that does not write the member takes it.
An associated type has no default, because the types of the members beside it are written over it. A default without a
type is refused in a trait as it is in a struct.

## 8. What would change my mind

- **A model trial.** Twenty prompts that need an iterator bound, given the pack with the new sentence, to the cheap
  models of the pack trials. If `Item = T` is written more than about half the time **and** the E0645 repair does
  not end the loop in one `yo fix`, the form should be `=`. If the repair ends it, the guess costs one step and
  `::` stands. The trial fits after the sweep.
- **The maintainer wants one operator for the impl and the bound**, as Rust has `=` in both. Then the coherent
  answer is `:` in both with the position deciding, against 3.4; I would want the model trial first.
