# Pattern Matching

`match`: the pattern forms, guards, exhaustiveness, and how a `match` takes
its scrutinee. Enums and ADTs are in [DATA_TYPES.md](./DATA_TYPES.md).

## Overview

The compiler performs exhaustive checking on pattern matching.

```yo
Coin :: enum(
  Penny,
  Nickel,
  Dime,
  Quarter
);

// Reference:
// - https://doc.rust-lang.org/book/ch06-02-match.html
// - https://github.com/tc39/proposal-pattern-matching
value_in_cents :: (fn(coin : Coin) -> u8)(
  match(
    coin,
    .Penny => {
      println("Lucky penny!");
      1
    },
    .Nickel => 5,
    .Dime => 10,
    .Quarter => 25
  )
);

Shape :: enum(
  Circle(r : i32),
  Rectangle(w : i32, h : i32)
);

area :: (fn(shape : Shape) -> i32)(
  match(
    shape,
    .Circle(r) => (i32(3) * (r * r)),
    .Rectangle(w, h) => (w * h)
  )
);
```

## Pattern forms

A pattern is an ordinary expression; the compiler reads its shape. Because Yo
has no operator precedence, every infix pattern is written in its own
parentheses.

| Form | Example | Meaning |
| --- | --- | --- |
| wildcard | `_ => …` | matches anything, binds nothing |
| binding | `other => (other + 1)` | matches anything, binds the value |
| constant | `0`, `-1`, `true`, `'a'`, `"lit"`, `i32(5)`, `TEN`, `Color.Red` | compared with `==`; a `::` constant in scope holding a literal or enum value is a constant pattern, any other identifier is a binding, also when a parameter, a compile-time variable or an outer pattern has the name; the compiler warns when it hides a `comptime` parameter or a compile-time variable, which a guard compares: `(.Some(v) && (v == q))` |
| variant | `.V`, `.V(p, q)`, `.V(label : p)`, `.V({ a, b : p })`, `.V(..)` | `.V` names a variant without fields; a variant with fields takes parentheses (next paragraph); sub-patterns may be any pattern, at any depth |
| or | `(.Red \| .Green)`, `(1 \| 2 \| 3)` | alternatives must bind the same names |
| range | `(0..10)`, `(10..=19)` | half-open / inclusive, compile-time bounds |
| whole-value binding | `(whole := .Some(v))` | binds the whole value and matches the sub-pattern |
| guard | `(.Some(v) && (v > i32(100)))` | the arm runs when the pattern matches and the guard, which sees the bindings, is true |
| tuple | `(0, y)`, `(_, .Some(v))` | exact arity, one sub-pattern per element |
| named struct | `Point(x : 0, y)`, `Person(name : "alice")` | labeled or bare-field, partial (unlisted fields match anything) |
| anonymous struct | `{x : 0, y}` | at a struct position, like the variant curly form |
| wrapper | `Rc(p)`, `Arc(p)`, `Box(p)` | looks through the cell at an `Rc(T)`/`Arc(T)`/`Box(T)` position; `p` matches the `T` inside; inside `Rc(p)`/`Arc(p)` the bindings borrow |

```yo
classify :: (fn(r : Result(Option(i32), &(str, static))) -> i32)(
  match(
    r,
    .Ok(.Some(0)) => i32(0),
    (.Ok(.Some(v)) && (v < i32(0))) => i32(-1),
    .Ok(.Some(v)) => v,
    .Ok(.None) => i32(-2),
    (.Err("timeout") | .Err("closed")) => i32(-3),
    .Err(_) => i32(-4)
  )
);

bucket :: (fn(n : i32) -> &(str, static))(
  match(
    n,
    (0 .. 10) => "small",
    (10 ..= 99) => "medium",
    other => cond((other < i32(0)) => "negative", true => "large")
  )
);

command :: (fn(s : String) -> i32)(
  match(s, "compile" => i32(1), ("check" | "fmt") => i32(2), _ => i32(0))
);
```

A variant pattern mirrors the variant's declaration. A variant declared
without fields is matched by its name alone: `.Empty`. A variant declared
with fields is matched with parentheses:

| Form | Meaning |
| --- | --- |
| `.Rect(p, q)` | one sub-pattern per field, in declaration order |
| `.Rect(w : p)`, `.Rect({ w, h : p })` | names the fields it needs; the others match anything |
| `.Rect(..)` | matches the variant whatever its payload and binds nothing |

