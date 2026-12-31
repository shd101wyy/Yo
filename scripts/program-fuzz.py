#!/usr/bin/env python3
"""program-fuzz.py --yo <yo> [--seed N] [--programs N | --seconds S] [--via yir,llvm] [--trace F,A,B]

Random run-time programs, compared with a model in Python.

A program is a number of functions of two `i32`. A body holds locals, assignments, places (`p.x`, `xs(i)`), blocks,
`if`, `match` with guards, nested and literal patterns, `while`, `for`, `break`, `continue`, `return`, `try`, closures,
calls of earlier functions, members of a trait (directly, through a bound, through a `Dyn`), `&mut` lends, lists, and
values with a destructor in a local, a field, a list, an argument and a payload, moved on every path or on one. A body
is that of a function, of one that returns a `Result`, of a generator that a `for` consumes (sometimes not to its end),
or of a task with waits in it.

Each construct is written here once, as a pair: its text, and a function that does the same in Python. So the answer
does not come from another compiler or printer. Three numbers are compared for each call: the result, a trace, and the
values made minus the values dropped. The trace takes in every `say(k, v)` and every destructor in the order in which
they run, so an operand evaluated twice, too late or not at all shows, and so does a drop at another place.

It exists because a call in the subject of a `match`, and a `return` in its arm, were left out without a word when the
compiler knew the arm (2026-12-31), and 504 test files did not show it.

Not covered: overflow, floats, strings but as a payload, threads, compile-time code
(scripts/comptime-writes-fuzz.py), and or-patterns (scripts/match-fuzz.py).

A failing program stays in --out. `--seed <seed> --programs 1` makes it again, and `--trace F,A,B` with it prints the
first event at which the program and the model part in the call `fnF(A, B)`.
EXIT: 0 when every program compiled and gave every answer.
"""
import argparse, operator, os, random, subprocess, sys, tempfile, threading, time

HEAD = '''{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
{ yield_now } :: import("std/async/waker");
(mut(g_trace) : i32) = i32(7);
(mut(g_alive) : i32) = i32(0);
note :: (fn(k : i32) -> unit)({ g_trace = (((g_trace * i32(31)) + k) % i32(1000003)); });
say :: (fn(k : i32, v : i32) -> i32)({ note(k); v });
yes :: (fn(k : i32, v : bool) -> bool)({ note(k); v });
Pt :: struct(x : i32, y : i32);
derive(Pt, Copy, Clone);
Sh :: enum(Dot, Line(n : i32), Box2(p : Pt, k : i32), Cell(o : Option(i32)));
derive(Sh, Copy, Clone);
Tok :: struct(n : i32, s : String);
impl(Tok, Drop(drop : (fn(self : &mut Self) -> unit)({ g_alive = (g_alive - i32(1)); note(self.n); })));
Own :: struct(t : Tok, k : i32);
tok :: (fn(n : i32) -> Tok)({ g_alive = (g_alive + i32(1)); Tok(n : n, s : String.from("a text on the heap")) });
take :: (fn(t : Tok) -> i32)(t.n);
take2 :: (fn(t : Tok, u : Tok) -> i32)(t.n - u.n);
own :: (fn(o : Own) -> i32)(o.k - o.t.n);
opt :: (fn(c : bool, t : Tok) -> Option(Tok))(if(c, Option(Tok).Some(t), Option(Tok).None));
lend :: (fn(t : &Tok) -> i32)(t.n + i32(t.s.len()));
bump :: (fn(a : &mut i32, v : i32) -> i32)({ a.* = ((a.* + v) % i32(1000)); a.* });
maybe :: (fn(v : i32) -> Option(i32))(if((v % i32(2)) == i32(0), Option(i32).Some(v), Option(i32).None));
check :: (fn(v : i32) -> Result(i32, i32))(if((v % i32(3)) == i32(0), Result(i32, i32).Err(v), Result(i32, i32).Ok(v)));
apply :: (fn(generic(F : Type), f : &F, v : i32, where(F <: (Fn(v : i32) -> i32))) -> i32)(f(v));
Score :: trait(
  score : (fn(self : &Self, k : i32) -> i32),
  (twice : (fn(self : &Self, k : i32) -> i32)) ?= ((self, k) -> (self.score(k) + self.score(k + i32(1))))
);
impl(Tok, Score(score : ((self, k) -> say(k, self.n + k))));
impl(Pt, Score(score : ((self, k) -> (self.x - k)), twice : ((self, k) -> (self.y + k))));
Pack :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, m : i32));
impl(generic(T : Type), where(T <: Score), Pack(T), Score(score : ((self, k) -> (self.v.score(k) - self.m))));
twice_of :: (fn(generic(T : Type), t : &T, k : i32, where(T <: Score)) -> i32)(t.twice(k));
twice_of_dyn :: (fn(d : &Dyn(Score), k : i32) -> i32)(d.twice(k));
eat :: (fn(generic(T : Type), t : T, k : i32, where(T <: Score)) -> i32)(t.twice(k));
eat_boxed :: (fn(d : Box(Dyn(Score)), k : i32) -> i32)(d.*.twice(k));
Duo :: enum(No, One(t : Tok), Two(a : Tok, b : Tok));
duo :: (fn(k : i32, t : Tok, u : Tok) -> Duo)(
  match(k, i32(0) => { _ := t; _ := u; Duo.No }, i32(1) => { _ := u; .One(t) }, _ => .Two(t, u))
);
first_of :: (fn(generic(T : Type), a : T, b : T) -> T)({ _ := b; a });
'''
CALLS = ((0, 0), (5, -3), (12, 7), (-8, 31))
TEXT_LEN = len("a text on the heap")
COMPARE = {"<": operator.lt, "<=": operator.le, "==": operator.eq, "!=": operator.ne, ">": operator.gt, ">=": operator.ge}


def rem(a, b):
    """`a % b` as the language has it: the sign of `a`."""
    r = abs(a) % abs(b)
    return -r if a < 0 else r


# --- the model's state --------------------------------------------------------------------------------------------


