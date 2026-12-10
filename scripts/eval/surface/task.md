# Task

Write the twenty-nine items below in Yo. Names, parameter types and result types are fixed: a harness is
appended after your code and calls each item exactly as shown, so the call sites below must compile and
print what the item's description says. Types: `i32`, `i64`, `u8`, `u32`, `usize`, `bool` are the usual
fixed-width numbers, `&T` is a read-only reference to a `T`, `&mut T` a mutable one, `String` an owned
string (`ArrayList(T)` a growable list; both are imported by the head). Integer arguments in the call
sites carry their type, written `i32(1)`.

1. `add3`: takes three `i32` and returns their sum as `i32`.
2. `announce`: takes an `i32` `n`, prints `item <n>` and a newline with `println`, returns nothing (`unit`).
3. `poly`: takes an `i32` `x`, returns 3x² + 2x + 1 as `i32`.
4. `is_leap`: takes a year (`i32`), returns a `bool`: a Gregorian leap year (divisible by 4, except
   century years, except those divisible by 400).
5. `classify`: takes an `i32` `n` and returns an `i32`: -1 if `n` is negative, 0 if zero, 1 if `n` has
   one digit (1 to 9), 2 if two digits, 3 if three or more.
6. `first_over`: takes `xs : &ArrayList(i32)` and `limit : i32`, returns (as `i32`) the index of the first
   element greater than `limit`, or -1 if there is none. It stops at the first match.
7. `digit_sum`: takes an `i32` `n` (never negative), returns the sum of its decimal digits as `i32`
   (0 for 0). Use a loop.
8. `fib`: takes an `i32` `n` (0 or more), returns the n-th Fibonacci number as `i64` (`fib(0)` is 0,
   `fib(1)` is 1). Iterative.
9. `widen_sum`: takes `a : u8`, `b : u32`, `c : i64`, returns `a + b + c` as `i64` (the sum must not
   wrap: `b` can be above the `i32` range).
10. `total_area`: needs three definitions beside it. A struct `Rect` with `i32` fields `w` and `h`; a
    struct `Square` with an `i32` field `side`; a trait `HasArea` with a method `area` taking `&Self`
    and returning `i32`, implemented for both (w * h, side * side). `total_area` takes `r : &Rect` and
    `s : &Square` and returns the sum of their areas by calling the trait method.
11. `largest`: generic over any type `T` that can be ordered; takes two `T` values by value, returns the
    larger one (the first if they are equal).
12. `swap_pair`: needs a generic struct type `Pair(T)` with two fields `first` and `second`, both `T`.
    `swap_pair` takes a `Pair(i32)` by value and returns a new `Pair(i32)` with the two swapped.
13. `swap_vals`: takes two `&mut i32`, swaps the values they refer to, returns `unit`.
14. `incr_all`: takes `xs : &mut ArrayList(i32)` and adds 1 to every element in place, returns `unit`.
15. `min_max`: takes a non-empty `xs : &ArrayList(i32)` and returns a record (an unnamed struct value) with
    two `i32` fields `lo` (the smallest element) and `hi` (the largest).
16. `shape_area`: needs an enum `Shape` with the variants `Circle(r : i32)`, `Rectangle(w : i32, h : i32)`
    and `Empty` (no payload). `shape_area` takes `s : &Shape` and returns an `i32`: 3 * r * r for a
    circle, w * h for a rectangle, 0 for `Empty`. Use pattern matching.
17. `safe_div_sum`: needs an enum `DivError` with the one variant `ByZero`. `safe_div_sum` takes three
    `i32` `a`, `b`, `c` and returns `Result(i32, DivError)`: `.Ok((a / b) + (a / c))`, or
    `.Err(.ByZero)` if `b` or `c` is zero.
18. `word_count`: takes `text : &String` and returns the number of words as `usize`; words are separated
    by runs of whitespace, and leading or trailing whitespace makes no empty word.

19. `primes_below`: takes `n : i32`, returns an `ArrayList(i32)` of the primes below `n`, ascending
    (empty when `n` is 2 or less). Trial division is fine.
20. `mean`: takes `xs : &ArrayList(i32)`, returns the average of its elements as `f64` (0.0 for an empty
    list).
