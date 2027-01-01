# Formal Verification

A **contract** states in the code what a function needs and what it gives back. Yo checks contracts while the
program runs, and a clause that is false stops the program. `yo check --report` also tries to prove each check, and
says which ones hold for every input. A proved check still runs.

This page has two parts. The [guide](#guide-from-a-contract-to-a-proof) builds one small program step by step, and most
programs need no more than that. The reference, from [What is proved](#what-is-proved) on, has the rules of every
feature. Each of its sections begins by saying when you need it.

## Guide: from a contract to a proof

### Step 1: write a contract

A tank holds some water, and somebody takes a part of it. `take` says what is left:

```yo
{ println } :: import("std/fmt");

// What is left of `level` after `want` is taken out.
take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

main :: (fn() -> unit)({
  println(take(u32(10), u32(3)));
});
export(main);
```

- `requires(want <= level)` is what the function needs: nobody takes more than there is. The caller has to see to it.
- `ensures(r <= level)` is what the function gives back. `r` is the result: the name comes from `-> (r : u32)`.

Each is a **clause**, and its condition is ordinary code of type `bool`. Save the program as `src/tank.yo`.
`yo compile src/tank.yo -o tank` builds it, and `./tank` prints `7`.

### Step 2: run it

The clauses are checked while the program runs, and no flag is needed: a `requires` when the function is entered, an
`ensures` when it returns. Ask for more than the tank holds, `take(u32(3), u32(10))`, and the program stops:

```text
requires failed: want <= level (at src/tank.yo:5:45)
```

That is a mistake of the caller. Now put one into the function: call `take(u32(10), u32(3))` again, and write
`level + want` in the body.

```text
ensures failed: r <= level (at src/tank.yo:5:66)
```

This time the function is wrong. The message names the clause, so you know on which side to look. A test that runs into
a false clause fails too.

### Step 3: ask what is proved

A run checks the numbers of that run. `--report` asks the compiler to prove each check for all numbers. With the program
of step 1 again:

```text
$ yo check src/tank.yo --report
src/tank.yo:5:45: take: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:5:66: take: ensures: proved
src/tank.yo:6:9: take: overflow: proved
src/tank.yo:9:11: main: requires of take: proved
contracts: 4 check(s): 3 proved (set c9d5f73a), 1 not proved; every check still runs
```

(Progress lines that begin with `check:` come first. They are left out on this page.) There is one line for each check: the
place, the function, what is checked, and the answer. The last line is the summary.

- `take: requires: runs`. Any code may call `take` with any numbers, so nobody can prove this check inside `take`. The line of a
  function's own `requires` always says `runs`.
- `take: ensures: proved`. There are no numbers for which `take` returns more than `level`.
- `take: overflow: proved`. You did not write this check. Yo checks that every subtraction of unsigned numbers stays at zero
  or above, and here `want <= level` makes sure of it. Without the `requires` this line says `runs`.
- `main: requires of take: proved`. This is the `requires` of `take` again, asked at the place of the call, where the numbers
  are known.

For the call `take(u32(3), u32(10))` of step 2 the last line is:

```text
src/tank.yo:9:11: main: requires of take: runs (no proof was found)
```

`runs` means that the compiler has found no proof, and that the check is made when the program gets there. It is not an
error, and the exit code stays 0. Here the check is false. Step 6 shows one that is true.

### Step 4: say what a loop keeps

`serve` gives several people the same amount, as long as it lasts, and returns what they got together:

```yo
{ println } :: import("std/fmt");

take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

// What `people` get together when each takes `want`, as long as it lasts.
serve :: (fn(level : u32, want : u32, people : u32, ensures(r <= level)) -> (r : u32))({
  mut(left) := level;
  mut(given) := u32(0);
  mut(i) := u32(0);
  while(i < people, {
    if(want <= left, {
      left = take(left, want);
      given = (given + want);
    });
    i = (i + u32(1));
  });
  given
});

main :: (fn() -> unit)({
  println(serve(u32(10), u32(3), u32(5)));
});
export(main);
```

```text
src/tank.yo:8:63: serve: ensures: runs (no proof was found; the prover does not know what a loop does)
src/tank.yo:14:14: serve: requires of take: proved
src/tank.yo:15:22: serve: overflow: runs (no proof was found; the prover does not know what a loop does)
src/tank.yo:17:12: serve: overflow: proved
contracts: 7 check(s): 4 proved (set b4c99c40), 3 not proved; every check still runs
```

(The lines of `take` are the same as before.) The call of `take` is proved, because `if(want <= left, …)` stands in front of
it. The addition to `i` is too, because the prover knows a counter when it sees one. The `ensures` and the addition to
`given` are not: the prover does not follow the turns of a loop one by one. You have to tell it what is true before every
turn. Such a condition is an **invariant**. Here, no more was given than is gone from the tank:

```yo
// What `people` get together when each takes `want`, as long as it lasts.
serve :: (fn(level : u32, want : u32, people : u32, ensures(r <= level)) -> (r : u32))({
  mut(left) := level;
  mut(given) := u32(0);
  mut(i) := u32(0);
  while(
    i < people,
    invariant(given <= (level - left)),
    decreases(people - i),
    {
      if(want <= left, {
        left = take(left, want);
        given = (given + want);
      });
      i = (i + u32(1));
    }
  );
  given
});
```

```text
src/tank.yo:8: loop-decreases: cannot run (nothing checks it at run time, and no command proves it in this release)
src/tank.yo:8:63: serve: ensures: proved
src/tank.yo:14:21: serve: invariant: proved
src/tank.yo:14:31: serve: overflow: proved
src/tank.yo:18:16: serve: requires of take: proved
src/tank.yo:19:24: serve: overflow: proved
src/tank.yo:21:14: serve: overflow: proved
contracts: 9 check(s): 8 proved (set 8f41f746), 1 not proved; every check still runs; 1 clause(s) unchecked
```

- `invariant(given <= (level - left))` is checked when the program first gets to the loop and again after each turn. The prover
  uses it for what is in the loop and after it: when `given` is at most `level - left`, it is at most `level`, and that is
  the `ensures`. To find an invariant, take what the `ensures` says of the result, and say it of the variables half-way
  through the loop.
- `decreases(people - i)` says why the loop ends: this number gets smaller on every turn, and it cannot go below zero. It is
  a note for the reader. It never runs and no command proves it, so its line says `cannot run`, and the summary
  counts it as `unchecked`. You may leave it out.

### Step 5: keep a property of a struct

A tank never holds more than its size. A clause belongs to a function or a loop, not to a type, so write the property as a
method, here `ok`, and name it in the clauses of the other methods:

```yo
{ println } :: import("std/fmt");

take :: (
  fn(level : u32, want : u32, requires(want <= level), ensures(r <= level)) -> (r : u32)
)(level - want);

Tank :: struct(_level : u32, _size : u32);
impl(
  Tank,
  // The property: a tank never holds more than its size.
  ok : (fn(self : &Self) -> bool)(self._level <= self._size),
  full : (fn(size : u32, ensures(r.ok())) -> (r : Self))(Self(_level : size, _size : size)),
  draw : (
    fn(self : &mut Self, want : u32, requires(self.ok()), requires(want <= self._level), ensures(self.ok())) -> unit
  )({
    self._level = take(self._level, want);
  }),
  // How much fits in before the tank is full.
  room : (fn(self : &Self, requires(self.ok())) -> u32)(self._size - self._level)
);

main :: (fn() -> unit)({
  mut(tank) := Tank.full(u32(10));
  tank.draw(u32(3));
  println(tank.room());
});
export(main);
```

- A function that makes a value ensures the property (`full`).
- A method that changes the value requires it and ensures it again (`draw`).
- A method that relies on the property requires it (`room`).
- `_level` and `_size` begin with `_`, so they are [private](./DATA_TYPES.md#private-members): only this file and the files
  beside it can write them and break the property.

```text
src/tank.yo:12:35: Tank.full: ensures: proved
src/tank.yo:14:51: Tank.draw: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:14:73: Tank.draw: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:14:102: Tank.draw: ensures: proved
src/tank.yo:16:19: Tank.draw: requires of take: proved
src/tank.yo:19:41: Tank.room: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:19:68: Tank.room: overflow: proved
src/tank.yo:24:7: main: requires of draw: proved
src/tank.yo:24:7: main: requires of draw: proved
src/tank.yo:25:15: main: requires of room: proved
contracts: 13 check(s): 9 proved (set b5181c06), 4 not proved; every check still runs
```

`draw` keeps the property for every tank and every `want`, and `main` uses the tank as it should. Look at the
subtraction in `room`: it is proved because of `requires(self.ok())`. Leave that clause out, and the line becomes

```text
src/tank.yo:19:47: room: overflow: runs (no proof was found)
```

(A method without a clause is listed by its bare name.) The subtraction is as safe as before, but the property is written nowhere where the prover looks for it. To write down what
you know is what most often turns `runs` into `proved`.

### Step 6: when a check is not proved

`share` divides the water among some people. Together they never get more than there is:

```yo
{ println } :: import("std/fmt");

// What each of `people` gets when the level is shared out.
share :: (
  fn(level : u32, people : u32, requires(people > u32(0)), ensures((r * people) <= level)) -> (r : u32)
)(level / people);

main :: (fn() -> unit)({
  println(share(u32(10), u32(3)));
});
export(main);
```

```text
src/tank.yo:5:49: share: requires: runs (it is checked at the function's entry, for every caller)
src/tank.yo:5:71: share: overflow: runs (no proof was found)
src/tank.yo:5:81: share: ensures: runs (no proof was found)
src/tank.yo:6:9: share: division: proved
src/tank.yo:9:11: main: requires of share: proved
contracts: 5 check(s): 2 proved (set 84c42b96), 3 not proved; every check still runs
```

The `ensures` is true, and it is not proved. Neither is the multiplication in it, which is a check like any other. There
are three reasons for `runs`, and each asks for something else:

| The check is | What to do |
| --- | --- |
| false for some input | Run the program or its tests with such an input. The check stops it and names the clause. Repair the code or the clause |
| true, because of something that is written nowhere | Write it down: an `if` before the call, a `requires`, an `invariant`, or an `ensures` on the function that the value comes from (steps 4 and 5) |
| true, and the prover does not follow the reason | Leave it. It runs at every call, and it stops the program if you were wrong after all |

Here it is the third: the prover does not follow a product of two variables. The clause stays as it is. When the callers
need only a part of it, state that part as a clause of its own. With `ensures(r <= level)` added, the report has one
more line:

```text
src/tank.yo:5:102: share: ensures: proved
```

[What is proved](#what-is-proved) lists what the prover follows without help and what it does not follow.

### Step 7: know what a proof does not say

`proved` says one thing: whenever the program gets to this check, the check holds. It does **not** say

- **that the clause says what you meant.** `ensures(r <= level)` is also true of a `take` that always returns 0;
- **that the function returns.** A loop may go on for ever. A check that `runs`, a `panic` or an allocation that fails
  may stop the program before the function returns;
- **anything about another thread, or about the result of a C function.** The prover assumes nothing there;
- **that `unsafe(...)` code and C code keep their promises.** A proof relies on [five of them](#what-is-proved), such as that
  nobody writes to memory that was freed;
- **that the compiler makes no mistake.** A small [proof kernel](#checking-a-lean-proof-yo-kernel-check) checks every proof. Nothing checks the step
  that turns your code into the statement to prove, and nothing proves the machine code.

## What is proved

You need this section when a line of the report is not clear to you, and before you rely on a proof.

`--report` makes `yo check`, `yo compile` and `yo build` try to prove every check
that a function of the package runs: its `ensures`, the `requires` of each call it
makes, the `invariant`s of its loops, its `assert`s, and the guards the compiler adds (an index in bounds, an
operation that does not overflow, a divisor that is not zero, a shift count in range).
A conversion to a narrower integer has no check and no line: `u8(n)` keeps the low bits.
State the range in a clause where it matters.

**The program is the same with and without `--report`.** A proved check still runs.

Each check has one line and one of four statuses ([the guide](#step-3-ask-what-is-proved) shows whole reports):

| Status | Meaning |
| --- | --- |
| `proved` | the compiler found a proof, and the [proof kernel](#checking-a-lean-proof-yo-kernel-check) in this process accepted it for exactly this check |
| `runs` | the check runs and is not proved; the text in parentheses says why |
| `nothing to prove` | a `requires` that is true whatever the arguments are, so it says nothing of the call. The `requires` of a map's `index` is one: a missing key is a panic inside `index`, and no check |
| `cannot run` | nothing checks the clause at run time ([What runs and what is counted](#what-runs-and-what-is-counted)), and no command proves it |

A `panic` that a function calls is no check and has no line. An `unwrap` or an `expect`
has one: `requires of unwrap`. No line stands for a function whose body the compiler does not hand to the prover:
its checks run, and the summary does not count them. The checks of a body that
suspends (`io.async`, `gen`, `coro`) are among them. Its own locals keep their values over an
`await` or a `yield`; what an `await` gives is any value to the prover. A coroutine's
`accepts` is listed as a `requires`, and `yields` and `completes` as an `ensures`.
A `logic` function and a `lemma` have no lines for their bodies either, because they never run.
A generic function has none when nothing in the files of the command uses it, and the summary
does not count it: check it together with a file that calls it.

A `proved` line says that this check never fails. It does not say that the function returns:
a line with `runs`, a `panic`, an allocation that fails and a loop that does not end can each
stop it. Where a `panic` stands because the place cannot be reached, write
`assert(false, "why")` there. It has a line, and the line is `proved` when no call gets there.

A proof is about one call in one thread. The prover takes nothing for granted about a value
that another thread may write, such as an atomic or what a `Mutex` guards, and it believes
nothing of a C function's result. State what you need there as a check that runs.

A proof takes almost nothing from `unsafe(...)` code on trust about names. Such code may keep a pointer in a private
field or a global, make two `&mut` of one place, or copy a `&mut` out of memory and write through it later: after
a call that may do so, the prover knows nothing of any place whose address was ever taken. An allocator is such code: one that is given as
`alloc : .Some(a)`, or the root module's `global_allocator`, runs at each creation and at each release of a block. So are
the initializer of a `thread_local`, which runs at the first use on each thread, and a name of a C header, which may be a macro. A proof does rest
on five promises that every `unsafe(...)` makes, and so does each C function and each `asm` it calls. Where one is broken, a
`proved` line can be wrong:

- it writes only memory that is alive, and inside the value or the block that the pointer was made for. A local that has
  gone out of scope is not alive, and neither is a block that was freed. A `::` constant is never written;
- a value it makes is a value of its type: a `bool` is `true` or `false`, an enum is one of its variants, a reference points at
  a value of its type, a slice has as many elements as it says, and what a `Box` or an `Rc` owns is a block of the heap;
- it writes nothing that another thread reads or writes at the same time, unless an atomic or a lock orders the two;
- a signal handler writes nothing that the code it interrupts keeps, except through an atomic;
- while a function that was given a `&T` runs, nobody writes that place by another way, except what lies in an `UnsafeCell`
  ([Memory safety](MEMORY_SAFETY.md)). This is the one promise about names. Code without `unsafe(...)` cannot break it.

`runs` says nothing against the code. The search for a proof is incomplete, and a
fact that is true but written in no clause is unknown to it: a private field that a
module always keeps below 64 is one. Writing that fact as a `requires`, or as the
`ensures` of the function that gives the value, is often what lets the check be
proved. For a loop it is an `invariant` that runs: the checks in the loop and after it
may use it. The invariant itself has one line. It is `proved` when it is proved on entry
and again after a turn, by every way back to the head; otherwise the line says which of
these has no proof. No verdict is an error, and none changes the exit code.

So write the plain program first, and add a clause where a line says `runs`. The prover needs
no help with these:

- `+`, `-` and comparisons of integers of every width, conversions between the widths, and a
  product with a constant (`n * i32(60)`);
- `/` and `%` by a constant: `((t / u32(60)) * u32(60)) + (t % u32(60))` is `t`, and `x % i32(7)` of a
  signed `x` is between -6 and 6. By a variable, it knows that `i % n` is below `n` and that `a / n` is at most `a`, for
  unsigned numbers;
- the condition of each `if`, `cond`, `match` and `while` on the way to a check, with its `&&`
  and `||`, and what an early `return` leaves out;
- the length of a list that nothing writes to, an index from `for(xs.indices(), i => …)`, and a
  counter that goes up by 1 while it is below a bound: it never passes the bound.

A value that a loop builds up, such as a sum or the best element so far, needs an `invariant`
that says how large it can be after each turn: `invariant(sum <= (u32(i) * u32(255)))`.

These are the common things the prover does not follow, and a row names the ones it met:
what a loop changes and no `invariant` says, a raw pointer, a call through a function value, a recursive or a
long callee, memory that was written through a reference, and a product of two variables.

An extra branch that returns some value where "this cannot happen" does get the check behind
it proved, and it turns a mistake into a wrong answer. Write the clause that says why it cannot happen, or a `panic`.

A call that may write through a raw pointer, `out.push(x)` for one, may have changed what any
reference points at, the length of a list behind a `&ArrayList(T)` included. A loop that tests
`i < xs.len()` on every turn learns the length again, so `out.push(xs(i))` in it is proved. A loop
that keeps the length in a local, `n := xs.len()`, does not. The length of a slice is a part
of the reference itself and stays known, so there read through `xs.as_slice()`:

```yo
{ ArrayList } :: import("std/collections/array-list");

copy_into :: (fn(xs : &ArrayList(u8), out : &mut ArrayList(u8)) -> unit)({
  bytes := xs.as_slice();
  n := bytes.len();
  mut(i) := usize(0);
  while(i < n, i = (i + usize(1)), {
    out.push(bytes(i));
  });
});
```

A function's own `requires` is always `runs`: any caller can break it. The same
clause is a check of its own at each call, named `requires of <callee>`, and there it
can be proved. An `ensures` has a line for each way out of the function. A generic
function has its lines once for each instance whose checks differ.

- `--explain <function>` prints that function's checks alone, with the contracted
  functions whose bodies a proof read.
- `--format json` prints one object: `summary` (`checks`, `proved`,
  `nothing_to_prove`, `set`, `unchecked`, `not_proving`) and `checks`, an array with the fields `at`,
  `function`, `instance`, `kind`, `callee`, `status`, `why`, `unknown`, `through`
  and `obligation`, the hash of what the prover was asked. Several hashes are joined with `+`, and it is `null`
  where the prover was not asked.

Both are flags of `yo check`. `yo compile --report` and `yo build --report` print the same
lines as `yo check --report`, one for each check, and the summary. `yo build` prints one
list and one summary for all its artifacts, and counts a check two artifacts share once.

The `set` in the summary names the set of proved checks. It is a hash of their
positions in the package and of what each states, so the same source, compiler and
target give the same one on every machine. No verdict depends on time: each limit of
the search is a number of steps.

`yo test` proves nothing and runs every check. `yo test --prove-checks` proves the
checks of the test program first and fails a test in which a proved check fails. Such a
failure is a fault in the compiler, never in the test.

## What runs and what is counted

You need this section when a command prints `unchecked`, or when it matters at which moment a clause is checked.

Every command type-checks every clause. Each `requires` is asserted at entry and each `ensures` at every exit, in
every build. A run-time `ensures` is checked on every exit: on the body's
value and on each `return(...)` that leaves the function (a `return` inside a
nested function or closure literal leaves that literal and is not one of
them). A `return(...)` that `try(...)` puts in the body counts as written
there. These are all of a function's exits ([One kind of exit](#one-kind-of-exit)).
The check runs after the drops of the body's own locals and before those of the
parameters, so a clause holds of what the caller finds, whatever a local's
`Drop` writes. A coroutine's `completes` is checked in the same order.
A body whose every path returns never reaches its end, so it has no value to
check: its `return`s are its only exits. A function that returns a reference
(`-> (r : &T)`, `-> (r : &mut T)`) is checked the same way: `r` is the
reference it returns, so a clause reads the value through it (`r.* > 0`), and
a clause may read the parameters the result points into.

A clause that names only compile-time values (`generic` binders, `comptime`
parameters, `::` constants) has no run-time value to check: it is decided when
the call is compiled (E1109). `false` refuses the call, and `true` leaves no
check in that instance.

A clause that cannot run never becomes an assert: one that quantifies
(`forall`, `exists`), uses `==>` or a std/spec ghost collection (`seq_*`,
`seq_of`, `ms_*`, `set_*`, `str_bytes`), uses `distinct`, or calls a `logic`
function, a refined parameter's predicate among them. Nor does anything that
never runs: a `law`, a `lemma`, a recursive `logic` function's termination, a
`decreases` measure, and an impl's contract against its
trait's. A `requires` that cannot run is counted at each call of its function,
not at the function: a function that nothing calls adds nothing. An `assert` in a body follows the same rule, and one that
reads a ghost name cannot run either. Each of these is type-checked, and the run counts it and
names the first five by function (file and line) and clause, an `assert` by its own place and
the reason too:

```text
contracts: 3 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/table.yo:12 ensures#0
  fn@src/table.yo:40 decreases
  law@src/table.yo:58:1 law
```

This report is printed once per run, after everything else, and only when the
count is not zero. A command counts the clauses of the modules it reads as its
own:

| Command | Counts |
| --- | --- |
| `yo check <file\|dir>` | each file it checks |
| `yo compile <entry>` | its entry file |
| `yo build` | every module of the package it builds: each module under the package root (the directory of the nearest `yo.toml`) that is not std, not a dependency, and not inside a nested package with its own `yo.toml`; a clause two artifacts share is counted once |

A module no command reads as its own (std, a dependency) asserts its clauses
that run and counts none. A test file (`*.test.yo`) is run: under `check`,
`compile` and `build` only its `law`, `lemma` and `logic` definitions are
counted. A function whose body did not type-check when its module loaded
fails the run (`the body did not load`), contracted or not.

## Automatic checks

You need nothing for these checks: they are in every function, with or without a contract, and the report lists them
beside your clauses.

Every function checks what no contract asked for, at run time:

- every `+`, `-` and `*` on integers, and every negation: the result fits the type;
- every `/` and `%`: the divisor is non-zero;
- every `<<`/`>>`: the shift amount is within the operand width;
- every index: it is within the collection's bounds.

A failed check stops the program, contract or not:

```yo
// No contract, and still checked: a call with y = 0 stops at the division.
divide_bugged :: (fn(x : i32, y : i32) -> (r : i32))(x / y);
```

A `requires` is the way to say which inputs a function accepts: the caller
that passes `y = 0` to a `safe_div` with `requires(y != i32(0))` stops at the
entry assert, with the clause in the message, rather than at the division.

## Contracts

You need this section when you write `requires` and `ensures`: it says what a clause may name, where it may stand, and
what a caller may take from it.

Contracts are builtin calls in the function signature. The return value
is named by the label in `-> (name : T)` — there is no magic `result`
identifier.

```yo
abs_i32 :: (fn(x : i32, requires(x >= i32(-2147483647)), ensures(r >= i32(0))) -> (r : i32))(
  if(x < i32(0), i32(0) - x, x)
);

safe_div :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(r == (x / y))) -> (r : i32))(
  x / y
);
```

`abs_i32` needs its `requires`: `i32(0) - x` has no non-negative result at
`x = i32(-2147483648)`. Without the precondition a call there fails the
`ensures` assert at the return.

A clause has a few words that other code does not have:

| Word | Meaning |
| --- | --- |
| `old(e)` | the value of `e` when the function was entered |
| `P ==> Q` | `Q` holds whenever `P` does |
| `forall(x : T, P)`, `exists(x : T, P)` | `P` holds for every `x` of the type, or for at least one |
| `logic(...)`, `lemma(...)`, `ghost(...)` | a function, a proof and a statement for clauses and proofs alone ([Lemmas](#lemmas-proofs-by-induction)). None of them is in the compiled program, and this page calls such code **ghost** code |

A clause with `old` runs. One that uses any of the others does not
([What runs and what is counted](#what-runs-and-what-is-counted)).

As a specification a contract is **modular** (the Dafny model): each function is proved by itself, with the contracts of the functions that it calls.

| Site | `requires(P)` | `ensures(E)` |
| --- | --- | --- |
| The function's own file | **assumed** on entry | **proved** on every exit path |
| Any call site | **proved** under the caller's path condition | **assumed** after the call |

As a specification a caller reads the signature alone, never the callee's body. `--report` may use more: it can read the
body of a function that is called, and `--explain` names each one that a proof read.

A clause means what it means where it is **declared**, at every one of those
sites. It may name the function's parameters, its result label, its
`generic(...)` binders and those of the enclosing `impl`, `Self`, and whatever
the declaring module binds. A constant or a function of the same name in the
calling module, or in the module that implements the trait, is never read
instead, and a name the declaring scope does not bind is E0401.

A function declared by `extern(...)` or `c_include(...)` has no body, so it
carries no contract: a `requires`, `ensures`, `decreases` or `assumed()` there
is E0947, because nothing would check it. The Yo function that calls the
declaration inside `unsafe(...)` states the contract, and its `ensures` is
asserted at every return.

A function type is no better a place for one. Any function with the signature
is a value of the type, so nothing would check a clause on the type of a
parameter, a local, a field or an alias, or on `Fn(...)`: it is E0947 too.
State the clause on the function that is passed, or assert it where the value
is called:

```yo
apply :: (fn(f : (fn(d : i32) -> i32), n : i32, ensures(r > n)) -> (r : i32))(f(n));
```

What a call may change besides its result is its **frame**, and the frame
of a call is its `&mut` arguments: every other value the caller owns or
borrows keeps what it was before the call, because a value has one owner, so
a callee that is not passed it cannot reach it. Two kinds of place are the
exception. What a `Cell`, a `RefCell`, a `Mutex` or an atomic holds may change in any
call that can reach it, through a `&`, a handle such as `Rc`, or a module's
binding. A module's `mut` variable may change in any call.

**Editor integration.** The LSP shows a function's contracts on hover —
requires/ensures clauses, the return label, a `logic` or `lemma` marker
for spec-only functions.

### One condition per clause

You need this when a function has more than one condition, or when the compiler reports E0957 or E0959.

A clause states one thing: `requires(P)`, `ensures(E)`, a loop's `invariant(I)`,
a `where(T <: Tr)`, a `duck(T)`. Write a clause for each condition, one after
the other. They are a conjunction, checked in the order they are written, and a
failed check names the one that failed:

```yo
clamp :: (
  fn(x : i32, lo : i32, hi : i32, requires(lo <= hi), ensures(r >= lo), ensures(r <= hi)) -> (r : i32)
)(cond((x < lo) => lo, (x > hi) => hi, true => x));
```

A second item in a clause is E0957. `decreases(M1, M2)` is one measure, compared
lexicographically, so it is written once.

A clause changes nothing. A `requires`, `ensures`, `invariant` or `decreases`
that assigns a place bound outside it, or lends it `&mut`, is E0959: whether the
clause runs must not change what the program does. A local that the clause
declares may be written, and so may the locals of a function that it calls. An
`assert` is a statement, not a clause, and may write.

The compiler reads the clause itself, not the functions that the clause calls. A
function that writes a module's `mut` variable is accepted in a clause, and it
writes whenever the clause runs: call only functions that change nothing.

### A message on a `requires`

You need a message when the condition alone would not tell the caller what went wrong.

A `requires` that fails is the caller's mistake, so it may say what was asked.
Its second argument is its message, a `&str`, as in `assert(cond, msg)`:

```yo
{ ArrayList } :: import("std/collections/array-list");

// requires failed: xs.len() > usize(0): the average of nothing (at main.yo:4:56)
average :: (fn(xs : &ArrayList(i32), requires(xs.len() > usize(0), "the average of nothing")) -> i32)({
  mut(sum) := i32(0);
  for(xs, x => {
    sum = (sum + x.*);
  });
  sum / i32(xs.len())
});

// Each clause may carry its own, and a message may read the parameters.
pick :: (
  fn(lo : usize, hi : usize, why : &str, requires(lo < hi, why), requires(hi <= usize(64), "at most 64")) -> usize
)(lo + ((hi - lo) / usize(2)));
```

The report shows the condition and then the message. The message is evaluated
only when the check fails, and a proof does not read it. It may borrow a
parameter, but it may not move one: the body runs after the check and owns them.
A condition decided at compile time shows its message in E1109 when the text is
known there. An implementation that inherits a trait's `requires` inherits its
message too.

Only a `requires` carries a message. An `ensures`, an `invariant` or a
`decreases` that fails is the function's own bug, and its report is the clause.
A message there, and one on a condition that only a proof reads (it calls a
`logic` function, quantifies, or belongs to a `lemma`), are E0956.

### One kind of exit

You need this when a function returns from several places or can fail: its `ensures` is checked for every result, a
failure included.

A function leaves only through its own `return`, and `try(...)` is one: its
failure arm is a `return` written in the function's body. There is no other
way out, so a caller receives exactly the value the function returned, and
the `ensures` checked at each exit covers every value any caller can
receive.

That is why a failure is a `Result` value. The `ensures` describes the `Err`
like any other result, so a contract can say what a failure means, and a
wrong recovery fails the `ensures` at the `return` that hands it on:

```yo
Odd :: enum(Odd);
derive(Odd, Copy, Clone);

half :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q == (x / i32(2))), .Err(_) => ((x % i32(2)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)(
  cond(
    ((x % i32(2)) != i32(0)) => .Err(.Odd),
    true => .Ok(x / i32(2))
  )
);

// The first failure is passed on by `try`, a `return` in this body,
// so it owes this `ensures` too.
quarter :: (
  fn(
    x : i32,
    requires(x >= i32(0)),
    ensures(match(result, .Ok(q) => (q <= x), .Err(_) => ((x % i32(4)) != i32(0))))
  ) -> (result : Result(i32, Odd))
)({
  a := try(half(x));
  half(a)
});
```

It is also why a handler passed as a parameter cannot end its caller: a
handler is a value whose operations are called and return
([CAPABILITIES.md](./CAPABILITIES.md#handlers)). An operation that cannot
answer returns a `Result`, and the function passes it on with `try`, through
its own `return`. A `panic` ends the process and hands no value to anyone.

### Trait contracts (variance + inheritance)

You need a contract on a trait when every implementation has to keep the same promise. Code that calls through the
trait knows the contract of the trait and nothing else. So an implementation may ask for less than the trait does, and
may promise more, but never the other way round. That rule is called **variance**.

A trait method may carry contracts in its signature, and an `impl`
method may declare its own for the same method. The pair is checked
against each other at impl registration:

| Obligation | Direction | Why |
| --- | --- | --- |
| `trait.requires ⇒ impl.requires` | contravariant | a dispatch caller proves only the trait's precondition, so the impl may weaken it but never strengthen |
| `impl.ensures ⇒ trait.ensures` | covariant | the trait's promise is the floor, so the impl may strengthen it but never weaken |

```yo
ClampBound :: trait(
  get : (
    fn(self : Self, i : i32, requires(i >= i32(0)), ensures(result >= i)) -> (result : i32)
  )
);

// Sound: requires weakened to i >= -1, ensures strengthened to result == i.
get_impl :: (
  fn(self : i32, i : i32, requires(i >= i32(-1)), ensures(result == i)) -> (result : i32)
)(i);

impl(
  i32,
  ClampBound(
    get : get_impl
  )
);
```

An `impl` method written as a function literal and declaring **no**
contracts of its own **inherits** the trait method's — they are registered
onto the method value like declared ones, spelled with the method's own
parameter names and return label (the trait's i-th parameter is the method's
i-th). The method's body asserts them at run time like declared ones, on
entry and on every return, so a call through the trait, a `Dyn` or a generic
bound checks them too. A method written as an arrow function
(`(self, i) -> i`) and a trait's `?=` default inherit the same way, and so do the per-step clauses (`yields`,
`accepts`, `completes`), which run at the steps of the `gen` or `coro`
expression the method ends in. A named function bound to the member does not inherit: as
`get_impl` above, it declares the contract itself, and the variance
obligations check that contract against the trait's. Binding a named
function that declares none is an error (E0633), because nothing would check
the member's contract.
A method that states a clause inherits none. When it states a `requires` and
leaves out what the trait promises, an `ensures` or a per-step clause, that is
E0633 too: state the promise as well, or state nothing and inherit the whole
contract.
The impl's predicates must use the trait's parameter and label spellings; a
mismatch is an unbound name. Nothing compares the two contracts at run time,
so the variance obligations are counted `unchecked`; an impl that strengthens
the precondition breaks a dispatch caller that passes `i = 0` to the twin of
the example above.

### Observers: a contract about a handler's state

You need an observer when the contract of a trait speaks about something that the value holds inside, such as a count
that every `tick` raises by one.

A trait whose contract speaks about the state behind `self` names that state
through an **observer**: a member with a `self : &Self` receiver, no `&mut`
parameter, a result and no `requires` or `ensures`, which a clause of a member
of the same trait reads. A clause of a function bounded by the trait may read
an observer, and does not make one.

```yo
Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, requires(self.count() < i64(1000)), ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

impl(
  i64,
  Counter(
    count : (fn(self : &Self) -> i64)(self.*),
    tick : (fn(self : &mut Self) -> unit)({
      self.* = (self.* + i64(1));
    })
  )
);

twice :: (fn(c : &mut i64, requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) -> unit)({
  c.tick();
  c.tick();
});
```

- **On a concrete receiver an observer means its body** in that type's
  `impl`: `count` on `i64` is `self.*`, so a `tick` that adds two fails the
  `ensures` it inherits, and `twice`'s `ensures` follows from `tick`'s
  contract: `old(...)` reads the receiver before the first call.
- **Each implementation of an observer has a `logic` function's form**: one
  expression with a value on every path, with no loop, no assignment, no
  `return`, no `panic` and no `unsafe(...)`, that reads no module-level `mut`
  binding and calls only what a specification may call: operators, field
  reads, `logic` functions, the list reads `len`, `is_empty` and `get`,
  observers, and functions without a contract whose bodies pass the same
  check, transitively (E0637). That is what makes the observer
  a function of its receiver. A `&Self` member that no clause of the trait
  reads is not an observer, and its implementations are not restricted.
- **An observer runs**: a clause that reads one is asserted at run time like
  any other clause, whether the call is direct or through a generic bound.
- **Through a type variable or a trait object an observer is a function of
  the receiver**, and nothing else is known of it: equal receiver terms give
  equal values. The contract of a generic function that calls members follows from the members'
  contracts alone, for every implementation:

  ```yo
  twice :: (
    fn(generic(C : Type), c : &mut C, where(C <: Counter), requires(c.count() < i64(10)), ensures(c.count() == (old(c.count()) + i64(2)))) ->
      unit
  )({
    c.tick();
    c.tick();
  });
  ```

  A function that claims more (`+ 3` for two calls) fails its `ensures`. A
  contract-free member that no clause of its trait reads is not an observer.

### Generic functions

You need this when a function with a contract has `generic(...)` parameters, or takes a trait object.

A **generic** function's contracts are the Dafny modular model again: the
body answers for them once, for every `T`, and every call site owes the
`requires` and relies on the `ensures` at its concrete types. Each
specialization asserts the clauses at its own types. An instance's `Eq` need
be neither reflexive, as at `f64`, nor a function of its operands alone, as
through a shared cell, so a clause over `==` on `T` says what that instance
says.

```yo
pick :: (
  fn(generic(T : Type), flag : bool, a : T, b : T, where(T <: Eq(T)), ensures((result == a) || (result == b))) -> (result : T)
)(if(flag, a, b));

// pick's ensures compares two values of T and is asserted at i32 here; the
// caller's ensures follows from it.
caller :: (fn(ensures((r == i32(1)) || (r == i32(2)))) -> (r : i32))(
  pick(true, i32(1), i32(2))
);
```

A caller that violates the generic's `requires` (passing `flag = false`
to a `requires(flag)` callee) fails the callee's entry assert.

Inside the generic body, a method its bound provides is the trait's member,
the same for every instantiation, and a call of one owes the member's
`requires` and relies on its `ensures`. No implementation is read; each
`impl` answers for its own body. A call on a trait object (`&Dyn(Tr)`,
`&mut Dyn(Tr)`), whose value is opaque, is the same call:

```yo
Clock :: trait(
  now : (fn(self : &Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);

deadline :: (
  fn(generic(C : Type), clock : &C, floor : i64, where(C <: Clock), requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64)
)(clock.now(floor));

deadline_dyn :: (fn(clock : &Dyn(Clock), floor : i64, requires(floor >= i64(0)), ensures(d >= i64(0))) -> (d : i64))(
  clock.now(floor)
);
```

A body that claims more than the member's `ensures` gives, or calls it
outside its `requires`, is wrong whatever the implementation.

A generic function's clause is evaluated at the function's own types. One
that does not evaluate there (it reads a member no bound of the type
variable provides) is an error.

### Pure functions in specs

You need this when a clause should call a function of yours, such as `sq(x)`, in place of a longer formula.

A function with no contracts, which changes none of its arguments and calls no
function with a contract, is transparent: a spec may call it, and the call
means its body. So `ensures(r == sq(x))` holds for `r = x * x` with
`sq :: (fn(x : i32) -> i32)(x * x)`, without restating `sq` as a `logic`
function, and the clause runs. A recursive one is transparent only with
`decreases(...)`, so its definition terminates.

## Loops and recursion

You need the clauses of this section for code that repeats. The prover does not follow the turns of a loop or the
calls of a recursive function one by one, so a clause has to say what each of them keeps.

### Loop invariants

You need an invariant when a check in the loop or after it depends on what the turns did. [Step 4 of the
guide](#step-4-say-what-a-loop-keeps) shows one; these are the rules.

A `while` loop states what it keeps true with an invariant. A loop's clauses are
arguments in its head, between the condition and the body: an `invariant(P)`
for each condition, and `decreases(M)` may follow them with one measure:

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0)),
    requires(n <= i32(1000)),
    ensures(r == ((n * (n + i32(1))) / i32(2)))
  ) -> (r : i32)
)({
  mut(i) := i32(0);
  mut(acc) := i32(0);
  while(
    i < n,
    invariant(i >= i32(0)),
    invariant(i <= n),
    invariant(acc == ((i * (i + i32(1))) / i32(2))),
    decreases(n - i),
    {
      i = (i + i32(1));
      acc = (acc + i);
    }
  );
  acc
});
```

The head has one shape, `while(cond, [step,] [invariant(P),]...
[decreases(M),] body)`: an `invariant` for each condition, then `decreases` at
most once, and the body is the last argument. A clause is not
a statement: an `invariant(...)` or a loop's `decreases(...)` inside a body
is a compile error that shows the head form. A `while` with a step takes its
clauses after the step.
`yo fmt` keeps a head written on one line on one line, and writes a head
that is broken across lines with one argument per line.

The invariant holds on entry and after every turn. After the loop, all that
is known of the variables the body assigns, here `i` and `acc`, is
`invariant && !(i < n)`. A variable the loop never assigns, such as `n`,
keeps its facts. So the invariant must state everything the post-condition
needs about the loop's variables: `i <= n` is what turns `!(i < n)` into
`i == n`.

`decreases(n - i)` states that the loop ends: the measure is non-negative
and drops on every turn. The `n <= i32(1000)` bound is part of the claim:
without it `acc` can overflow. The measure does not run: it is type-checked
and counted `unchecked`
([What runs and what is counted](#what-runs-and-what-is-counted)).

An invariant that can run is checked at the head of the loop, each time the
loop gets there: on entry, before the condition is tested, and after every
turn. A failure ends the process with the clause that is false:

```text
invariant failed: i <= n (at sum.yo:14:17)
```

| Where a turn goes | What is checked |
| --- | --- |
| to its end | the step runs, then the invariant is checked, then the condition is tested |
| `continue` | the same: the step, then the check |
| out, by `break`, `return` or a `try` that leaves | nothing: a loop that is left does not owe its invariant |

A loop that takes no turn is checked once, on entry, and a loop that ends
because its condition is false was checked just before that test. The check
reads the loop's variables where they stand; it moves nothing and keeps no
borrow. `old(e)` in an invariant is the value of `e` when the function (the
closure, or the body of a generator or a coroutine) that holds the loop began.
The same holds in an `io.async`, `gen` or `coro` body: the check runs when the
loop gets to its head, whichever step or resume that is in. A
`while(comptime(c), …)` is checked at the same places of the turns it is
written out as.

### Verified `for` loops: `produced`

You need `produced` when the invariant of a `for` speaks about the elements that the loop has taken so far.

A `for` over an `ArrayList` variable reads like a `while` over a ghost
index. Its `invariant(...)` clause is written in the head, between the
source and the binder, and `produced(xs)` in it names the elements consumed
so far: `xs` cut at that index, as in Creusot. The copy loop needs no index
of its own:

```yo
{ ArrayList } :: import("std/collections/array-list");

copy :: (fn(xs : &ArrayList(i32), ensures(seq_of(r) == seq_of(xs.*))) -> (r : ArrayList(i32)))({
  mut(out) := ArrayList(i32).new();
  for(xs, invariant(out == produced(xs.*)), x => {
    out.push(x.*);
  });
  out
});
```

std's `push` states the element it appends and that the old ones stay
([Sequences over lists](#sequences-over-lists-seq_of)), which is exactly what the invariant needs.

`produced(xs).len() <= xs.len()` is an implicit invariant. `break` exits
with the state at the break. `continue` still consumes the element, so the
invariant holds with one more element produced. The invariant is optional
(an `ensures` that needs a fact about what the loop built still needs the
invariant that states it). `invariant(...)` is the one clause a `for`
takes, as often as it needs: it owes no measure, and `decreases(...)` in its head is a compile
error. The clause is typed with the binder's names in scope, so it may name
what `x =>` binds; a name in it that the binder and the enclosing scope both
bind is E0949, and the fix is to rename one of them. An invariant that can run
is checked before each element is taken, the last time included, when there is
none left. One that names what the binder binds is checked at the start of each
turn, about that turn's element, and not at the end, where there is no element.
Lend a list that you own, `for(&xs, x => …)`, and read the element as `x.*`: there `for(xs, …)` moves
the list into the loop, so `produced(xs)` in its clause is E0901.

### Lexicographic measures

You need a measure of several parts when a recursive call makes one number smaller and another one larger.

`decreases(M1, M2, ...)` is a lexicographic measure (ATS's `.<m, n>.`): each
recursive call must lower `M1`, or keep `M1` and lower `M2`, and so on.
Every component must be a non-negative integer on entry. It proves recursions
no single measure can, such as a call that lowers `i` while it resets `j`:

```yo
walk :: (fn(i : u32, j : u32, decreases(i, j)) -> u32)(
  cond(
    ((i == u32(0)) && (j == u32(0))) => u32(0),
    (j == u32(0)) => walk(i - u32(1), u32(100)),
    true => walk(i, j - u32(1))
  )
);
```

A `while` loop's `decreases(M)` takes one measure.

### Mutual recursion

You need this when two or more functions call each other and you want to state that they end.

Mutually recursive functions terminate when every member carries
`decreases(M)` and every call **from one of them to another** proves the
callee's measure at the actuals strictly below the caller's current
measure — one shared well-founded domain (lexicographic measures included, when every member's measure has the same components). An edge without a
decrease (passing `n` unchanged) breaks the claim:

```yo
is_even :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), true, is_odd(n - i32(1)))
);
is_odd :: (fn(n : i32, requires(n >= i32(0)), decreases(n)) -> (r : bool))(
  if(n == i32(0), false, is_even(n - i32(1)))
);
```

## Specifications that only a proof reads

Most programs need nothing from this section. It is for claims that no run can check, such as one about every element of a list, and for the
code that helps to prove them. These forms are type-checked and do not run, and the commands count them as `unchecked`. `--report` proves only checks
that run. A lemma, a law and a clause that cannot run are proved nowhere but in the compiler's own CI, over std and the
language's tests. So in your program they are statements that the compiler reads and does not confirm.

Where a section says what a proof owes, it says what the clause means.

### Lemmas: proofs by induction

You need a lemma when a claim about a recursive function is true for every size, and the reason is an induction over
that size.

A property of a recursive `logic` function that needs induction, such as "two
lists that agree on `[0, n)` have the same members there", is stated once as a
**lemma**, `lemma(...)`: a function that returns `unit` and carries an
`ensures` (ATS's `prfun`, Dafny's `lemma`).

```yo
member :: logic(
  (fn(xs : &ArrayList(i32), n : usize, v : i32, decreases(n)) -> bool)(
    cond(
      (n == usize(0)) => false,
      true => (member(xs, n - usize(1), v) || (xs(n - usize(1)) == v))
    )
  )
);

member_frame :: lemma(
  (
    fn(
      a : &ArrayList(i32),
      b : &ArrayList(i32),
      n : usize,
      v : i32,
      requires(n <= a.len()),
      requires(n <= b.len()),
      requires(forall(i : usize, (i < n) ==> (a(i) == b(i)))),
      ensures(member(a, n, v) == member(b, n, v)),
      decreases(n)
    ) -> unit
  )(
    cond(
      (n == usize(0)) => (),
      true => member_frame(a, b, n - usize(1), v)
    )
  )
);
```

The body is a proof by induction over `decreases`: the recursive call is the
induction hypothesis.

To use a lemma, call it as a ghost statement, `ghost(member_frame(xs, out,
xs.len(), v));`: its `ensures`, at those arguments, holds from then on.

A lemma is a proof step. Executable code calls it only as that statement. A
lemma body and a law's proof block ([Laws](#laws-claims-stated-outside-the-code)) are proofs already, so they call it
bare, as the recursive call above does. A specification cannot call a lemma:
cite it in a proof before the fact is needed ([What erased code may call](#what-erased-code-may-call)).

A function used in specifications is a **logic function**, `logic(...)`, and it
is total. Its body is its meaning: one expression with a value on every path,
which a use inlines, or reads through the definitional axiom when it recurses.
It has a value (a claim is a lemma), and it takes no `requires` (guard the body
with `cond(...)`, as `member` does at `n == 0`), no `ensures` (state the
property as a lemma) and no `assumed()`; each of these, and a loop, an
assignment, `panic`, `assert` or `return` in its body, is `E0930`. An index or a division in it is the logic's operation, defined
everywhere, so it owes no obligation: `member` reads unspecified elements
when `n > xs.len()`. A logic function that does not recurse claims nothing and
is a definition; a recursive one owes its termination, from its body's own
guards.

A lemma's body is a proof, and a proof ends normally on every path: `panic`
and an early `return` are `E0930` (an impossible case is `assert(false)`). A
`while` in it owes a `decreases(...)`; the compiler does not report one that is
missing. A lemma must claim something, so it has an `ensures`. An axiom is a lemma marked `assumed()`, and its body is `()`.

A lemma returns `unit`, or what it found: a labelled ghost value, which its
`ensures` names. A use binds the value, `ghost(k := half_witness(x));`, proves
the lemma's `requires` and learns its `ensures` about `k`:

```yo
half_witness :: lemma(
  (fn(x : u32, requires((x % u32(2)) == u32(0)), ensures((k + k) == x)) -> (k : u32))(x / u32(2))
);
```

A lemma never runs, nor does a recursive `logic` function's termination, so
each is counted `unchecked` ([What runs and what is counted](#what-runs-and-what-is-counted)).

### Sequences over lists: `seq_of`

You need `seq_of` when a contract speaks about the whole contents of a list, and not only about its length.

`seq_of(xs)` is an `ArrayList(T)`'s elements as a ghost Seq. `seq_append`,
`seq_len` and `seq_nth` work on it, so ATS's `append` property is one line:

```yo
append :: (
  fn(
    a : &ArrayList(i32),
    b : &ArrayList(i32),
    requires((a.len() + b.len()) >= a.len()),
    ensures(seq_of(r) == seq_append(seq_of(a.*), seq_of(b.*)))
  ) -> (r : ArrayList(i32))
)({
  mut(out) := a.clone();
  for(b.iter(), x => {
    out.push(x.*);
  });
  out
});
```

Equality between two lists, or two list-backed Seqs, is extensional: the
lengths are equal and every element below the length is equal.

`ArrayList.push`'s contract states the new element and keeps the old ones.
The clause quantifies, so it never runs as an assert. That is the fact a copy
loop's `forall(k, (k < i) ==> (out(k) == xs(k)))` invariant rests on.

### Two lists: `distinct`

You need `distinct` when a function takes two lists and writes to one of them.

A `requires` that states `distinct` for two list parameters of the same type
(a `&mut ArrayList(T)` beside a `&ArrayList(T)` or a second `&mut`) says they
are two lists, so a write to one leaves the other. `distinct` takes the lists, so a reference
parameter is written with its star:

```yo
{ ArrayList } :: import("std/collections/array-list");

append_all :: (
  fn(
    src : &ArrayList(i32),
    dst : &mut ArrayList(i32),
    requires(distinct(src.*, dst.*)),
    requires((dst.len() + src.len()) >= dst.len()),
    ensures(dst.len() == (old(dst.len()) + src.len()))
  ) -> unit
)({
  mut(j) := usize(0);
  while(j < src.len(), invariant(j <= src.len()), invariant(dst.len() == (old(dst.len()) + j)), {
    dst.push(src(j));
    j = (j + usize(1));
  });
});
```

Passing one list as both is a compile error (`append_all(&xs, &mut xs)` is
E0910). Write `distinct` in a `requires`, where it tells the body something about
its arguments. It never runs: the clause is counted `unchecked`.

### Refinement types — `refine(T, p)`

You need a refinement when many functions ask the same of a parameter, and a name such as `NonZero(i32)` says it
better than a `requires` on each of them. A `requires` is checked at run time, and a refinement is not.

`refine(T, p)` annotates "a `T` that satisfies the predicate `p`". The
annotation evaluates to `T` — erased, zero runtime cost; values bind,
dispatch and lower exactly as the plain type — while the refinement
rides the function's signature. The predicate is a one-parameter
`logic` function, so it never runs: a function may rely on the refinement
of every refined parameter, every call site owes it for the argument it
passes, and nothing checks either at run time. A plain `T` is accepted where the
refined type is written, a literal that breaks the predicate included. Each refined
parameter is counted `unchecked`:

```yo
non_zero :: logic((fn(x : i32) -> bool)(x != i32(0)));

// The refinement states what a `requires(denom != i32(0))` would, but it
// erases: the division's own run-time check stays.
safe_div :: (fn(num : i32, denom : refine(i32, non_zero)) -> (r : i32))(num / denom);

// The caller owes the refinement (x != 0); its own requires gives it.
caller :: (fn(x : i32, requires(x != i32(0))) -> (r : i32))(safe_div(i32(7), x));
```

`refine(T)` with no predicate is a bare alias carrying no obligation. The refinement can be spelled
inline in the parameter annotation or through a NAMED alias —
`NonZeroI32 :: refine(i32, non_zero)` then `d : NonZeroI32` (the alias
binds the refinement type itself).

**std has ready-made refinements.** `std/spec/refine` has `NonZero(T)` and
`Bounded(T, lo, hi)`; `std/spec/numeric` has `Positive(T)`, `Negative(T)`,
`NonNegative(T)`, `NonPositive(T)`, `Even(T)` and `Odd(T)`. `Odd` says `(x % 2) == 1`,
which no negative number satisfies. They attach concrete predicates by spelling the predicate ghost INSIDE the alias body — the
alias's comptime parameters are in scope at ghost creation, so each
`NonZero(i32)` evaluation creates a fully concrete predicate. Each family
and its gate declare the bound their predicate needs: `NonZero`, `Positive`,
`Negative`, `NonNegative`, `NonPositive`, `Even` and `Odd` take
`where(T <: Integer)`, and `Bounded` takes `where(T <: (Comptime, Ord(T)))`,
so `Positive(bool)` or `Positive(f64)` is E0602 at the use:

```yo
NonZero :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)(x.* != T.from_int_literal(0)))));
```

A refinement is no part of a type built over it: `ArrayList(NonZeroI32)` is
`ArrayList(i32)`, and `*NonZeroI32` is `*i32`. Nothing checks or counts what
such a container holds; state it with a `requires` or an `ensures`. A function
type keeps the refinements of its parameters and its result.

Composition — `refine(refine(T, p), q)` — acts as the conjunction of
every predicate in the chain (the type itself stays nested-distinct).
A value is made by a gate that runs: `check_non_zero(&x)` and
`check_bounded(&x, lo, hi)` return an `Option` of the refined type, and each family
of `std/spec/numeric` has its own, such as `check_positive(&x)`. A trusted cast
checks nothing: `unsafe(unchecked_non_zero(&x, addr_of(x)))`, and `unchecked_bounded`
and `unchecked(p, …)` in the same way. The pointer is not read; it is there so that only
unsafe code can call the cast. A
comptime-returning function requires all parameters comptime, so the
general wrapper spells its predicate parameter `comptime(p)`; a
comptime predicate can never be *called* at runtime, which is why the
family gates spell their predicates inline rather than taking the ghost
as a runtime value.



### Laws: claims stated outside the code

You need a law when somebody other than the author of a function should state what it does.

A contract lives in the function it constrains, which means the code's author
also owns its specification. A **law** is the other half: a claim written
*about* code, in a file the implementation does not touch.

```yo
{ abs_value } :: import("./math.yo");

// LAW: doubling an absolute value over the contracted domain stays non-negative.
abs_doubles_nonneg :: law(
  fn(
    x : i64,
    requires((x > i64(-1000)) && (x < i64(1000))),
    ensures((abs_value(x) + abs_value(x)) >= i64(0))
  ) -> unit
);
```

The argument is a function **type** with contract clauses and no body. Its
`ensures` predicates are the obligations; its `requires` are assumed on entry
and are what discharge the callees' own `requires` at each call site. A law
evaluates to `unit`, so `name :: law(...)` binds unit and codegen emits nothing.

The callee may live in another file, as here. A law never runs, so every
command that reads it counts it `unchecked`.

**A law is proved from the callee's contract, never from its body.** That is the
point, and it is also the constraint: if `abs_value` promises only
`ensures(r >= 0)`, the law above cannot be proved, because two values known only
to be non-negative can overflow when added. The upper bound in the callee's
`ensures` is what makes the claim provable. A law failing this way is usually
telling you the contract is weaker than you thought.

Rules, each of which is a compile error rather than a silent pass:

| rejected | why |
| --- | --- |
| a non-`unit` return | a law has no value; its claim belongs in `ensures(...)` |
| no `ensures(...)` | a law that claims nothing would report a vacuous pass |
| `assumed()` | it would let the claim pass without being proved |
| `decreases(...)` | a law has no recursion to measure |
| a named alias instead of a written-out `fn(...)` type | its clauses cannot be scanned, so a hidden `assumed()` would be ignored |

A law's clauses are the one specification that may call a function with a
contract ([What erased code may call](#what-erased-code-may-call)). A specification cannot call a lemma, so a
law that needs one takes a **proof block**, an optional second argument over the
law's parameters:

```yo
same_members :: law(fn(
  a : &ArrayList(i32),
  b : &ArrayList(i32),
  v : i32,
  requires(a.len() == b.len()),
  requires(forall(i : usize, (i < a.len()) ==> (a(i) == b(i)))),
  ensures(member(a, a.len(), v) == member(b, b.len(), v))
) -> unit, {
  member_frame(a, b, a.len(), v);
});
```

The block is a proof: the lemma is called bare, its `requires` is proved under
the law's `requires`, and its `ensures` is assumed before the law's `ensures`
are proved.

### What erased code may call

You need this table when the compiler reports E0928 or E0929: the functions that a clause or a proof may call are not
the ones that other code may call.

Proofs never run, nor does a specification that cannot run. Codegen erases
them. So they have call rules of their own, which the evaluator checks in
every module. A `requires` or an `ensures` that is asserted at run time
([What runs and what is counted](#what-runs-and-what-is-counted)) is the third
column of the second table:

| Context | Where |
| --- | --- |
| specification | a `requires`, `ensures`, `invariant` or `decreases` clause; a `logic` function body; the right-hand side of `ghost(name := e)`; a law's clauses |
| proof | a lemma body; a `ghost(...)` statement; a law's proof block |

| Callee | from executable code | from a clause that runs | from any other specification | from a proof |
| --- | --- | --- | --- | --- |
| a `logic` function | no | the clause cannot run | yes | yes |
| a lemma | only as `ghost(lemma(args));` | no | no | yes |
| a function with a contract | yes | yes, except from its own contract | no, except in a law's clauses | no |
| a function with no contract | yes | yes | yes: the call means its body | yes |

A function with a contract is correct only for runs that return: one that never
returns satisfies every `ensures`. Code that runs and reaches such a call never
gets past it. Erased code that assumed the `ensures` would go on from a fact no
run established, so it calls a `logic` function, or a function with no contract.
A law's clauses are the exception: they state a claim about contracts, and
nothing can cite a law. Each violation is `E0928`.

A clause that is asserted at run time makes the call, so it may call a function
with a contract, whose own clauses are checked on the way:

```yo
is_prime :: (fn(n : i32, ensures(!r || (n >= i32(2)))) -> (r : bool))({
  mut(d) := i32(2);
  while((d * d) <= n, d = (d + i32(1)), {
    if((n % d) == i32(0), {
      return(false);
    });
  });
  n >= i32(2)
});
next_prime :: (fn(n : i32, ensures(is_prime(r) && (r > n))) -> (r : i32))({
  mut(k) := (n + i32(1));
  while(!is_prime(k), {
    k = (k + i32(1));
  });
  k
});
```

A contract does not call its own function, directly or through the contracts of
the functions it calls: checking it would check it again, without end. That is
`E0928` too.

`ghost(...)` takes a ghost binding, `ghost(name := e)`, or a proof step,
`ghost(lemma(args))`. Anything else is `E0929`: the statement is erased, so a
step such as `ghost(xs.push(v))` would state a length the program never has. A ghost binding names one value and is never assigned:
`ghost(g = e)` and `ghost(mut(g) := e)` are `E0929`, and a new value takes a new
name. A value that changes across a loop is stated by an `invariant` over the
loop's variables, or by a `logic` function of them. Inside a specification or a proof the code is already ghost, and
`ghost(...)` there is `E0929` too.

`forall` and `exists` take one or more binders `name : Type` and then the condition.
`forall` is a reserved name. `exists` is an ordinary one (`std/fs/file` exports a
function `exists`): in a clause and in an `assert`, `exists(...)` is the quantifier
when its first argument is a binder, and a call of the program's `exists` otherwise.

An `assert` may read a ghost name, quantify or call a `logic` function. It is then
specification as a whole and nothing of it runs, also where a part of its condition
could; the run counts it `unchecked` and names the `assert` and the reason. Write two
asserts to keep the part that runs:

```yo
{ assert } :: import("std/assert");

bump :: (fn(x : i32) -> i32)({
  ghost(before := x);
  y := (x + i32(1));
  assert(y == (before + i32(1)));
  assert(y > i32(0));
  y
});
```

```text
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/bump.yo:3 assert@6:3: `before` is a ghost name
```

### std's trusted contracts: `assumed()`

You need this to know which contracts of std are believed and not proved.

std's `ArrayList` core operations (`new`, `with_capacity`, `push`,
`insert`, `remove`, `swap_remove`, `swap`, `drain`, `assume_init`) carry
contracts marked `assumed()`: an `assumed()` contract is trusted, and no
proof will walk its body. Its clauses run as asserts wherever a clause can
run, so a wrong clause aborts the std test suite instead of slipping through.

## Generators and coroutines

You need these clauses when a function returns a generator or a coroutine: an `ensures` is checked when the function
returns, and the values come later.

### A generator's items: `yields`

You need `yields` to promise something of every item that a generator gives.

`yields(g, v => P)` in an `ensures` states that every item the function's
labelled result `g` returns satisfies `P`. `v` names one item; `P` reads it and
the parameters the generator captures as themselves, and anything else through
`old(...)`, which is taken once when the function is called:

```yo
below :: (
  fn(limit : &mut i32, ensures(yields(g, v => ((v >= i32(0)) && (v < old(limit.*)))))) -> (g : Impl(Iterator(Item :: i32)))
)(
  gen({ limit }() => {
    mut(i) := i32(0);
    while(i < limit.*, {
      yield(i);
      i = (i + i32(1));
    });
  })
);
```

The clause is an assert at each `yield`, and at the `.Err` item a `try`
yields. The assert runs before the item is yielded, so a
clause over an item that is not `Copy` reads it through a borrow:
`yields(g, r => match(&r, .Ok(d) => (d.* <= i32(9)), .Err(_) => true))`. The
clause is checked in the generator the function's body ends in, after any
statements before it. A clause that nothing would check is E0948: one inside a
larger expression (`ensures(A && yields(...))`; write `ensures(A), ensures(yields(...))`),
one that cannot run (a `forall`, `exists` or `logic` call; in a module
`check`, `compile` or `build` reads as its own it is accepted and counted
`unchecked` instead), and one on a body that returns before its `gen`
expression or hands that expression to `return`: end the body in the `gen`
expression itself. So is a clause that reads a `&mut`
parameter without `old(...)`, or a parameter the generator does not capture as
itself: `{ n }`, `{ &n }` and `{ n : n }` capture the parameter `n`, while a
capture named `n` that holds another value (`{ n : m }`) is not the parameter
the clause is about.

### A coroutine's steps: `accepts`, `yields`, `completes`

You need these three when the caller and the body of a coroutine owe each other something at each step.

A function that returns a `coro` states what each step does with three clauses,
each an `ensures` over its labelled result: `accepts(c, a => P)` (each resume's
argument), `yields(c, (a, v) => P)` (each value a resume yields) and
`completes(c, (a, r) => P)` (the result the body ends with), `a` being the
argument of the resume the step belongs to
([GENERATORS.md](./GENERATORS.md#contracts-per-step-accepts-yields-completes)).

```yo
exchange :: (
  fn(
    ensures(accepts(c, a => ((a >= i64(0)) && (a < i64(1000))))),
    ensures(yields(c, (a, v) => (v == (a * i64(2))))),
    ensures(completes(c, (a, r) => (r >= a)))
  ) -> (c : Impl(Coroutine(i64)(Yield :: i64, Return :: i64)))
)(
  coro((first : i64) => {
    second := yield(first * i64(2));
    first + second
  })
);
```

- Each clause is an assert where its step happens: `accepts` where each
  resume enters, `yields` before each `yield`, `completes` before each
  `return`, at the body's end and at a failed `try`. After a completed
  coroutine, `resume` is a run-time trap.
- The forms are E0948: a clause that is part of a larger predicate, on a
  function whose body does not end in the `coro` expression, on a
  hand-written coroutine (state its contract on `resume`), or reading a
  `&mut` argument or an owned one without `old(...)`.

## Written specs

You need this when a package should have a contract, or a one-line definition, for each of its functions.

A package can ask every function for a written spec: what it returns, or what it
writes through a `&mut` parameter. The package turns the rule on by holding a
file, `spec-baseline.tsv`, beside its `yo.toml`:

```bash
yo fix . --spec-baseline
```

writes the file, with one line for every function that has no written spec.
From then on `yo check`, `yo compile` and `yo build` report E0953 for a function
that has none and that no line names. There is no flag. A package with no
baseline file, and a file with no `yo.toml` above it, owe nothing.

A function with a body is specified in one of three ways:

```yo
{ ArrayList } :: import("std/collections/array-list");
// By its definition: the body is one expression.
square :: (fn(x : i32) -> i32)(x * x);
// By a contract: an `ensures` that names the result and is asserted at run time.
count_even :: (fn(xs : &ArrayList(i32), ensures(r <= xs.len())) -> (r : usize))({
  mut(n) := usize(0);
  for(xs, x => {
    if((x.* % i32(2)) == i32(0), {
      n = (n + usize(1));
    });
  });
  n
});
// By its trait: the clause on the trait's method is every `impl`'s.
Measured :: trait(
  size : (fn(self : &Self, ensures(r <= usize(100))) -> (r : usize))
);
```

- **A contract** counts when one `ensures` clause is asserted at run time and
  names the result, or a `&mut` parameter outside `old(...)`. A clause about the
  inputs alone (`ensures(old(n.*) > i32(0))`) does not say what the function did.
- **A definition** counts when the function has no contract clause and no `&mut`
  parameter, and its body is one expression, with `:=` bindings if it needs
  them: no `mut(...)` binding, loop, assignment, `return`, `try`, `panic`, `assert` or `unsafe(...)`,
  and no call of itself without a `decreases`.
- **A trait method** is specified on the trait. The trait owes the clause, and an
  `impl` owes nothing.

These owe nothing: a function with no value to state (a `unit`,
`Result(unit, E)` or `Option(unit)` result and no `&mut` parameter), one that does
not return (`never`), one whose result is suspended (a future, a generator, a
coroutine), a closure or a function bound inside a body, `main`, a `*.test.yo`
file, and an `extern(...)` or `c_include(...)` declaration.

Each line of the file is `<module><TAB><name><TAB><reason>`; a method's name is
`Type.method`, and the reason may be left out. A line with a reason is a waiver,
for a function with nothing to state; a line without one is debt. The name `*`
covers every function of the module, and a module that ends in `/` every module
under it. The file may only shrink: a line whose function is specified, owes
nothing or does not exist is E0953 too. `yo fix <path> --spec-baseline` removes
such lines and never adds one; `--dry-run` prints the file it would write.

The rule reads the form of a function. It does not judge whether a clause says
enough.

## Checking a Lean proof: `yo kernel check`

You need this command to check a proof that was written in Lean. Nothing else on this page asks you to call it.

`yo` contains a proof kernel for the type theory of Lean 4: a small program that
checks a finished proof and trusts nothing that produced it. It reads the file
[`lean4export`](https://github.com/leanprover/lean4export) writes (format 3.2,
from Lean v4.38 on). The command reads no Yo source.
The same kernel accepts the proofs that `--report` finds ([What is proved](#what-is-proved)).

The kernel accepts all of [Mathlib](https://github.com/leanprover-community/mathlib4) at commit
`59eeb892`: 573,487 theorems and 235,623 definitions, over the three axioms `propext`,
`Classical.choice` and `Quot.sound`, in 72 minutes of CPU time on one core and 5.5 GB (x86_64 Linux, 2027-01-01). That shows that valid proofs
pass. Whether an invalid one is refused is another question, and Yo's tests ask it with
altered proofs and with files made to fool a kernel.

```bash
yo kernel check Nat.ndjson
yo kernel check Nat.ndjson --axioms propext,Classical.choice,Quot.sound
lean4export Init | yo kernel check -
```

The file is read as a stream, one line after the other, and its text is not kept in
memory. For `-` it is read from standard input, so an export can be checked while it is
written. A file that ends inside a line is refused. One that ends between two lines is a
shorter export, and the kernel cannot see that something is missing: in a script, set
`pipefail`, so that an exporter that fails is an error too.

The exit code is the verdict:

| Code | Verdict | Meaning |
| --- | --- | --- |
| 0 | accepted | every declaration in the file was checked and holds |
| 1 | refused | a declaration, or the file, breaks a rule; the line and the name are printed |
| 2 | not judged | the kernel stopped at a limit of its own, or does not know the format |
| 3 | accepted in part | no rule is broken, but the file has `unsafe` or `partial` declarations, which were not looked at |

Only exit code 0 is a yes. "Not judged" is not a weaker form of accepted: the
kernel has said nothing about the file, and an invalid proof can end there as
well as a valid one. A script therefore tests for 0, never for "not 1". The
report of a file that was not accepted says so on a line of its own.

The kernel implements one theory, that of Lean v4.38. An export of format 3.1,
from an earlier Lean, is read, but its inductive types lack facts that theory
needs, so a file with an inductive type in it is not judged. Export it again
with Lean v4.38 or later.

An accepted file rests on the axioms that its declarations use, and the report lists
them. With `--axioms` a declaration that uses any other axiom is refused, in its type
or in its value, and nothing after it is looked at. An axiom that the file states and
no declaration uses is reported on a line of its own. No declaration rests on it, so the list does
not refuse it: an export of all of Lean's `Init` states `sorryAx`, which stands for a
missing proof, and uses it nowhere. Such an axiom is not a theorem, whatever it is called.
`propext`, `Classical.choice` and
`Quot.sound` must also state what they state in Lean. For any other listed name
the list bounds the name and not the statement: the report prints the name, and
what the axiom states is for you to look up in the file.

A declaration marked `unsafe` or `partial` is skipped and counted, and nothing
else may refer to it. Nothing is claimed of it, so a file that has one ends with
exit code 3 and never with 0.

No constant gets a meaning from its name: where the kernel treats a name
specially, it first compares the file's declaration with the one meant. The
natural number operations (`Nat.add`, `Nat.mul`, …) are computed on big numbers
only after the definition in the file has been shown to be that operation, and a
file that defines `Nat.add` as something else is checked as it stands.

Three kinds of file are accepted here and refused by Lean's own kernel, as its
source reads. None of them proves anything false: a file with only some of the
four quotient constants; an annotation around a constructor's result type; and a
statement that holds for the file's own `Nat.add` and not for Lean's.