class Machine:
    """What the globals of the program hold."""

    def __init__(self):
        self.trace, self.alive, self.log = 7, 0, []

    def note(self, k, text):
        self.trace = rem(self.trace * 31 + k, 1000003)
        self.log.append(text)

    def make(self, n):
        self.alive += 1
        return n

    def drop(self, n):
        self.alive -= 1
        self.note(n, f"drop {n}")


class Leave(BaseException):
    """The ways out of a construct."""


class Return(Leave):
    def __init__(self, value=None):
        self.value = value


class Break(Leave):
    pass


class Continue(Leave):
    pass


class Closed(Leave):
    """A generator that is dropped before its end."""


class Generator:
    """The body of a generator, run in a thread that has the turn only while the consumer waits for it."""

    def __init__(self, body):
        self.turn, self.back = threading.Semaphore(0), threading.Semaphore(0)
        self.item, self.done, self.closed, self.error = None, False, False, None

        def run():
            self.turn.acquire()
            try:
                if not self.closed:
                    body(self)
            except (Return, Closed):
                pass
            except BaseException as e:  # a fault of the model: the consumer's thread reports it
                self.error = e
            self.done = True
            self.back.release()

        threading.Thread(target=run, daemon=True).start()

    def _resume(self):
        self.turn.release()
        self.back.acquire()
        if self.error:
            raise self.error

    def give(self, v):
        self.item = v
        self.back.release()
        self.turn.acquire()
        if self.closed:
            raise Closed()

    def next(self):
        """The next item, or None at the end."""
        self._resume()
        return None if self.done else self.item

    def close(self):
        if not self.done:
            self.closed = True
            self._resume()


# --- patterns ------------------------------------------------------------------------------------------------------
# A value of `Sh` is ("Dot",), ("Line", n), ("Box2", (x, y), k) or ("Cell", None | n).


def subsumes(a, b):
    """Whether the shape `a` matches all that `b` does: such a later arm is E0608."""
    if a is None:
        return True
    if isinstance(a, tuple):
        return isinstance(b, tuple) and a[0] == b[0] and all(subsumes(x, y) for x, y in zip(a[1:], b[1:]))
    return a == b


class Pattern:
    def __init__(self, text, test, names, shape):
        self.text, self.test, self.names, self.shape = text, test, names, shape


# --- the writer ----------------------------------------------------------------------------------------------------
# An expression is (text, run): `run(env)` gives its value and does what it does. A statement is (text, run, leaves).
# `env` maps a name to a one-element list, its storage. `scope` maps a name to its kind:
#   i  an i32           m   a mut i32          p   a mut Pt         e  a mut Sh        l  a mut ArrayList(i32)
#   t  a Tok            o   an Own             M   a mut Tok        L  a mut ArrayList(Tok)    f  a closure


