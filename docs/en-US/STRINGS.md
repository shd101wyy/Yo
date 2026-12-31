# Strings: the byte-indexed contract

Yo strings are UTF-8, and **every string index is a byte offset** — the same
model as Rust and Go. This holds across all the string types you meet in
ordinary code and at compile time:

| type | `len()` | slicing | element access |
| --- | --- | --- | --- |
| `String` (`std/string`) | bytes, O(1) | `&s(a..b)` — a `&str` borrowed from `s`; `substring(a, b)` — an owned copy | `byte_at(i)` → `u8`, `get_byte(i)` → `Option(u8)`, `at(i)` → `Option(rune)` |
| `&str` (prelude; string literals are `&(str, static)`) | bytes | `&s(a..b)` — a `&str` over the same bytes | `as_bytes()(i)` → `u8` (aborts out of range) |
| `StringBuilder` (`std/string`) | bytes | — | — |
| `comptime_str` (compile time) | bytes | `slice(a, b)` / `s(a..b)` — bytes | `s(i)` → 1-rune `comptime_str` |

All of them are byte-based, compile-time strings included. There is one
string-indexing story.

## The one rule

An index into a string names a **byte**, and every index a string method
accepts or returns must sit on a **UTF-8 character boundary** (the first byte
of a rune, or `len()`). ASCII text is unaffected — every byte is a boundary.

```yo
{ String } :: import("std/string");

//        a=1B @0   é=2B @1   中=3B @3   𝄞=4B @6   — 10 bytes, 4 runes
s := String.from("aé中𝄞");
s.len(); // usize(10) — BYTES, O(1)
s.chars().count(); // usize(4)  — runes, O(n)
s.substring(usize(3), usize(6)); // "中" — byte range [3, 6)
s.find("中"); // .Some(usize(3)) — a byte offset,
//   feed it straight back into substring
```

`find`, `rfind`, a range `s(a..b)` / `s(a..=b)`, and the
optional positional arguments of `contains` / `starts_with` / `ends_with` all
speak the same unit. So do the `Pattern` trait's methods.

## Boundary policy

Stated once, on `substring`, and it applies to a range `s(a..b)` too:

- **Out-of-range CLAMPS.** An endpoint past `len()` is pulled back to `len()`,
  and `start >= end` yields the empty string. This clamp is intended, tested
  behavior.
- **A non-boundary index PANICS.** An endpoint inside a rune is a programmer
  error — a byte offset that came from the wrong basis — not a range
  condition, and honouring it would hand back invalid UTF-8.