21. `bit_mix`: takes `a : u32` and `b : u32`, returns a `u32`: `((a AND b) OR (a shifted left by 3))
    XOR (b shifted right by 1)`, with the bitwise operators.
22. `Stack`: a generic struct type `Stack(T)` with one field `items : ArrayList(T)` and three methods:
    `push` (takes `&mut Self` and an `x : T`, returns `unit`), `pop` (takes `&mut Self`, returns the last
    pushed element as `Option(T)`, none when empty) and `len` (takes `&Self`, returns `usize`).
23. `apply_n`: takes a function value `f` (a closure from `i32` to `i32`, possibly capturing local
    variables), an `i32` `x` and an `i32` `n`; returns `f` applied `n` times to `x` (`x` when `n` is 0).
24. `find_even`: takes `xs : &ArrayList(i32)`, returns the first even element as `Option(i32)` (none if
    there is none).
25. `div_chain`: uses the `DivError` of item 17. Takes three `i32` `a`, `b`, `c` and returns
    `Result(i32, DivError)`: `(a / b) / c`, or `.Err(.ByZero)` if `b` or `c` is zero. Write a helper
    that divides two `i32`s and returns a `Result`, and use it for both divisions.
26. `repeat_join`: takes `word : &str` and `n : usize`, returns an owned `String` holding `word` `n`
    times separated by `-` (the empty string for 0).
27. `count_pairs`: takes `xs : &ArrayList(i32)` and `target : i32`, returns (as `i32`) the number of index
    pairs `i < j` with `xs[i] + xs[j] == target`.
28. `show_twice`: needs a trait `Describe` with a method `describe` (takes `&Self`, returns `String`) and
    two structs implementing it: `Dog` with a `String` field `name` (describes as `dog <name>`) and `Cat`
    with an `i32` field `lives` (`cat <lives>`). `show_twice` is generic over any `T` that implements
    `Describe`, takes `x : &T` and returns a `String`: the description, a space, the description again.
29. `swap_at`: takes `xs : &mut ArrayList(i32)`, `i : usize` and `j : usize`, swaps those two elements
    in place and returns `unit`.

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");

// ---- your code ----
```

Other `import(...)` lines of your own are fine. The harness calls your items like this (every result is
printed with `println`):

```yo ignore
add3(i32(1), i32(2), i32(3))            announce(i32(7))             poly(i32(2))
is_leap(i32(1900))                      classify(i32(-4))            first_over(&xs, i32(4))
digit_sum(i32(1234))                    fib(i32(50))                 widen_sum(u8(255), u32(4000000000), i64(-5))
r := Rect(w : i32(3), h : i32(4));  s := Square(side : i32(5));  r.area();  total_area(&r, &s)
largest(i32(3), i32(9));  largest(usize(7), usize(2));  largest(u8(5), u8(5))
q := swap_pair(Pair(i32)(first : i32(1), second : i32(2)));  q.first;  Pair(bool)(first : true, second : false)
swap_vals(&mut a, &mut b)               incr_all(&mut xs)            m := min_max(&xs);  m.lo;  m.hi
shape_area(&Shape.Circle(r : i32(2)));  shape_area(&Shape.Rectangle(w : i32(3), h : i32(5)));  shape_area(&Shape.Empty)
match(safe_div_sum(i32(12), i32(0), i32(4)), .Ok(v) => ..., .Err(.ByZero) => ...)
word_count(&a)                          // a : String
primes_below(i32(30))                   mean(&xs)                    bit_mix(u32(12), u32(10))
mut(s) := Stack(i32)(items : ArrayList(i32).new());  s.push(i32(4));  s.pop();  s.len()
apply_n(x => (x * i32(2)), i32(1), i32(5))     // also a closure capturing a local
find_even(&xs)                          // matched with .Some(v) / .None
div_chain(i32(100), i32(5), i32(2))     // matched like item 17
repeat_join("ab", usize(3))             count_pairs(&xs, i32(6))
d := Dog(name : `rex`);  c := Cat(lives : i32(9));  show_twice(&d);  show_twice(&c)
swap_at(&mut xs, usize(0), usize(2))
```