class Writer:
    def __init__(self, index, rnd, machine, functions):
        self.index, self.r, self.m, self.functions = index, rnd, machine, functions
        self.names = self.keys = 0
        # How the body is left: "value", "result" (a Result), "gen" (no value), or None in a closure's body.
        self.kind, self.in_loop, self.in_task = "value", False, False

    def name(self, letter):
        # Two letters: `i8`, `u16` and `f32` name types.
        self.names += 1
        return f"{letter}{letter}{self.names}"

    def key(self):
        self.keys += 1
        return self.keys + 100 * self.index

    def pick(self, scope, kinds):
        found = [n for n, k in scope.items() if k in kinds]
        return self.r.choice(found) if found else None

    def wrap(self, value):
        return ("ok", value) if self.kind == "result" else value

    def wrap_text(self, text):
        return f"Result(i32, i32).Ok({text})" if self.kind == "result" else text

    def holding(self, tokens, run, env):
        """`run(env)` while temporaries hold `tokens`: a way out drops them, the last one first."""
        try:
            return run(env)
        except Leave:
            for n in reversed(tokens):
                self.m.drop(n)
            raise

    # expressions of type i32

    def leaf(self, scope):
        r = self.r
        n = self.pick(scope, "im")
        if n and r.random() < 0.6:
            return n, lambda e: e[n][0]
        n = self.pick(scope, "p")
        if n and r.random() < 0.4:
            f = r.randrange(2)
            return f"{n}.{'xy'[f]}", lambda e: e[n][0][f]
        n = self.pick(scope, "lL")
        if n and r.random() < 0.3:
            return f"i32({n}.len())", lambda e: len(e[n][0])
        v = r.randrange(-9, 60)
        return f"i32({v})", lambda e: v

    def int(self, scope, depth=0):
        if depth > 3:
            return self.leaf(scope)
        choices = [
            (4, self.x_leaf), (3, self.x_arithmetic), (2, self.x_say), (1, self.x_if), (1, self.x_block), (2, self.x_match), (1, self.x_bump),
            (1, self.x_element), (1, self.x_lend), (1, self.x_unwrap_or), (1, self.x_call), (1, self.x_take2), (1, self.x_closure_call),
            (1, self.x_try), (1, self.x_leave), (1, self.x_owned_field), (1, self.x_own), (1, self.x_match_owned),
            (2, self.x_score), (1, self.x_eat), (1, self.x_eat_pack), (1, self.x_first_of), (1, self.x_match_duo),
        ]  # fmt: skip
        write = self.r.choices([c for _, c in choices], [w for w, _ in choices])[0]
        return write(scope, depth + 1) or self.leaf(scope)

    def x_leaf(self, scope, d):
        return self.leaf(scope)

    def x_arithmetic(self, scope, d):
        a, b, o = self.int(scope, d), self.int(scope, d), self.r.choice("+-*")
        if o == "*":
            return f"((({a[0]}) % i32(100)) * (({b[0]}) % i32(100)))", lambda e: rem(a[1](e), 100) * rem(b[1](e), 100)
        do = operator.add if o == "+" else operator.sub
        return f"((({a[0]}) {o} ({b[0]})) % i32(997))", lambda e: rem(do(a[1](e), b[1](e)), 997)

    def x_say(self, scope, d):
        a, k = self.int(scope, d), self.key()

        def run(e):
            v = a[1](e)
            self.m.note(k, f"say {k} {v}")
            return v

        return f"say(i32({k}), {a[0]})", run

    def x_if(self, scope, d):
        q, a, b = self.bool(scope, d), self.int(scope, d), self.int(scope, d)
        return f"if({q[0]}, {a[0]}, {b[0]})", lambda e: a[1](e) if q[1](e) else b[1](e)

    def x_block(self, scope, d):
        n, a = self.name("b"), self.int(scope, d)
        b = self.int({**scope, n: "i"}, d)
        return f"{{ {n} := {a[0]}; {b[0]} }}", lambda e: b[1]({**e, n: [a[1](e)]})

    def x_bump(self, scope, d):
        n = self.pick(scope, "m")
        if not n:
            return None
        a = self.int({k: v for k, v in scope.items() if k != n}, d)

        def run(e):
            v = a[1](e)
            e[n][0] = rem(e[n][0] + v, 1000)
            return e[n][0]

        return f"bump(&mut {n}, {a[0]})", run

    def element(self, n, a):
        """An index into the list `n`, and the element's position."""
        return f"usize((({a[0]}) % i32(3)) + i32(2)) % {n}.len()", lambda e, size: (rem(a[1](e), 3) + 2) % size

    def x_element(self, scope, d):
        n = self.pick(scope, "l")
        if not n:
            return None
        text, at = self.element(n, self.int(scope, d))
        return f"{n}({text})", lambda e: e[n][0][at(e, len(e[n][0]))]

    def x_lend(self, scope, d):
        n = self.pick(scope, "tM")
        return n and (f"lend(&{n})", lambda e: e[n][0] + TEXT_LEN)

    def x_unwrap_or(self, scope, d):
        a, b = self.int(scope, d), self.int(scope, d)

        def run(e):
            x, y = a[1](e), b[1](e)
            return x if x % 2 == 0 else y

        return f"maybe({a[0]}).unwrap_or({b[0]})", run

    def x_call(self, scope, d):
        # Only the body of a task has an `io` to give to one.
        callees = [f for f in self.functions if not f.task or (self.in_task and self.kind)]
        if not callees:
            return None
        f, a, b = self.r.choice(callees), self.int(scope, d), self.int(scope, d)
        return f"{f.name}({a[0]}, {b[0]}{', e' if f.task else ''})", lambda e: f.run(a[1](e), b[1](e))

    def x_take2(self, scope, d):
        a, b = self.int(scope, d), self.int(scope, d)

        def run(e):
            x = self.m.make(a[1](e))
            y = self.m.make(self.holding([x], b[1], e))
            self.m.drop(y)  # the callee drops its parameters, the last one first
            self.m.drop(x)
            return x - y

        return f"take2(tok({a[0]}), tok({b[0]}))", run

    def x_own(self, scope, d):
        a, b = self.int(scope, d), self.int(scope, d)

        def run(e):
            x = self.m.make(a[1](e))
            y = self.holding([x], b[1], e)
            self.m.drop(x)
            return y - x

        return f"own(Own(t : tok({a[0]}), k : {b[0]}))", run

    def x_closure_call(self, scope, d):
        n = self.pick(scope, "f")
        if not n:
            return None
        a = self.int(scope, d)
        return self.r.choice((f"{n}({a[0]})", f"apply(&{n}, {a[0]})")), lambda e: e[n][0](a[1](e))

    def x_owned_field(self, scope, d):
        n = self.pick(scope, "o")
        return n and self.r.choice(
            ((f"{n}.k", lambda e: e[n][0][1]), (f"{n}.t.n", lambda e: e[n][0][0]), (f"lend(&{n}.t)", lambda e: e[n][0][0] + TEXT_LEN))
        )

    def x_try(self, scope, d):
        if self.kind != "result":
            return None
        a = self.int(scope, d)

        def run(e):
            v = a[1](e)
            if rem(v, 3) == 0:
                raise Return(("err", v))
            return v

        return f"try(check({a[0]}))", run

    def x_leave(self, scope, d):
        """An operand that leaves the function or the loop."""
        if not self.kind:
            return None
        a, n = self.int(scope, d), self.name("q")
        text, leave = self.way_out(scope, d)

        def run(e):
            v = a[1](e)
            if v % 2:
                leave(e)
            return v

        return f"match(maybe({a[0]}), .Some({n}) => {n}, .None => {text})", run

    def x_match_owned(self, scope, d):
        q, a, n = self.bool(scope, d), self.int(scope, d), self.name("t")
        b, c = self.int({**scope, n: "t"}, d + 1), self.int(scope, d + 1)

        def run(e):
            some, x = q[1](e), self.m.make(a[1](e))
            if not some:
                self.m.drop(x)
                return c[1](e)
            y = self.holding([x], b[1], {**e, n: [x]})
            self.m.drop(x)
            return y

        return f"match(opt({q[0]}, tok({a[0]})), .Some({n}) => {b[0]}, .None => {c[0]})", run

    def x_match_duo(self, scope, d):
        """An owned value whose parts an arm takes, or leaves out."""
        k, a, b = self.int(scope, d), self.int(scope, d), self.int(scope, d)
        arms = []
        for size, variant in ((2, "Two"), (1, "One"), (2, "Two"), (1, "One")):
            if self.r.random() < 0.3 or variant in [v for v, _, g, _ in arms if g is None]:
                continue
            names = [self.name("t") if self.r.random() < 0.6 else None for _ in range(size)]
            inner = {**scope, **{n: "t" for n in names if n}}
            guard = self.bool(inner, d + 1) if self.r.random() < 0.5 else None
            arms.append((variant, names, guard, self.int(inner, d + 1)))
        last = self.int(scope, d + 1)

        def run(e):
            which = rem(k[1](e), 3) % 3
            x = self.m.make(a[1](e))
            y = self.m.make(self.holding([x], b[1], e))
            tokens = [x, y][:which]
            for n in reversed([x, y][which:]):
                self.m.drop(n)
            for variant, names, guard, body in arms:
                if len(names) != which:
                    continue
                inner = {**e, **{n: [t] for n, t in zip(names, tokens) if n}}
                if guard and not self.holding(tokens, guard[1], inner):
                    continue
                for n, t in zip(names, tokens):
                    if not n:
                        self.m.drop(t)
                bound = [t for n, t in zip(names, tokens) if n]
                v = self.holding(bound, body[1], inner)
                for t in reversed(bound):
                    self.m.drop(t)
                return v
            for t in tokens:
                self.m.drop(t)
            return last[1](e)

        texts = []
        for variant, names, guard, body in arms:
            pattern = f".{variant}({', '.join(n or '_' for n in names)})"
            texts.append(f"{f'({pattern} && ({guard[0]}))' if guard else pattern} => {body[0]}")
        return f"match(duo((((({k[0]}) % i32(3))) + i32(3)) % i32(3), tok({a[0]}), tok({b[0]})), {', '.join([*texts, f'_ => {last[0]}'])})", run

    def x_match(self, scope, d):
        v = self.shape(scope, d)
        arms, last = self.arms(scope, lambda s: self.int(s, d + 1))
        return f"match({v[0]}, {self.arms_text(arms, last)})", lambda e: self.run_arms(arms, last, v[1](e), e)

    def way_out(self, scope, d):
        """The text and the run of `return`, `break` or `continue`."""
        if self.in_loop and self.r.random() < 0.6:
            text, way = self.r.choice((("break", Break), ("continue", Continue)))

            def leave(e):
                raise way()

            return text, leave
        if self.kind == "gen":

            def end(e):
                raise Return()

            return "return", end
        a = self.int(scope, d)

        def give(e):
            raise Return(self.wrap(a[1](e)))

        return f"return({self.wrap_text(a[0])})", give

    # members of the trait `Score`: directly, through a bound and through a `Dyn`

    def token_score(self, n, k):
        self.m.note(k, f"say {k} {n + k}")
        return n + k

    def token_twice(self, n, k):
        return self.token_score(n, k) + self.token_score(n, k + 1)

    def x_score(self, scope, d):
        n = self.pick(scope, "tMp")
        if not n:
            return None
        a, of_point = self.int(scope, d), scope[n] == "p"
        text = self.r.choice(("{n}.score({k})", "{n}.twice({k})", "twice_of(&{n}, {k})", "twice_of_dyn(dyn(&{n}), {k})"))
        if text.startswith("{n}.score"):
            run = lambda v, k: v[0] - k if of_point else self.token_score(v, k)
        else:
            run = lambda v, k: v[1] + k if of_point else self.token_twice(v, k)
        return text.format(n=n, k=a[0]), lambda e: run(e[n][0], a[1](e))

    def x_eat(self, scope, d):
        """An owned value whose type a generic function does not know."""
        a, b = self.int(scope, d), self.int(scope, d)
        text = self.r.choice(("eat(tok({a}), {b})", "eat_boxed(dyn(Box.new(tok({a}))), {b})"))

        def run(e):
            x = self.m.make(a[1](e))
            v = self.token_twice(x, self.holding([x], b[1], e))
            self.m.drop(x)
            return v

        return text.format(a=a[0], b=b[0]), run

    def x_eat_pack(self, scope, d):
        a, m, b = self.int(scope, d), self.int(scope, d), self.int(scope, d)

        def run(e):
            x = self.m.make(a[1](e))
            y, k = self.holding([x], lambda e: (m[1](e), b[1](e)), e)
            v = self.token_score(x, k) - y
            v += self.token_score(x, k + 1) - y
            self.m.drop(x)
            return v

        return f"eat(Pack(Tok)(v : tok({a[0]}), m : {m[0]}), {b[0]})", run

    def x_first_of(self, scope, d):
        a, b = self.int(scope, d), self.int(scope, d)

        def run(e):
            x = self.m.make(a[1](e))
            y = self.m.make(self.holding([x], b[1], e))
            self.m.drop(y)
            self.m.drop(x)  # the argument of `take`
            return x

        return f"take(first_of(tok({a[0]}), tok({b[0]})))", run

    # expressions of type bool and Sh

    def bool(self, scope, d=0):
        c = self.r.randrange(7)
        if c < 3 or d > 3:
            a, b, o = self.int(scope, d + 1), self.int(scope, d + 1), self.r.choice(list(COMPARE))
            # A comparison lends a place, and `v < bump(&mut v, 1)` is E0910.
            left = f"{a[0]} + i32(0)" if scope.get(a[0]) == "m" else a[0]
            return f"(({left}) {o} ({b[0]}))", lambda e: COMPARE[o](a[1](e), b[1](e))
        a = self.bool(scope, d + 1)
        if c < 5:
            b = self.bool(scope, d + 1)
            if self.r.random() < 0.5:
                return f"({a[0]} && {b[0]})", lambda e: a[1](e) and b[1](e)
            return f"({a[0]} || {b[0]})", lambda e: a[1](e) or b[1](e)
        if c == 5:
            return f"!({a[0]})", lambda e: not a[1](e)
        k = self.key()

        def run(e):
            v = a[1](e)
            self.m.note(k, f"yes {k} {str(v).lower()}")
            return v

        return f"yes(i32({k}), {a[0]})", run

    def shape(self, scope, d):
        n = self.pick(scope, "e")
        if n and self.r.random() < 0.4:
            return n, lambda e: e[n][0]
        c = self.r.randrange(4)
        if c == 0:
            return "Sh.Dot", lambda e: ("Dot",)
        a = self.int(scope, d + 1)
        if c == 1:
            return f"Sh.Line({a[0]})", lambda e: ("Line", a[1](e))
        if c == 2:
            b, k = self.int(scope, d + 1), self.int(scope, d + 1)
            return f"Sh.Box2(Pt(x : {a[0]}, y : {b[0]}), {k[0]})", lambda e: ("Box2", (a[1](e), b[1](e)), k[1](e))

        def cell(e):
            v = a[1](e)
            return ("Cell", v if v % 2 == 0 else None)

        return f"Sh.Cell(maybe({a[0]}))", cell

    # matches over a Sh

    def part(self):
        """A pattern of an i32."""
        r = self.r.random()
        if r < 0.5:
            n = self.name("q")

            def bind(v, found):
                found[n] = [v]
                return True

            return Pattern(n, bind, [n], None)
        if r < 0.65:
            return Pattern("_", lambda v, found: True, [], None)
        k = self.r.randrange(-3, 12)
        return Pattern(f"i32({k})", lambda v, found: v == k, [], k)

    def pattern(self):
        c = self.r.randrange(6)
        if c == 0:
            return Pattern(".Dot", lambda v, found: v[0] == "Dot", [], ("Dot",))
        if c == 1:
            a = self.part()
            return Pattern(f".Line({a.text})", lambda v, found: v[0] == "Line" and a.test(v[1], found), a.names, ("Line", a.shape))
        if c == 2:
            a, b, k = self.part(), self.part(), self.part()
            return Pattern(
                f".Box2(Pt(x : {a.text}, y : {b.text}), {k.text})",
                lambda v, found: v[0] == "Box2" and a.test(v[1][0], found) and b.test(v[1][1], found) and k.test(v[2], found),
                a.names + b.names + k.names,
                ("Box2", a.shape, b.shape, k.shape),
            )
        if c == 3:
            a = self.part()
            return Pattern(
                f".Cell(.Some({a.text}))", lambda v, found: v[0] == "Cell" and v[1] is not None and a.test(v[1], found), a.names, ("Cell", ("Some", a.shape))
            )
        if c == 4:
            return Pattern(".Cell(.None)", lambda v, found: v[0] == "Cell" and v[1] is None, [], ("Cell", ("None",)))
        return Pattern(".Cell(_)", lambda v, found: v[0] == "Cell", [], ("Cell", None))

    def arms(self, scope, body):
        out, covered = [], []
        for _ in range(self.r.randrange(1, 5)):
            p = self.pattern()
            if any(subsumes(c, p.shape) for c in covered):
                continue
            inner = {**scope, **{n: "i" for n in p.names}}
            guard = self.bool(inner, 2) if self.r.random() < 0.45 else None
            if not guard:
                covered.append(p.shape)
            out.append((p, guard, body(inner)))
        return out, body(dict(scope))

    def arms_text(self, arms, last):
        texts = [(f"({p.text} && ({g[0]}))" if g else p.text) + f" => {b[0]}" for p, g, b in arms]
        return ", ".join(texts + [f"_ => {last[0]}"])

    def run_arms(self, arms, last, v, env):
        for p, guard, body in arms:
            found = {}
            if p.test(v, found) and (not guard or guard[1]({**env, **found})):
                return body[1]({**env, **found})
        return last[1](dict(env))

    # statements

    def block(self, scope, depth, loop, count=None, tail=None):
        """A block with its own scope, whose owned values are dropped at its end, the last one first."""
        outer, self.in_loop = self.in_loop, loop
        scope, own, parts, leaves = dict(scope), [], [], False
        for _ in range(count or self.r.randrange(1, 4)):
            parts.append(self.statement(scope, depth, loop, own))
            if parts[-1][2]:
                leaves = True
                break
        end = tail(scope) if tail and not leaves else None
        self.in_loop = outer

        def run(env):
            env = dict(env)
            env["owned"] = owned = []
            try:
                for p in parts:
                    p[1](env)
                return end[1](env) if end else None
            finally:
                for n in reversed(owned):
                    self.release(env[n])

        return "{ " + " ".join([p[0] for p in parts] + ([end[0]] if end else [])) + " }", run, leaves

    def release(self, storage):
        """Drop what a name still holds."""
        v, storage[0] = storage[0], None
        if isinstance(v, list):
            for n in v:
                self.m.drop(n)
        elif v is not None:
            self.m.drop(v[0] if isinstance(v, tuple) else v)

    def loop_body(self, body, env):
        """Whether the loop goes on."""
        try:
            body[1](env)
        except Break:
            return False
        except Continue:
            pass
        return True

    def statement(self, scope, depth, loop, own):
        choices = [
            (3, self.s_int), (1, self.s_point), (1, self.s_shape), (1, self.s_list), (2, self.s_token), (1, self.s_closure), (2, self.s_assign),
            (1, self.s_assign_field), (1, self.s_change_list), (1, self.s_assign_shape), (1, self.s_if), (1, self.s_match), (2, self.s_while),
            (1, self.s_for), (1, self.s_leave), (1, self.s_move), (2, self.s_own), (2, self.s_mut_token), (1, self.s_move_on_one_path),
            (2, self.s_token_list), (1, self.s_take_apart), (1, self.s_generator), (3, self.s_wait),
        ]  # fmt: skip
        write = self.r.choices([c for _, c in choices], [w for w, _ in choices])[0]
        done = write(scope, depth + 1, loop, own)
        if done:
            return done
        a = self.int(scope, 1)
        return f"_ := {a[0]};", a[1], False

    def store(self, scope, letter, kind, value, make, own=None):
        """`make(value)` in a new name: the text of the name, and the run."""
        n = self.name(letter)
        scope[n] = kind
        if own is not None:
            own.append(n)

        def run(e):
            v = make(e)
            e[n] = [v]
            if own is not None:
                e["owned"].append(n)

        return n, run

    def s_int(self, scope, d, loop, own):
        a, mut = self.int(scope, 1), self.r.random() < 0.6
        n, run = self.store(scope, "v", "m" if mut else "i", a, a[1])
        return f"{f'mut({n})' if mut else n} := {a[0]};", run, False

    def s_point(self, scope, d, loop, own):
        a, b = self.int(scope, 2), self.int(scope, 2)
        n, run = self.store(scope, "p", "p", a, lambda e: [a[1](e), b[1](e)])
        return f"mut({n}) := Pt(x : {a[0]}, y : {b[0]});", run, False

    def s_shape(self, scope, d, loop, own):
        a = self.shape(scope, 1)
        n, run = self.store(scope, "e", "e", a, a[1])
        return f"mut({n}) := {a[0]};", run, False

    def s_list(self, scope, d, loop, own):
        items = [self.int(scope, 2) for _ in range(self.r.randrange(1, 4))]
        n, run = self.store(scope, "l", "l", items, lambda e: [x[1](e) for x in items])
        return f"mut({n}) := ArrayList(i32).new(); " + " ".join(f"{n}.push({x[0]});" for x in items), run, False

    def s_token(self, scope, d, loop, own):
        a = self.int(scope, 2)
        n, run = self.store(scope, "t", "t", a, lambda e: self.m.make(a[1](e)), own)
        return f"{n} := tok({a[0]});", run, False

    def s_own(self, scope, d, loop, own):
        a, b = self.int(scope, 2), self.int(scope, 2)

        def make(e):
            x = self.m.make(a[1](e))
            return (x, self.holding([x], b[1], e))

        n, run = self.store(scope, "w", "o", a, make, own)
        return f"{n} := Own(t : tok({a[0]}), k : {b[0]});", run, False

    def s_mut_token(self, scope, d, loop, own):
        a, n = self.int(scope, 2), self.pick(scope, "M")
        if n and self.r.random() < 0.7:

            def assign(e):
                old, e[n][0] = e[n][0], self.m.make(a[1](e))
                self.m.drop(old)

            return f"{n} = tok({a[0]});", assign, False
        n, run = self.store(scope, "m", "M", a, lambda e: self.m.make(a[1](e)), own)
        return f"mut({n}) := tok({a[0]});", run, False

    def s_token_list(self, scope, d, loop, own):
        a, n = self.int(scope, 2), self.pick(scope, "L")
        if n and self.r.random() < 0.8:

            def push(e):
                e[n][0].append(self.m.make(a[1](e)))

            return f"{n}.push(tok({a[0]}));", push, False
        n = self.name("h")
        scope[n] = "L"
        own.append(n)

        def run(e):
            e[n] = [[]]
            e["owned"].append(n)
            push_first = self.m.make(a[1](e))
            e[n][0].append(push_first)

        return f"mut({n}) := ArrayList(Tok).new(); {n}.push(tok({a[0]}));", run, False

    def s_closure(self, scope, d, loop, own):
        """A closure over copies of some names."""
        q, held = self.name("z"), [n for n, k in scope.items() if k == "i"][:3]
        kind, self.kind = self.kind, None
        a = self.int({**{n: "i" for n in held}, q: "i"}, 2)
        self.kind = kind

        def make(e):
            copies = {n: e[n][0] for n in held}
            return lambda v: a[1]({**{n: [c] for n, c in copies.items()}, q: [v]})

        n, run = self.store(scope, "c", "f", a, make)
        captures = f"{{ {', '.join(held)} }}" if held else ""
        return f"({n} : Impl(Fn({q} : i32) -> i32)) = ({captures}({q} : i32) => ({a[0]}));", run, False

    def s_assign(self, scope, d, loop, own):
        n = self.pick(scope, "m")
        if not n:
            return None
        a = self.int(scope, 1)

        def run(e):
            e[n][0] = a[1](e)

        return f"{n} = {a[0]};", run, False

    def s_assign_field(self, scope, d, loop, own):
        n = self.pick(scope, "p")
        if not n:
            return None
        a, f = self.int(scope, 1), self.r.randrange(2)

        def run(e):
            v = a[1](e)
            e[n][0][f] = v

        return f"{n}.{'xy'[f]} = {a[0]};", run, False

    def s_change_list(self, scope, d, loop, own):
        n = self.pick(scope, "l")
        if not n:
            return None
        a = self.int(scope, 1)
        if self.r.random() < 0.5:
            return f"{n}.push({a[0]});", lambda e: e[n][0].append(a[1](e)), False
        size = self.name("s")  # the length is read before the element is lent for the write
        text, at = self.element(n, self.int(scope, 2))

        def run(e):
            v = a[1](e)  # the value first, then the place
            e[n][0][at(e, len(e[n][0]))] = v

        return f"{size} := {n}.len(); {n}({text.replace(f'{n}.len()', size)}) = {a[0]};", run, False

    def s_assign_shape(self, scope, d, loop, own):
        n = self.pick(scope, "e")
        if not n:
            return None
        a = self.shape(scope, 1)

        def run(e):
            e[n][0] = a[1](e)

        return f"{n} = {a[0]};", run, False

    def s_if(self, scope, d, loop, own):
        if d > 4:
            return None
        q, a = self.bool(scope, 1), self.block(scope, d, loop)
        b = self.block(scope, d, loop) if self.r.random() < 0.5 else None

        def run(e):
            if q[1](e):
                a[1](e)
            elif b:
                b[1](e)

        return f"if({q[0]}, {a[0]}" + (f", {b[0]});" if b else ");"), run, False

    def s_match(self, scope, d, loop, own):
        if d > 4:
            return None
        v = self.shape(scope, 1)
        arms, last = self.arms(scope, lambda s: self.block(s, d, loop))
        return f"match({v[0]}, {self.arms_text(arms, last)});", lambda e: self.run_arms(arms, last, v[1](e), e), False

    def s_while(self, scope, d, loop, own):
        if d > 3:
            return None
        n, count = self.name("j"), self.r.randrange(1, 5)
        body = self.block({**scope, n: "i"}, d, True)

        def run(e):
            for i in range(count):
                if not self.loop_body(body, {**e, n: [i]}):
                    break

        return f"(mut({n}) : i32) = i32(0); while({n} < i32({count}), {n} = ({n} + i32(1)), {body[0]});", run, False

    def s_for(self, scope, d, loop, own):
        xs = self.pick(scope, "l")
        if d > 3 or not xs:
            return None
        n = self.name("x")
        in_generator = self.kind == "gen"  # it holds no borrow of its own list across a `yield` (E0942)
        body = self.block({**{k: v for k, v in scope.items() if k != xs}, n: "i"}, d, True)

        def run(e):
            for x in list(e[xs][0]):
                if not self.loop_body(body, {**e, n: [x]}):
                    break

        if in_generator:
            i = self.name("i")
            return f"for({xs}.indices(), {i} => {{ {n} := {xs}({i}); {body[0][2:]});", run, False
        return f"for({xs}.iter().copied(), {n} => {body[0]});", run, False

    def s_leave(self, scope, d, loop, own):
        # Not as a statement of the outermost block, where nothing would follow it.
        if d == 1 or not self.kind:
            return None
        text, leave = self.way_out(scope, 1)
        return f"{text};", leave, True

    def s_move(self, scope, d, loop, own):
        found = [n for n in own if scope.get(n) == "t"]
        if not found:
            return None
        n = found[-1]
        del scope[n]
        to = self.pick(scope, "m")

        def run(e):
            v = e[n][0]
            self.release(e[n])
            if to:
                e[to][0] = v

        return f"{to or '_'} {'=' if to else ':='} take({n});", run, False

    def s_move_on_one_path(self, scope, d, loop, own):
        found = [n for n in own if scope.get(n) in ("t", "o")]
        if not found:
            return None
        n, q = self.r.choice(found), self.bool(scope, 1)
        callee = "own" if scope.pop(n) == "o" else "take"

        def run(e):
            q[1](e)
            self.release(e[n])  # in the callee, or where the two paths meet

        return f"if({q[0]}, {{ _ := {callee}({n}); }});", run, False

    def s_take_apart(self, scope, d, loop, own):
        found = [n for n in own if scope.get(n) == "o"]
        if not found:
            return None
        w = self.r.choice(found)
        del scope[w]
        t, k = self.name("t"), self.name("k")
        body = self.block({**scope, t: "t", k: "i"}, d, loop)

        def run(e):
            x, y = e[w][0]
            e[w][0] = None
            self.holding([x], body[1], {**e, t: [x], k: [y]})
            self.m.drop(x)

        return f"match({w}, {{ t : {t}, k : {k} }} => {body[0]});", run, False

    def s_generator(self, scope, d, loop, own):
        """A generator over copies of some names, consumed by a `for`."""
        if d > 3 or self.kind == "gen":
            return None
        held = [n for n, k in scope.items() if k == "i"][:3]
        outside = self.kind, self.in_task, self.in_loop
        self.kind, self.in_task, self.in_loop = "gen", False, False
        first = self.int({n: "i" for n in held}, 2)  # the item's type comes from a `yield`
        body = self.block({n: "i" for n in held}, 1, False, count=self.r.randrange(2, 6))
        self.kind, self.in_task, self.in_loop = outside
        n = self.name("g")
        consumer = self.block({**scope, n: "i"}, d, True)

        def run(e):
            copies = {n: [e[n][0]] for n in held}

            def items(g):
                g.give(first[1](copies))
                body[1]({**copies, "generator": g})

            source = Generator(items)
            try:
                while (v := source.next()) is not None:
                    if not self.loop_body(consumer, {**e, n: [v]}):
                        break
            finally:
                source.close()

        captures = f"{{ {', '.join(held)} }}" if held else ""
        return f"for(gen({captures}() => {{ yield({first[0]}); {body[0][2:]}), {n} => {consumer[0]});", run, False

    def s_wait(self, scope, d, loop, own):
        """A place where the body is left and entered again: `yield` in a generator, a wait in a task."""
        if self.kind == "gen":
            a = self.int(scope, 1)
            return f"yield({a[0]});", lambda e: e["generator"].give(a[1](e)), False
        return ("io_wait(e);", lambda e: None, False) if self.in_task and self.kind else None