- **`try_substring(a, b)`** is the non-panicking form: `.None` for `a > b`,
  `b > len()`, or an endpoint inside a rune (Rust's `s.get(a..b)`).
- **`floor_char_boundary(i)` / `ceil_char_boundary(i)`** snap an arbitrary
  byte offset back/forward onto a boundary (clamped to `len()`), for callers
  doing byte arithmetic.
- **`is_char_boundary(i)`** answers the question directly: `0` and `len()`
  are boundaries; an index past the end never is.

```yo
s := String.from("aé中𝄞");
s.substring(usize(1), usize(2)); // PANICS — byte 2 is inside é
s.try_substring(usize(1), usize(2)); // .None — same range, refused politely
s.floor_char_boundary(usize(2)); // usize(1) — snap back to é's start
s.substring(usize(0), usize(99)); // "aé中𝄞" — out-of-range clamps
```

`at(i)` decodes the rune **starting** at byte `i` and answers `.None` for the
three ways a byte offset can fail to name one: at or past `len()`, on a
continuation byte, or on bytes that do not decode. A `while(i < s.len())`
loop over `at(i)` therefore visits continuation bytes — iterate runes with
`chars()` / `char_indices()` instead.

## Search methods never panic — with one pinned exception

`find` / `rfind` / `contains` / `starts_with` / `ends_with` do
not boundary-check their positional arguments, deliberately: UTF-8 is
self-synchronizing, so a valid-UTF-8 needle can never match starting at a
continuation byte. A mid-rune `from_index` / `position` cannot invent a hit;
it simply answers `false` / `.None`. For a non-empty needle, every index these
methods return is a rune boundary.

**The empty needle is the exception, and its behaviour is pinned:**

- `find("", i)` returns `.Some(i)` **verbatim, unvalidated** — including
  an `i` inside a rune and an `i` past `len()`. (JavaScript's `indexOf("")`
  clamps to the length; this does not.)
- `rfind("", i)` returns `len()` regardless of `i` (Rust's
  `rfind("")` shape), so it is the one case where the result can exceed the
  cap the caller asked for.

An offset past the end is harmless downstream because `substring` clamps, but
a mid-rune one panics there. A caller that feeds a search result straight back
into a slice **and** can be handed an empty needle should go through
`try_substring`, or snap with `floor_char_boundary`.

## Rune work: iterators, not char indices

There is no char-indexed slicing in the API. Rune work composes `chars()` /
`char_indices()` with iterator methods:

```yo
s := String.from("aé中𝄞");

// The rune count. O(n) — the iterator spelling keeps that cost visible at
// the call site (`len()` is O(1) everywhere in std; Rust reserves `len()`
// for ExactSizeIterator, which a chars iterator is not).
n := s.chars().count(); // usize(4)
// Walk runes with their byte offsets: p.0 = byte offset, p.1 = rune.
for(s.char_indices(), p => { ... });

// Truncate to at most n runes: the byte offset where rune n starts is the
// cut point; fewer than n+1 runes means keep the whole string.
cut := match(
  s.char_indices().nth(usize(2)),
  .Some(p) => s.substring(usize(0), p.0),
  .None => s.clone()
); // "aé"
// First rune + the rest.
first := s.chars().next(); // Option(rune)
```

`chars()` and `char_indices()` sit on `std/encoding/utf8` and inherit its
malformed-input behaviour: they stop at the first sequence that will not
decode.

## Element access: `s(i)` and `byte_at(i)`

`byte_at(i)` returns the **byte** at offset `i` as a `u8` — byte-level access
into the UTF-8 buffer, no rune boundary needed — and requires `i < s.len()`.
`get_byte(i)` is the checked form: `.None` past the end (Rust's
`s.as_bytes().get(i)`). Both read the string in place. Decoding is `at(i)`.

`s(i)` reads the same byte: `String` implements `Index(usize)` with
`Output : u8` and no `IndexMut`. `s(i) = b` is a compile error: a byte write
could leave invalid UTF-8 behind. A
range `s(a..b)` is the `str` place over those bytes, not a copy
([`String` as a `str`](#string-as-a-str)).

```yo
{ String } :: import("std/string");

s := String.from("aé中");
s.byte_at(usize(0)); // u8(97)
s.get_byte(usize(9)); // .None — past the end
s.substring(usize(1), usize(3)); // "é" — a new String
```

## `str` and `&str`

`str` is the **unsized** run of UTF-8 bytes, like
`[u8]`, and it lives behind a pointer: `&str` is the fat reference (the bytes'
address and their length, two words, copied by value). A string literal is
`&(str, static)`, a reference to static bytes, so it fills every `&str` slot.

```yo
count :: (fn(s : &str) -> usize)(s.len());

main :: (fn() -> unit)({
  s := "hello"; // `&(str, static)`
  _ := (count(s), count("abc"), s.len()); // a binding, a literal, a receiver
});
export(main);
```

A `&str` parameter takes the `str` its argument refers to, as `(x : &T)` takes
a `T`: a literal, a `&str` binding or field, and a receiver of an
`impl(str, ...)` method all pass bare. A closure captures a `&str` binding by
value (`{ s }`) as the reference.

`str` has no value spelling. A `str` written where a value is held (a by-value
parameter, a result, a typed local, a struct field, an array element, a type
argument such as `ArrayList(str)`) is error E0619. A parameter that reads a
string takes `&str`. A result, a field or a collection element that keeps a
string literal says so: `&(str, static)`, a view of static bytes.

```yo
Named :: struct(name : &(str, static));

greeting :: (fn(formal : bool) -> &(str, static))(cond(formal => "Good day", true => "Hi"));

main :: (fn() -> unit)({
  n := Named(name : greeting(false));
  _ := n.name.len();
});
export(main);
```

A range of a `str` is a `str` place over the same bytes, so `&s(a..b)` is a
`&str` with the origin of `s`: a range of a literal is `&(str, static)`, and a
range of a borrowed `&str` borrows what `s` borrows. The bounds are byte
offsets; an end past `len()` clamps to it, and a start past the end gives the
empty string.

```yo
first_two :: (fn(s : &str) -> &str)(&s(usize(0) .. usize(2)));

main :: (fn() -> unit)({
  s := "hi there";
  (hi : &(str, static)) = &s(usize(0) .. usize(2));
  _ := (first_two("hello"), hi.len(), s(usize(3) .. usize(8)) == "there");
});
export(main);
```

Comparing a `&str` with a `String` or a `str` (`name == "lit"`,
`"lit" == name`) works in both directions.

## `String` as a `str`

A `String` lends its bytes as a `&str` without copying them: `s.as_str()`,
`&s.*` (`String` implements `Deref` with `Target : str`) and a range
`&s(a..b)` / `&s(a..=b)`. `s.*.m()` calls a `str` method on the bytes. A range
follows the boundary policy above: an end past `len()` clamps, and an endpoint
inside a rune panics.

Nothing converts a `&String` to a `&str` at a parameter: `takes(&s)` where
`takes` wants a `&str` is E0601, and its repair writes `takes(s.as_str())`
(`yo fix` applies it; a `&String` value `r` becomes `r.as_str()` the same way).

A `&str` binding `t` is passed as it stands: `takes(t)`. `&t` lends the binding
itself, a `&&str`, so `takes(&t)` is E0601 too; `&t.*` lends the `str` it
refers to.

std's own text parameters are `&str`: `push_str`, `concat`, `insert_str`,
`replace`'s new value, the separator of `join`, `StringBuilder.write_str` and
`write_line`, `std/fmt`'s padding, the names and descriptions of `std/cli`'s
`ArgParser`, `std/log`'s target and message, the inputs of `std/encoding`'s
decoders and parsers, `std/regex`'s pattern, flags, input and replacement,
`Command`'s program, arguments, environment and directory, `std/env`'s
variable names and values, `std/http`'s and `std/url`'s header names and
values, bodies, paths and URLs, and the host names and addresses of
`std/net` and `std/crypto/tls`.
A literal fits as it is (`items.join(", ")`, `Regex.new("[a-z]+")`) and a
`String` lends its text (`s.push_str(t.as_str())`, `re.find(line.as_str())`).

A map or set keyed by `String` is looked up with a `&str`: `map.get("name")`,
`set.contains(s.as_str())`, `tree.remove("k")`. `HashMap`'s, `HashSet`'s and
`BTreeMap`'s lookups take any key type `Q` that is `Equivalent(K)`
(`Comparable(K)` for `BTreeMap`), where Rust's take a `Q` that `K` borrows as;
every type is equivalent to itself, and `str` to `String`. Inserting still
takes the owned key (``map.insert(`name`, v)``).

The view borrows the string. While it is live the string is frozen: a write
such as `push_str`, a move or a `drop` is E0911. A function returns it as a
`&str` borrowed from its `&String` parameter. It is never `&(str, static)`: a
field, a result, a typed local or a collection element of that type rejects it
(E0912 when the string is a local, E0923 when it came in as a parameter). To keep the text after the string is gone, copy it out with
`s.substring(a, b)` or `String.from(v)`.

```yo
{ String } :: import("std/string");

head :: (fn(s : &String, n : usize) -> &str)(&s(usize(0) .. n));
count :: (fn(v : &str) -> usize)(v.len());

main :: (fn() -> unit)({
  s := String.from("hello world");
  owned := s.substring(usize(6), usize(11)); // "world", an independent String
  _ := (count(s.as_str()), count(&s.*), s.*.len(), head(&s, usize(5)) == "hello", owned.len());
});
export(main);
```

```yo expect=E0912
{ String } :: import("std/string");

Named :: struct(name : &(str, static));

main :: (fn() -> unit)({
  s := String.from("hello");
  n := Named(name : s.as_str()); // the view borrows `s`: not static
  _ := n.name.len();
});
export(main);
```

## The read API lives on `str`

The methods that read text are `str`'s, and `String` reaches each through a
one-line method of the same name that forwards to `s.as_str()`: `is_empty`,
`is_ascii`, `is_char_boundary`, `contains`, `starts_with`, `ends_with`, `find`,
`rfind`, `split`, `splitn`, `rsplit`, `split_once`, `split_whitespace`,
`lines`, `chars`, `bytes`, `char_indices`, `trim`, `trim_start`, `trim_end`,
`trim_matches`, `trim_start_matches`, `trim_end_matches`, `strip_prefix`,
`strip_suffix`, `replace`, `replacen`, `to_uppercase`, `to_lowercase`,
`to_ascii_uppercase`, `to_ascii_lowercase`, `eq_ignore_ascii_case`, `repeat`,
`parse`, `to_owned` and `as_bytes`. So a literal and a `&str` parameter take
them as a `String` does: `"a,b".split(",")`, `v.trim()`, `"42".parse(i32)`.

The methods that only read return views or lazy iterators of views:
`trim`, `trim_start`, `trim_end` and the `trim*_matches` family lend a `&str`
of the string they read; `strip_prefix` and `strip_suffix` return
`Option(&str)`; `split_once` returns `Option(Tuple(&str, &str))`; and `split`,
`splitn`, `rsplit` and `split_whitespace` are lazy — each is an iterator whose
items are `&str` views of the string, so nothing is copied and nothing is
collected until you ask: a `for` walks the pieces directly,
`.collect(ArrayList(&str))` keeps the views in a list (Rust's
`.collect::<Vec<&str>>()`; the list borrows the string as each view does),
and `.map(piece => piece.to_owned()).collect(ArrayList(String))` owns them. The
methods that build text keep their owned `String` results (`replace`,
`replacen`, `to_uppercase`, `to_lowercase`, `repeat`). A view or a lazy
iterator borrows the string: the string stays frozen while it lives and is
still there afterwards. The `Pattern` trait matches against a `&str` haystack,
and `parse(T)` needs `T <: FromStr`, whose `from_str(s : &str)` is Rust's.
`i64.from_str_radix(s, radix)` and `u64.from_str_radix(s, radix)` parse in a
radix from 2 to 36.

`chars()`, `bytes()`, `char_indices()` and `lines()` borrow the string, as
Rust's do: the iterator holds a `&str`, so the string stays frozen while it
lives and is still there afterwards. `s.as_bytes()` lends the bytes as a
`&[u8]`, and `s.as_bytes()(i)` reads byte `i`.

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

count_words :: (fn(text : &str) -> usize)(text.split_whitespace().count());

main :: (fn() -> unit)({
  s := String.from("  one , two  ");
  n := count_words(s.as_str()); // 2
  for(s.split(","), piece => {}); // each piece is a &str view of `s`
  owned := s.split_whitespace().map(w => w.to_owned()).collect(ArrayList(String));
  first := s.chars().next(); // the string is still `s`'s
  t := s.trim(); // a &str view, not a copy
  parts := s.split(",").collect(ArrayList(&str)); // views of `s`: parts(1) == " two  "
  _ := (n, parts.len(), owned.len(), t == "one , two", first, "7f".len(), i64.from_str_radix("7f", u32(16)), s.len());
});
export(main);
```

## Copies, clones and the byte list

Every mutator (`push_str`, `push_byte`, `push`,
`reserve`, `clear`, `truncate`, `insert_str`, `insert`, `remove`, `pop`)
takes `self : &mut Self` and writes in place. A `String` owns its bytes: it is
a value (`newtype(_bytes : ArrayList(u8))`), never shared. `t := s` MOVES the
string, so a later use of `s` is E0901, whose help names `s.clone()`. `clone()`
copies the bytes (O(n)) into an independent string. A `&String` parameter,
a `match(&s, ...)` binding or a `for(&xs, ...)` element borrows the string
without copying it; to keep one, `.clone()` it. A string is `Send` and `Sync`,
so it moves into `Thread(...).spawn` and through a `Channel(String)`.

A template string appends a `String` part by borrow: `` `a${s}b` `` builds one
new string and copies `s`'s bytes into it once. Only a template whose FIRST
part is the `String` renders it through `to_string()`, which is `clone()`.

Nothing outside a `String` may write its buffer, so the byte list is copied or
moved, never lent:

| method | result |
| --- | --- |
| `to_bytes()` | a new, independent `ArrayList(u8)`, O(n) |
| `into_bytes()` | consumes the string and moves its buffer out, O(1) |
| `String.from_bytes(bytes)` | takes the list over, unchecked |
| `String.from_utf8(bytes)` | takes the list over after validating it; `Err(.InvalidUtf8(...))` otherwise |
| `to_cstr_checked()` | the bytes plus a terminating `\0`, for a C boundary; `Err(.InteriorNul(index))` when the string holds a NUL byte |
| `to_cstr()` | the bytes plus a terminating `\0`, unchecked: C sees only the prefix before an interior NUL |

To read bytes, use `len()`, `byte_at(i)`, `get_byte(i)`, `as_bytes()` or the
`bytes()` iterator, which copy nothing.

std getters that expose a string a value stores return a borrow of it (a
projection, `-> &String` or `-> &Option(String)`), not a copy:
`Url.scheme`, `path`, `host`, `query`, `fragment` and `userinfo`;
`Regex.source`; `RegexMatch.value` and `input`; `ParsedArgs.get_subcommand`;
and `UnixListener.local_path`. Reading the result (comparing it, interpolating
it, passing it to a `&String` parameter) copies nothing. To keep or change it,
copy it: `mut(p) := url.path().clone();`. The borrow lives inside the receiver,
so calling one of these getters on a temporary and binding the result is an
error ("… a temporary that ends with this statement"): bind the receiver to a
local first, or `.clone()` the result.

A string that names something at a C boundary (a path, a host name, an
environment variable, a program argument) goes through `to_cstr_checked()`. C
ends a string at its first NUL, so `"/tmp/a\0/etc"` would otherwise act on
`/tmp/a`. std's file system, network, environment and process APIs do this:
such a path or name fails with `IoError.InvalidInput` (`exists`, `is_file` and
`is_dir` answer `false`, `env.var` answers `Err(VarError.NotPresent)`), and never reaches the
prefix.

## Compile-time strings share the basis

The `comptime_str` operations are byte-based too:

```yo
s :: "aé中𝄞";
comptime_assert(s.len() == 10); // bytes, like the runtime len()
comptime_assert(s.slice(3, 6) == "中"); // byte offsets, like substring
comptime_assert(s(1) == "é"); // the rune STARTING at byte 1
comptime_assert(s(3 .. 6) == "中"); // byte range
```

Two comptime-specific points:

- **A mid-rune offset is a compile error**, not a panic — the compiler
  rejects `s(2)` on the string above ("not on a UTF-8 character boundary")
  instead of aborting. Out-of-range indexing is a compile error too;
  `slice` clamps out-of-range.
- **`s(i)` yields a 1-rune `comptime_str`, not a byte.** A comptime string is
  text, not a byte buffer, so comptime `s(i)` mirrors the runtime `at(i)`
  (the rune starting at byte `i`) rather than the `u8` that a runtime
  `s(i)` or `byte_at(i)` reads. This result-type split is deliberate.

## Practical rules

- A byte loop bounds with `len()` and reads with `byte_at(i)`: both count
  bytes.
- Whatever `find` returns goes straight back into `substring` (empty
  needle aside — see above).
- Never do arithmetic like "index + 1 rune" in bytes; use `char_indices()`
  or `ceil_char_boundary`.
- When you mean "how many characters", say `s.chars().count()`. When you
  mean "how big is the buffer", say `s.len()`.
- `Content-Length`-style protocol fields count bytes, which is what `len()`
  returns.

## String literal as `&str` or C string pointer

```yo
s := "Hello"; // s : &(str, static) — a string literal is a view of static bytes.
(s2 : *u8) = "Hi"; // You can explicitly declare a C string pointer.
s3 := (*u8)("Hi"); // Or use a pointer cast to get a C string pointer.
```

## String (Growable UTF-8 String)

Heap-allocated, growable UTF-8 string — the same shape as Rust's `String`. It is
NOT immutable: `push_str`, `push_byte`, `push`, `reserve`,
`clear`, `truncate`, `insert_str`, `insert`, `remove` and `pop` take
`self : &mut Self` and mutate in place. Operators like `+` still produce a new string.

For incremental assembly use `StringBuilder`, a value that owns its byte
buffer: `b2 := b` moves it, `b.clone()` is the
independent copy, and `into_string()` hands the buffer over as the `String`
without a fresh allocation. A builder several owners share is
`Rc(RefCell(StringBuilder))`.

```yo
s := String.from("Hello ");
s2 := String.from("World!");
both := `${s}${s2}`; // A new string; `s` and `s2` stay usable.
s3 := (s + s2); // A new string; `s` and `s2` move into the operator.
```

### Writing through a copy of a `String`

`clone()` is the independent copy. It copies the bytes (O(n)), so nothing
done to the clone is visible through the original, and the reverse, whether or
not the original was empty. Every mutator takes `self : &mut Self` and writes in
place, and an empty `String` allocates nothing until its first write.

A `String` owns its bytes uniquely (`newtype(_bytes : ArrayList(u8))`, with
`ArrayList` a value). A plain copy is therefore a move: `t := s`, a struct
built from `s`, or `s` passed by value gives the string away, and a later use
of `s` is E0901, whose help names `s.clone()`. A value read out of a
collection is borrowed in place or cloned (`xs.get(i).cloned()`). Nothing shares
a buffer, so no write can reach a string through another name.

A write lands where it is written:

- **A `&T` parameter** `fn(out : &String)` borrows the caller's value.
  Writing it (`out.push_str("!")`, or passing it to a `&mut T` parameter) is
  E0908. To change the caller's string, take `out : &mut String`; to produce a
  new one, take `out` by value (a plain `out : String` owns its argument and
  may write it) and return it.
- **A `for` or `match` binding** borrows too: `for(xs, s => s.push_str("!"))`
  is E0908. `for(&mut xs, s => s.push_str("!"))` writes each element in
  place, and so does `xs(i).push_str("!")`.
- **A struct field** is written through its place: `p.name.push_str("!")` on a
  `p : &mut T` parameter or a local.

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

// A `&mut T` parameter passes the caller's variable itself.
append_mut :: (fn(out : &mut String) -> unit)({
  out.push_str("!");
});

// A `&T` parameter is borrowed: write a local clone and return it.
with_bang :: (fn(s : &String) -> String)({
  mut(t) := s.clone();
  t.push_str("!");
  t
});

main :: (fn() -> unit)({
  a := String.from("hi");
  mut(b) := a.clone(); // b has its own copy of the bytes
  b.push_str("?"); // a is untouched
  println(`"${a}" "${b}"`); // "hi" "hi?"

  e := String.new();
  mut(f) := e.clone();
  f.push_str("x"); // empty or not, a clone is independent
  println(`"${e}" "${f}"`); // "" "x"

  mut(c) := String.new();
  append_mut(&mut c);
  d := with_bang(&a);
  println(`"${c}" "${a}" "${d}"`); // "!" "hi" "hi!"

  mut(names) := ArrayList(String).new();
  names.push(String.new());
  names.push(String.from("n"));
  for(&mut names, s => {
    s.push_str("!"); // writes the element in place
  });
  println(`"${names(usize(0))}" "${names(usize(1))}"`); // "!" "n!"
});
export(main);
```

Because nothing outside a `String` may write its buffer, the byte API copies or
moves instead of lending: `to_bytes()` returns an independent `ArrayList(u8)`,
`into_bytes()` consumes the string and moves the buffer out (no copy), and `from_bytes(bytes)` / `from_utf8(bytes)`
take the list over. Bytes are read in place with `len()`, `s(i)`,
`byte_at(i)`, `get_byte(i)` and `bytes()` (see
[Element access](#element-access-si-and-byte_ati)).

### Template string interpolation with `${}` syntax:

The template string works similarly to JavaScript's template literals, allowing you to embed expressions inside a string using `${}` syntax. The value inside `${}` must implement the `Display` trait (`std/fmt`).

```yo
name := "Alice";
age := 16;
greeting := `Hello, ${name}!, age: ${age}`;
// greeting: String
// value "Hello, Alice!, age: 16"
```

A template of two or more parts is one `Formatter`: each literal part is written with `write_str`, each interpolated part by its own `Display.fmt(self, f : &mut Formatter)`, and the template's value is the formatter's `finish()`. Every part writes its text straight into the one result, so a `String` part is never copied first. A one-part template (`${s}`) is `s.to_string()`, `Display`'s provided method, which runs `fmt` into a fresh formatter (`String` and `str` override it to copy their bytes).

A type of your own becomes printable and interpolable by implementing `Display`. Its `fmt` writes into the formatter with `write_str` (a `&str`), `write_rune`, `write` (any `Display` value) and `write_debug` (any `Debug` value):

```yo
{ Display, Formatter } :: import("std/fmt");
Point :: struct(x : i32, y : i32);
impl(
  Point,
  Display(
    fmt : (fn(self : &Self, f : &mut Formatter) -> unit)({
      f.write_str("(");
      f.write(&self.x);
      f.write_str(", ");
      f.write(&self.y);
      f.write_str(")");
    })
  )
);
// `${Point(x : i32(1), y : i32(2))}` is "(1, 2)"
```

`Debug` is the structural channel beside it: `derive(T, Debug)` writes `T(field1, field2)` through `debug_fmt`, and `debug_string()` returns that text.

A handle renders as its payload: `Box(T)`, `Rc(T)` and `Arc(T)` implement `Display` and `Debug` over `T : ?Sized`, so `${err}` and `println(&err)` print the message of an `err : Box(Dyn(Error))`, `${b:?}` writes the structural render of what `b` holds, and a `where(T <: Display)` function takes a handle ([TRAITS.md](./TRAITS.md#dereference)).

```yo
r := Rc.new(String.from("yo"));
`r = ${r}`; // "r = yo"
```

#### Templates that span lines

A template may span lines, and each of its line ends is one LF, also when the
source file has CR LF line ends. A carriage return is written as the escape
`\r`; the character itself is an error unless a line feed follows it (E0013):

```yo
{ String } :: import("std/string");
{ assert } :: import("std/assert");

test("line ends in a template", {
  text := `one
two`;
  assert(text.len() == usize(7), "one LF between the lines");
  assert(`a\r\nb`.len() == usize(4), "a CR LF on purpose");
});
```

#### Format specifications — `${value:spec}`

An interpolation may carry a format spec after a colon, using Rust's and Python's
grammar (minus dynamic width/precision):

```text
spec  := [[fill]align][+][#][0][width][.precision][kind][?]
align := "<" | ">" | "^"
kind  := "x" | "X" | "b" | "o"
```

```yo
name := `ada`;
n := i32(255);
pi := f64(3.14159);

`[${name:>8}]`; // "[     ada]"   right-align to width 8
`[${name:<6}]`; // "[ada   ]"     left-align
`[${name:^7}]`; // "[  ada  ]"    center
`[${name:*>6}]`; // "[***ada]"    custom fill character
`${n:x}`; // "ff"           lowercase hex
`${n:#06x}`; // "0x00ff"       alternate form, zero-padded
`${pi:.2}`; // "3.14"         two decimals
`${pi:>8.3}`; // "   3.142"     width applies after precision
```

Width is counted in CHARACTERS, and zero padding on a number goes between the
sign or radix prefix and the digits (`${i32(-(42)):08}` is `-0000042`, not
`000-0042`).

A float without a precision (`${x}`, `x.to_string()`, `println(&x)`, its `Debug`, and the text of
`json.stringify` and `toml.stringify`) has the fewest digits that read back as the same value at
its own width, so nothing is lost. A value below 0.0001 in magnitude, or of 1e15 or more with fewer
digits than places before the point, is written with an exponent; a whole number has no point (TOML
adds `.0`). NaN and the infinities are `NaN`, `inf` and `-inf` (`null` in JSON).

```yo
`${f64(3.141592653589793)}`; // "3.141592653589793"
`${f64(0.1) + f64(0.2)}`; // "0.30000000000000004"
`${f32(0.1)}`; // "0.1"
`${f64(1.0)} ${f64(1000000.0)}`; // "1 1000000"
`${f64(0.00001)} ${f64(1e15)}`; // "1e-05 1e+15"
```

Numbers read the spec: sign, radix and zero fill as well as width, fill and alignment. Every other
`Display` value (text, `bool`, `Option`, `Result`, `ArrayList`, a type of your own) is written as
usual and then padded and truncated to the spec, so a type of your own needs only its `Display`:

```yo
impl(Point, Display(fmt : ((self, f) -> f.write(&`(${self.x}, ${self.y})`))));
`[${Point(x : i32(1), y : i32(2)):>8}]` // "[  (1, 2)]"
```

A `fmt` can read the spec itself with `f.spec()` and write under it with `f.pad(s)` (truncation,
then width, left-aligned) or `f.pad_numeric(sign, prefix, digits)` (right-aligned; `0` fills
between the prefix and the digits). Either one consumes the spec, so it is not applied again to
the whole. `x.fmt(f)` passes the current spec on to `x`; `f.write(&x)` writes `x` under an empty
spec.

`${x:?}` writes `x`'s `Debug` render, and a spec before the `?` applies to it (`${p:>20?}`). A spec
computed at run time goes through the formatter directly:
`fr := f.spec_begin(spec); x.fmt(&mut f); f.spec_end(fr);`.

A literal spec is checked at compile time: a spec that is not exactly one instance of the grammar
above is an error (`E0931`) at the spec, naming the first rune that does not fit and what was
expected there. A spec computed at run time is not checked — `spec_begin` hands it to
`FormatSpec.parse`, which stays total, so a typo in a computed spec degrades instead of aborting.

The spec is separated from the expression by a colon with **no space before it**.
A spaced colon is left alone, so an ordinary colon pair inside an interpolation
keeps its meaning, and a colon inside a call's arguments or inside a string
literal — `${parts.join(":")}` — is never mistaken for a separator.