`..` is written alone in the parentheses. `.Rect(_, _)` matches the same values
as `.Rect(..)`, and the two treat the payload alike. They differ when `Rect`
gains a field: `.Rect(..)` still compiles, `.Rect(_, _)` is an error at every
arm that writes it. So write `.V(..)` in an arm that looks at none of the
payload, and write a `_` per field only where a new field has to bring you back
to the arm. `_` is also how a positional pattern skips some fields and binds
others (`.Rect(w, _)`), and a variant with one field is as often written
`.Some(_)` as `.Some(..)`. `yo fix <path> --rest-patterns` writes `.V(..)` for
every variant pattern that lists two or more `_` and nothing else
([Repairs and `yo fix`](./ERROR_DIAGNOSTICS.md#repairs-and-yo-fix)).

A bare `.Rect` on a variant with fields, parentheses on a variant without
fields, and an empty list (`.Rect()`, `.Rect({})`) are errors (E0626) that
`yo fix` repairs. A `..` anywhere else (`.Rect(w, ..)`, `(1, ..)`,
`Point(x : 0, ..)`) is E0609: a positional list writes `_` for each element
it skips, and a labeled or struct pattern already names only the fields it
needs. On an owned scrutinee the payload that `..` or `_` leaves unbound is
dropped when the arm is entered.

```yo
Shape :: enum(Circle(r : i32), Rect(w : i32, h : i32), Empty);
is_round :: (fn(s : &Shape) -> bool)(
  match(s, .Circle(..) => true, .Rect(..) => false, .Empty => false)
);
width :: (fn(s : &Shape) -> i32)(
  match(s, .Rect(w : w) => w.*, _ => i32(0)) // names only the field it needs
);
```

A tuple scrutinee takes one sub-pattern per element; a struct scrutinee takes
labeled sub-patterns (a bare field name binds that field; unlisted fields
match anything). A wrapper pattern `Rc(p)`, `Arc(p)` or `Box(p)` names the
cell it looks through, as in Rust: `p` matches the `T` inside the
`Rc(T)`/`Arc(T)`/`Box(T)` at its position, at any depth, and the cell's
variants count toward exhaustiveness. A binding inside `Rc(p)` or `Arc(p)`
borrows the payload, because other handles may share the cell;
`(c := Rc(p))` binds the cell itself. An `Rc(T)` or `Arc(T)` position takes
only the wrapper spelling: a structural pattern there without it is E0609,
whose help names `Rc(p)`. A missing case is printed through the wrapper
(`.Node(Rc(.Leaf(_)), _)`). At a unique `Box(T)` position a pattern without
`Box(…)` is also looked through implicitly:

```yo
axis :: (fn(t : Tuple(i32, i32)) -> i32)(
  match(
    t,
    (0, y) => y,
    (x, y) => ((x * i32(10)) + y)
  )
);

Point :: struct(x : i32, y : i32);
origin_only :: (fn(p : Point) -> bool)(
  match(
    p,
    Point(x : 0, y : 0) => true,
    _ => false
  )
);

// A recursive enum through Rc: `Rc(p)` matches the inner List.
List :: enum(Nil, Cons(head : i32, tail : Rc(Self)));
second :: (fn(l : List) -> i32)(
  match(
    l,
    .Cons(_, Rc(.Cons(h, _))) => h,
    .Cons(h, _) => h,
    .Nil => i32(-1)
  )
);
Tree :: enum(Leaf(n : i32), Node(l : Rc(Self), r : Rc(Self)));
leaves :: (fn(t : Tree) -> i32)(
  match(
    t,
    .Node(Rc(.Leaf(a)), Rc(.Leaf(b))) => (a + b),
    .Node(..) => i32(-1),
    .Leaf(n) => n
  )
);
```

A tuple or struct scrutinee is always exhaustive over its single constructor:
a match is exhaustive when the element/field sub-patterns together cover
every element (a missing element/field is named in the witness, e.g.
`(_, 1)` or `Point(x : _, y : (101 ..= 149))`).

Arms are tried in source order and the first match wins. Exhaustiveness is
checked structurally: `.Some(true), .None` is rejected with
`Missing case: .Some(false)`, and a missing variant is named with its payload
(`Missing case: .Circle(_)`). Integer constants and
ranges are intervals of the scrutinee's type: `(0..=255)` alone covers a `u8`,
and a gap is reported as a range (`Missing case: (101 ..= 149)`). `usize` and
`isize`, whose range differs between targets, floats and strings need a
wildcard or binding arm. A guarded arm never counts as covering its pattern;
when a guard is what leaves a value unmatched, the error's help line says so.

An arm that can never run is an error (`Unreachable match arm`, E0608) when one
earlier arm alone matches everything it matches (a second `.Red`, anything
after `_`, `(5..=7)` after `(0..10)`), when an earlier alternative of its own
or-pattern does (`(1 | 1)`), or when no value of the scrutinee's type matches
it (the empty range `(5..5)`, a GADT variant the type excludes). An arm that
the earlier arms match only together, such as `.Some(_)` after `.Some(true)`
and `.Some(false)`, is a warning. A trailing `_` or binding arm is always
accepted. How the bindings hold the matched value is the next section's.

A guard may read the matched value and the arm's bindings, and may not write,
move or lend them with `&mut` (E0911): the arms after it rely on what the
patterns before it found. Nor may it point a matched reference elsewhere: in
`match(r, …)` a guard with `r = &other` is E0911. The body of an arm runs when its guard has held, and
may write the matched place:

```yo
Slot :: enum(Empty, Full(n : i32));

take_big :: (fn(s : &mut Slot) -> i32)(
  match(
    s,
    (.Full(n) && (n.* > i32(9))) => {
      big := n.*;
      s.* = .Empty; // in the body, not in the guard
      big
    },
    _ => i32(0)
  )
);
```

Inside an `io.async` arm that awaits, every pattern form works: the arm's
tests and bindings run on the state machine's initial pass and the body keeps
the ordinary suspension/resume machinery.

Neither `match` nor a pattern reads through a raw pointer (E0623): `.*` is the
only dereference, so write `match(p.*, …)` inside `unsafe(...)`, or
`match(&p.*, …)` when the value is not `Copy`. A binding or `_` at a raw
pointer position (as the scrutinee, or inside a payload or a field) takes the
pointer itself.

## How a `match` takes its scrutinee

A `match` takes its scrutinee the way a parameter takes its argument
(Rust's default binding modes):

| Scrutinee | The arms' bindings |
| --- | --- |
| an owned local, a by-value parameter or a temporary, of a type that is not implicitly copyable | the scrutinee is moved into the `match`: the selected arm's bindings own their parts |
| a `&T` reference binding (a `x : &T` parameter, `y := &place`, a binding of a borrowing `match`) | read-only borrows |
| a `&mut T` reference binding (a `x : &mut T` parameter, `y := &mut place`) | `mut` places: writing a binding writes the scrutinee |
| `match(&x, …)` | read-only borrows; `x` stays usable |
| `match(&mut x, …)` | `mut` places; `x` stays usable |
| a `Copy` value | copies, as a by-value parameter does |

```yo
Fd :: struct(n : i32);
impl(Fd, Drop(drop : (fn(self : &mut Self) -> unit)(())));
Two :: enum(Two(a : Fd, b : Fd), Zero);

take :: (fn(f : Fd) -> i32)(f.n);

first :: (fn(p : Two) -> i32)(
  match(
    p,
    .Two(a, _) => take(a), // `b` is dropped when the arm is entered; `a` moves on
    .Zero => i32(0)
  )
);

peek :: (fn(p : &Two) -> i32)(
  match(p, .Two(a, _) => a.n, .Zero => i32(0)) // borrows: nothing moves
);

main :: (fn() -> unit)({
  p := Two.Two(a : Fd(n : 3), b : Fd(n : 4));
  n := match(&p, .Two(a, _) => a.n, .Zero => i32(0)); // borrows; p stays
  r := first(p); // p moves into `first`
  (mut(o) : Option(i32)) = .Some(i32(1));
  match(
    &mut o,
    .Some(v) => {
      v.* = (v.* + i32(1));
    },
    .None => ()
  ); // o is .Some(2)
});
```

The rules of a consuming `match`:

- Guards see the bindings as borrows; the move happens when an arm is
  selected, so a guard that fails leaves the payload for the next arm.
- The parts an arm does not bind (`_`, a field it does not list) are dropped
  when the arm is entered. A binding the arm still owns at its end is dropped
  there, the last one first; one it moves is gone.
- A value of a type with a `Drop` impl of its own ends whole: its destructor
  runs once, then its fields are dropped. An arm that binds none of its parts
  (`_ => …`, `.Closed => …`) drops it when the arm is entered, and one that
  binds copies of them (`{ n } => n`) at the arm's end. An arm that would move
  a part out of it is E0901, since the destructor would be skipped: match
  through a borrow, `match(&x, …)`.
- Below a reference cell (an `Rc`/`Arc` payload the pattern looks through)
  the bindings borrow, and the handle lives until the arm ends.
- A use of the scrutinee after a consuming `match` is E0901, whose help names
  `match(&x, …)`. Matching a module-level binding, a field (`x.f`), an element
  (`xs(i)`) or a dereference (`p.*`) by value is E0901 too (Yo has no partial
  moves): write `match(&x.f, …)`, or move the field out first with
  `std/mem`'s `take(&mut x.f)` or `replace(&mut x.f, v)`.
- `(name := p)` takes the whole value, so a binding inside `p` must be `Copy`.
  An or-pattern may not leave a part with a drop unbound (its alternatives
  would drop different parts): split the arm or bind the part.

A scrutinee whose value is known at compile time (`Option(i32).Some(i32(7))`, a
`::` constant) selects its arm at compile time, and that is all it changes. The
other arms are checked for their types and do nothing: no compile-time write in
them stays, and no assertion or panic written in them stops the compilation. In a
function body the arm's names are run-time bindings: `mut(v)` keeps every
write, and a borrow of `v` ends with the arm. An immutable binding keeps its
known value, so it can still be an array length.

A temporary the scrutinee creates on the way, such as the value `mk()` returns in
`match(mk().view(), v => …)`, lives to the end of the `match` when the
scrutinee's type can hold a reference (`str`, a slice, a raw pointer, a type
parameter, or a struct or enum with such a part), so an arm can read what it was
lent. When the type holds none, the temporary may be dropped before the arm runs.

A `mut` place is exclusive while it is live: the arm reads, writes or moves the
scrutinee only through it (E0911), and `&mut` needs a writable place (a binding
declared without `mut` is E0917, a temporary is an error). Inside an `io.async` body a place
lives across an `await`, unless its scrutinee is in a `mut` module-level place:
another task could reach that place while this one is suspended (E0911, the rule
for local borrows).