class Function:
    """One function of the program: its text, and its run."""

    def __init__(self, index, rnd, machine, earlier):
        w = Writer(index, rnd, machine, earlier)
        self.name, self.task = f"fn{index}", rnd.random() < 0.3
        w.kind, w.in_task = "result" if rnd.random() < 0.4 else "value", self.task
        self.result = w.kind == "result"

        def tail(scope):
            a = w.int(scope, 1)
            return w.wrap_text(a[0]), lambda e: w.wrap(a[1](e))

        self.body = w.block({"a": "i", "b": "i"}, 0, False, count=rnd.randrange(3, 8), tail=tail)
        gives = "Result(i32, i32)" if self.result else "i32"
        body = self.body[0].replace("io_wait(e)", "e.await(yield_now(e))")
        parameters, call = "a : i32, b : i32", "a, b"
        inner = self.name + ("r" if self.result else "")
        self.text = ""
        if self.task:
            parameters, call = parameters + ", io : Io", "a, b, io"
            self.text = f"{self.name}t :: (fn({parameters}) -> Impl(Future({gives})))(io.async((e : Io) => {body}));\n"
            body = f"io.await({self.name}t({call}))"
        self.text += f"{inner} :: (fn({parameters}) -> {gives})({body});"
        if self.result:
            self.text += f"\n{self.name} :: (fn({parameters}) -> i32)(match({inner}({call}), .Ok(v) => v, .Err(w) => (w - i32(5000))));"

    def run(self, a, b):
        try:
            v = self.body[1]({"a": [a], "b": [b]})
        except Return as r:
            v = r.value
        if not self.result:
            return v
        return v[1] if v[0] == "ok" else v[1] - 5000


def program(seed, count):
    """The text of the program and its functions."""
    rnd, machine, functions = random.Random(seed), Machine(), []
    for i in range(count):
        functions.append(Function(i, rnd, machine, functions[-3:]))
    return HEAD + "\n".join(f.text for f in functions), functions, machine


def main_text(calls):
    return "\nmain :: (fn(io : Io) -> unit)({\n" + "\n".join(calls) + "\n});\nexport(main);\n"


def written(seed, count):
    """The whole program, and the lines that it has to print."""
    text, functions, machine = program(seed, count)
    calls, want = [], []
    for f in functions:
        for a, b in CALLS:
            io = ", io" if f.task else ""
            calls.append(f"  {{ v := {f.name}(i32({a}), i32({b}){io}); t := g_trace; k := g_alive; println(`{f.name}({a}, {b}) ${{v}} ${{t}} ${{k}}`); }};")
            want.append(f"{f.name}({a}, {b}) {f.run(a, b)} {machine.trace} {machine.alive}")
    return text + main_text(calls), want


def traced(seed, count, index, a, b):
    """The program that prints each event of one call, and the events it has to print."""
    text, functions, machine = program(seed, count)
    text = text.replace("say :: (fn(k : i32, v : i32) -> i32)({ note(k);", "say :: (fn(k : i32, v : i32) -> i32)({ note(k); println(`say ${k} ${v}`);")
    text = text.replace("yes :: (fn(k : i32, v : bool) -> bool)({ note(k);", "yes :: (fn(k : i32, v : bool) -> bool)({ note(k); println(`yes ${k} ${v}`);")
    text = text.replace("note(self.n); })", "note(self.n); n := self.n; println(`drop ${n}`); })")
    f = functions[index]
    v = f.run(a, b)
    io = ", io" if f.task else ""
    return text + main_text([f"  v := {f.name}(i32({a}), i32({b}){io});", "  println(`gave ${v}`);"]), machine.log + [f"gave {v}"]


ENV = {"yir": {}, "llvm": {"YO_BACKEND": "llvm"}}


def output(a, src, via):
    """The lines that the program prints, or what is wrong with it."""
    exe = src[:-3] + f".{via}.bin"
    env = {**os.environ, **ENV[via]}
    cmd = [a.yo, "compile", src, "-o", exe, "--cc", a.cc] + (["--std-path", a.std_path] if a.std_path else [])
    cmd += [] if a.no_sanitize or via == "llvm" else ["--sanitize", "address"]
    try:
        r = subprocess.run(cmd, env=env, capture_output=True, text=True, errors="replace", timeout=a.compile_timeout)
        if r.returncode:
            errors = [l for l in (r.stdout + r.stderr).splitlines() if "error" in l.lower() or "panic" in l.lower()]
            return None, "does not compile\n" + "\n".join(errors[:6])[:1500]
        r = subprocess.run([exe], capture_output=True, text=True, errors="replace", timeout=60)
    except subprocess.TimeoutExpired as e:
        return None, f"no end after {e.timeout:.0f} s: {' '.join(e.cmd[:2])}"
    finally:
        if os.path.exists(exe) and not a.keep:
            os.remove(exe)
    if r.returncode:
        return r.stdout.splitlines(), f"ended with {r.returncode}\n{r.stderr[:1500]}"
    return r.stdout.splitlines(), None


def first_difference(got, want):
    for i, w in enumerate(want):
        if i >= len(got) or got[i] != w:
            return i
    return None if len(got) == len(want) else len(want)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--yo", help="the compiler (not with --print)")
    ap.add_argument("--seed", type=int, default=0, help="the first seed; each program takes the next one")
    ap.add_argument("--programs", type=int, help="how many programs (8 without --seconds)")
    ap.add_argument("--seconds", type=float, help="start no program after this time")
    ap.add_argument("--functions", type=int, default=14)
    ap.add_argument("--jobs", type=int, default=2, help="programs at the same time")
    ap.add_argument("--via", default="yir")
    ap.add_argument("--cc", default="clang")
    ap.add_argument("--std-path")
    ap.add_argument("--no-sanitize", action="store_true")
    ap.add_argument("--compile-timeout", type=float, default=600)
    ap.add_argument("--out", help="where failing programs stay (default: a new temporary directory)")
    ap.add_argument("--keep", action="store_true", help="keep every program and binary")
    ap.add_argument("--print", action="store_true", help="print the program of --seed and stop")
    ap.add_argument("--trace", metavar="F,A,B", help="the events of one call of the program of --seed")
    a = ap.parse_args()
    if a.print:
        sys.stdout.write(written(a.seed, a.functions)[0])
        return 0
    if not a.yo:
        ap.error("--yo is needed")
    a.yo, a.std_path = os.path.abspath(a.yo) if os.sep in a.yo else a.yo, a.std_path and os.path.abspath(a.std_path)
    work = a.out or tempfile.mkdtemp(prefix="program-fuzz-")
    os.makedirs(work, exist_ok=True)
    if a.trace:
        text, want = traced(a.seed, a.functions, *map(int, a.trace.split(",")))
        src = os.path.join(work, f"trace-{a.seed}.yo")
        with open(src, "w") as f:
            f.write(text)
        got, why = output(a, src, a.via.split(",")[0])
        at = first_difference(got or [], want)
        print(f"{src}: {len(want)} events" + (f"\n{why}" if why else ""))
        if at is None:
            print("no difference")
            return 0
        for i in range(max(0, at - 5), at):
            print(f"  {want[i]}")
        print(f"then the program: {(got or [])[at:at + 5]}\n     the model:   {want[at:at + 5]}")
        return 1

    limit = a.programs or (None if a.seconds else 8)
    start, lock, state = time.monotonic(), threading.Lock(), {"next": 0, "red": 0, "done": 0}

    def worker():
        while True:
            with lock:
                if (limit is not None and state["next"] >= limit) or (a.seconds is not None and time.monotonic() - start >= a.seconds):
                    return
                seed = a.seed + state["next"]
                state["next"] += 1
                text, want = written(seed, a.functions)
            src = os.path.join(work, f"program-{seed}.yo")
            with open(src, "w") as f:
                f.write(text)
            red = False
            for via in a.via.split(","):
                got, why = output(a, src, via)
                at = first_difference(got or [], want) if got is not None else None
                if at is not None:
                    has = got[at] if at < len(got) else "nothing"
                    why = f"printed {has}\ninstead of {want[at] if at < len(want) else 'nothing'}" + (f"\n{why}" if why else "")
                if why:
                    red = True
                    print(f"FAIL seed {seed}, {via}: {src}\n{why}", flush=True)
            if not red and not a.keep:
                os.remove(src)
            with lock:
                state["done"] += 1
                state["red"] += red

    threads = [threading.Thread(target=worker) for _ in range(a.jobs)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    print(f"{state['done']} programs of {a.functions} functions, {state['red']} red, seeds {a.seed} to {a.seed + state['next'] - 1}")
    if state["red"]:
        print(f"the red ones are in {work}")
    return 1 if state["red"] or not state["done"] else 0


if __name__ == "__main__":
    sys.exit(main())
