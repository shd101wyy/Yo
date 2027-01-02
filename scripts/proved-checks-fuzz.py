#!/usr/bin/env python3
"""Generated programs whose proved checks run (PROOF_KERNEL section 11.6, net N4).

Each program has functions with random bodies (integers of five types, references, fields, arrays, lists,
options, boxes, cells, globals, traits, loops, calls of the earlier ones, places written by an address
that a destructor, a callee, a struct, a cell or a closure kept, parameters that name a global, calls of which
only the `ensures` are known; members that an impl leaves to the default of its trait;
tasks, generators and coroutines whose locals are lent before, after or in a loop around the moment in which they wait;
`unsafe` helpers that keep a reference, a cell or a closure behind a raw pointer and get it out again; allocators, destructors,
texts, copies, hashes and iterators of the program that write a place when the run time or std calls them; reads of a
`thread_local` or a C macro, and waits for a signal or for another thread, that run code) and random claims about them: `ensures` and `assert`. Most claims are false for some
input. The program is compiled with `--report`, and each function is run on many inputs, most of them values at the
ends of a type. A claim that is not proved may fail; the run goes on with the next input. A check that is proved and
fails is a fault of the prover, and the script names the program.

Three faults of v0.2.97's prover are shown to be found by it, 14 times in six programs (`--seed 7700 --later 0 --defaults 0`): a place
whose address a destructor kept; a global written by an address that something kept; and a parameter that is the
global which the body writes by its name. A prover that forgets what the drop of an argument writes after the callee's
`ensures` were checked is found, too (tried by breaking it), and so is one that takes any
function of a member's name for the member (4 times in 12 programs, `--seed 72000 --later 0 --defaults 1 --functions 20`).

    scripts/proved-checks-fuzz.py --yo <yo> --seconds 60 --seed <n>

runs for about a minute: no program is begun after that time. Each program has a seed of its own, counted from `--seed`,
and `--seed <n> --programs 1 --keep <dir>` writes and runs one of them again (with the same --functions).

`--shape nested` and `--shape integers` are the programs of proved_checks_shapes.py: values inside values, and the ten integer types at
their ends.

With `--erased` each program is also built with `--proved-checks erase`, and both builds must print the same: what a function gave
back, and where it stopped.

It ends with 3 when a proved check failed or the two builds differ, whatever else happened; with 4 when a program did not compile or ended
without naming a check; with 5 when nothing is wrong but the report left out a check that failed; else with 0.
"""
import argparse, os, random, re, subprocess, sys, tempfile, time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import proved_checks_shapes as shapes

# What a call gave back, for `--erased`: a build without its proved checks must say the same.
SAYS = '(_t : u32) = total; eprintln(`= ${_r} ${_t}`);'
INTS = ['u8', 'i8', 'u32', 'i32', 'usize']
BITS = {'u8': 8, 'i8': 8, 'u32': 32, 'i32': 32, 'usize': 64}
HEAD = '''{ getenv, atoi } :: import("std/libc/stdlib");
{ eprintln } :: import("std/fmt");
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ Cell } :: import("std/sync/cell");
{ RefCell } :: import("std/sync/refcell");
{ swap, replace } :: import("std/mem");
// Not std/env, which costs a fifth of the time of a compile.
_given :: (fn(name : &str) -> usize)({
  text := name.to_owned().to_cstr_checked().unwrap();
  match(unsafe(getenv((*char)(text.ptr().unwrap()))), .Some(v) => usize(unsafe(atoi(v))), .None => usize(0))
});
Rec :: struct(f : i32, g : u8);
derive(Rec, Copy, Clone);
(mut(kept_at) : ?*u32) = .None;
Leaver :: struct(n : u32);
impl(
  Leaver,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      kept_at = .Some(unsafe(addr_of(self.n)));
    })
  )
);
Holder :: struct(d : Leaver, m : u32);
Two :: struct(a : u32, b : u32);
pick :: (fn(p : &mut Two, first : bool) -> &mut u32)(if(first, &mut p.a, &mut p.b));
// Two globals: `total` is written by its name, and both by an address that something kept.
(mut(total) : u32) = u32(0);
(fixed : u32) = u32(5);
keep_total :: (fn() -> unit)({
  kept_at = .Some(unsafe(addr_of(total)));
});
keep_fixed :: (fn() -> unit)({
  kept_at = .Some(unsafe(addr_of(fixed)));
});
Bumps :: trait(bump : (fn(self : &mut Self, by : u32) -> unit));
impl(Two, Bumps(bump : (fn(self : &mut Self, by : u32) -> unit)({
  self.a = self.a.wrapping_add(by);
  total = total.wrapping_add(by);
})));
bump_it :: (fn(generic(T : Type), x : &mut T, by : u32, where(T <: Bumps)) -> unit)(x.bump(by));
bump_dyn :: (fn(x : &mut Dyn(Bumps), by : u32) -> unit)(x.bump(by));
again :: (fn(x : &mut u32, n : u32) -> unit)(if(n != u32(0), {
  x.* = x.*.wrapping_add(n);
  recur(&mut x.*, n - u32(1));
}));
Keeper :: struct(_p : *u32);
eat :: (fn(d : Leaver) -> unit)(());
eat_holder :: (fn(h : Holder) -> unit)(());
keep :: (fn(p : &mut u32) -> unit)({
  kept_at = .Some(unsafe(addr_of(p.*)));
});
poke :: (fn(v : u32) -> unit)(match(kept_at, .Some(p) => unsafe({ p.* = v; }), .None => ()));
call_it :: (fn(f : &mut Impl(FnMut(w : u32) -> unit), v : u32) -> unit)(f(v));
poke_kept :: (fn(k : &Keeper, v : u32) -> unit)(unsafe({ k._p.* = v; }));
// Functions that a proof does not walk into, since each takes an address: what is known of a call is their `ensures`.
// The drop of a parameter runs after the `ensures` were checked, and writes what they speak of.
Late :: struct(_at : *u32);
impl(
  Late,
  Drop(
    drop : (fn(self : &mut Self) -> unit)(unsafe({ self._at.* = self._at.*.wrapping_add(u32(1)); }))
  )
);
grow :: (fn(p : &mut u32, by : u32, ensures(p.* == old(p.*).wrapping_add(by)), ensures(r == old(p.*))) -> (r : u32))({
  mut(far) := by;
  consume(unsafe(addr_of(far)));
  was := p.*;
  p.* = was.wrapping_add(by);
  was
});
grow_late :: (fn(p : &mut u32, _late : Late, by : u32, ensures(p.* == old(p.*).wrapping_add(by))) -> unit)({
  mut(far) := by;
  consume(unsafe(addr_of(far)));
  p.* = p.*.wrapping_add(by);
});
set_total :: (fn(v : u32, ensures(total == v)) -> unit)({
  mut(far) := v;
  consume(unsafe(addr_of(far)));
  total = v;
});
set_total_late :: (fn(_late : Late, v : u32, ensures(total == v)) -> unit)({
  mut(far) := v;
  consume(unsafe(addr_of(far)));
  total = v;
});
// Several returns: what holds at one of them is not said by the others.
low :: (fn(p : &mut u32, v : u32, requires(v < u32(100)), ensures(r <= v), ensures((p.* == v) || (r == u32(0)))) -> (r : u32))({
  mut(far) := v;
  consume(unsafe(addr_of(far)));
  if((v & u32(1)) == u32(1), {
    return(u32(0));
  });
  p.* = v;
  if(v > u32(9), {
    return(u32(9));
  });
  v
});
kept :: (fn(p : &mut u32) -> bool)({
  keep(&mut p.*);
  true
});
// Writes over what lies where a moved value was.
clobber :: (fn() -> unit)({
  mut(xs) := Array(u32, usize(64)).fill(u32(4294967295));
  xs(usize(total) % usize(64)) = total;
  consume(xs(usize(fixed) % usize(64)));
});
_edge :: (fn(h : u64) -> u64)({
  k := (h % u64(16));
  v := (h / u64(16));
  cond((k < u64(6)) => (v % u64(4)), (k < u64(9)) => u64(0).wrapping_sub(v % u64(3)), (k < u64(12)) => (u64(1) << (v % u64(64))), (k < u64(14)) => (u64(1) << (v % u64(64))).wrapping_sub(u64(1)), true => v)
});
_mix :: (fn(a : usize, b : usize, c : usize) -> u64)({
  mut(h) := ((u64(a).wrapping_mul(u64(11400714819323198485)) ^ u64(b).wrapping_mul(u64(13787848793156543929))) ^ u64(c).wrapping_mul(u64(10723151780598845931)));
  h = (h ^ (h >> u64(31))).wrapping_mul(u64(2246822519));
  h = (h ^ (h >> u64(29))).wrapping_mul(u64(3266489917));
  h ^ (h >> u64(32))
});
'''


class Fn:
    """One function: its parameters, and its text."""

    def __init__(self, rnd, n, earlier):
        self.rnd, self.n, self.earlier, self.names = rnd, n, earlier, 0
        self.params = []  # (name, type), a type of INTS, '&mut <int>' or '&mut Rec'
        self.vars = {t: [] for t in INTS}  # places to read
        self.mut = {t: [] for t in INTS}  # places to write
        self.keeps = False  # whether it, or one it calls, leaves an address in the global
        # Whether its caller has kept the address of a global, which it writes without a word of that.
        self.handed = rnd.random() < 0.25
        self.apart = int(self.handed)  # inside, no way out of the block and no other address in the global
        self.held = []  # (name, 'array' of 3, 'list' or 'option', type of what it holds)
        self.budget = rnd.randint(2, 9)
        for _ in range(rnd.randint(1, 3)):
            t = rnd.choice(INTS)
            self.param(t)
        if rnd.random() < 0.5:
            self.param('&mut ' + rnd.choice(INTS + ['u32', 'u32']))
        if rnd.random() < 0.35:
            self.param('&mut Rec')
        self.vars['u32'] += ['total', 'fixed']
        self.ret = rnd.choice(INTS)
        clauses = []
        if rnd.random() < 0.6:
            t, v = rnd.choice([(t, v) for t in INTS for v in self.vars[t]])
            clauses.append(f'requires({v} {rnd.choice(["<", "<=", "!=", ">"])} {self.lit(t)})')
        olds = {v: f'old({v})' for t in INTS for v in self.mut[t]}
        olds.update(total='old(total)', fixed='old(fixed)')
        entry = {t: list(self.vars[t]) for t in INTS}
        body = [f'{self.local(t, self.expr(t))}' for t in sorted({self.ret, rnd.choice(INTS)})]
        # A claim that fails ends the run, so what is to be looked at stands early, and claims are few.
        if self.own_places() and rnd.random() < 0.6:
            body.append(self.own(1))
        if rnd.random() < 0.3:
            body.append(self.promise(1))
        body += self.block(1)
        if rnd.random() < 0.4:
            body.append(self.claim_stmt())
        body.append(self.expr(self.ret, 1) if rnd.random() < 0.3 else rnd.choice(self.vars_seen(self.ret)))
        self.vars = entry
        for _ in range(rnd.choice([1, 1, 1, 2])):
            if olds and rnd.random() < 0.5:
                v = rnd.choice(sorted(olds))
                clauses.append(f'ensures({v} {self.rel()} {olds[v]})')
            else:
                side = rnd.choice(self.vars[self.ret] or [self.lit(self.ret)])
                clauses.append(f'ensures(r {self.rel()} {rnd.choice([side, self.lit(self.ret), self.expr(self.ret, 1)])})')
        ps = ', '.join([f'{p} : {t}' for p, t in self.params] + clauses)
        self.text = f'fn{n} :: (fn({ps}) -> (r : {self.ret}))({{\n  ' + ';\n  '.join(body) + '\n});\n'

    def vars_seen(self, t):
        return self.vars[t] or [self.lit(t)]

    def name(self):
        self.names += 1
        return f'v{self.names}'

    def param(self, t):
        p = f'p{len(self.params)}'
        self.params.append((p, t))
        if t == '&mut Rec':
            for ty, place in (('i32', f'{p}.f'), ('u8', f'{p}.g')):
                self.vars[ty].append(place)
                self.mut[ty].append(place)
        elif t.startswith('&mut '):
            self.vars[t[5:]].append(f'{p}.*')
            self.mut[t[5:]].append(f'{p}.*')
        else:
            self.vars[t].append(p)

    def rel(self):
        return self.rnd.choice(['==', '<=', '>=', '<=', '>=', '!=', '<', '>'])

    def var(self, t):
        """A place of type `t`, so that nothing is computed at compile time."""
        o = [v for v in INTS if self.vars[v]]
        return self.rnd.choice(self.vars[t]) if self.vars[t] else f'{t}({self.rnd.choice(self.vars[self.rnd.choice(o)])})'

    def same(self):
        """How a place is compared with what it was: a place taken for unchanged is what a prover gets wrong."""
        return self.rnd.choice(['==', '==', '<=', '>=', self.rel()])

    def lit(self, t):
        top = (1 << (BITS[t] - (t[0] == 'i'))) - 1
        v = self.rnd.choice([0, 1, 2, 3, 5, 7, 16, 100, top, top - 1, top // 2])
        return f'{t}({v})'

    def expr(self, t, deep=2):
        rnd = self.rnd
        k = rnd.random()
        x = self.var(t)
        if deep == 0 or k < 0.35:
            return rnd.choice(self.vars_seen(t)) if rnd.random() < 0.7 else self.lit(t)
        a, b = self.expr(t, deep - 1), self.expr(t, deep - 1)
        if k < 0.6:
            return f'{a}.wrapping_{rnd.choice(["add", "sub", "add", "sub", "mul"])}({b})'
        if k < 0.67:
            return rnd.choice([f'({x} {rnd.choice(["+", "-", "*"])} {b})', f'({a} {rnd.choice(["+", "-"])} {x})'])
        if k < 0.77:
            return f'({x} {rnd.choice(["/", "%"])} {self.var(t) if rnd.random() < 0.1 else rnd.choice([t + "(" + str(rnd.choice([1, 2, 3, 7, 16])) + ")"])})'
        if k < 0.9:
            return f'({a} {rnd.choice(["&", "|", "^"])} {b})'
        if k < 0.95:
            return f'({self.var(t)} {rnd.choice(["<<", ">>"])} ({x} % {t}({BITS[t] if t != "i8" else 7})))'
        o = rnd.choice(INTS)
        return f'{t}({self.var(o)})' if o != t else a

    def cond(self):
        t = self.rnd.choice(INTS)
        c = f'({self.expr(t, 1)} {self.rel()} {self.expr(t, 1)})'
        if self.rnd.random() < 0.25:
            c = f'({c} {self.rnd.choice(["&&", "||"])} {self.cond()})'
        return c

    def local(self, t, e):
        v = self.name()
        self.vars[t].append(v)
        self.mut[t].append(v)
        return f'(mut({v}) : {t}) = {e}'

    def write(self):
        t = self.rnd.choice([t for t in INTS if self.mut[t]])
        return t, self.rnd.choice(self.mut[t])

    def claim_stmt(self):
        t = self.rnd.choice([t for t in INTS if self.vars[t]])
        a = self.rnd.choice(self.vars[t])
        return f'assert({a} {self.rel()} {self.expr(t, self.rnd.randint(0, 1))}, "claimed")'

    def scoped(self, make):
        keep = {t: list(v) for t, v in self.vars.items()}, {t: list(v) for t, v in self.mut.items()}, list(self.held)
        out = make()
        self.vars, self.mut, self.held = keep
        return out

    def block(self, depth):
        out = []
        for _ in range(self.rnd.randint(1, 4)):
            if self.budget <= 0:
                break
            self.budget -= 1
            out.append(self.stmt(depth))
        return out or [self.claim_stmt()]

    def inner(self, depth, before=()):
        return '{ ' + '; '.join(list(before) + self.scoped(lambda: self.block(depth + 1))) + '; }'

    def call(self):
        able = [f for f in self.earlier if not f.handed and not (self.apart and f.keeps)]
        if not able:
            return self.claim_stmt()
        f = self.rnd.choice(able)
        self.keeps = self.keeps or f.keeps
        out, args, taken = [], [], set()
        for _, t in f.params:
            if t == '&mut Rec':
                v = self.name()
                out.append(f'mut({v}) := Rec(f : {self.expr("i32", 0)}, g : {self.expr("u8", 0)})')
                args.append(f'&mut {v}')
            elif t.startswith('&mut '):
                free = [p for p in self.mut[t[5:]] if p.split('.')[0] not in taken]
                if free:
                    p = self.rnd.choice(free)
                    taken.add(p.split('.')[0])
                    args.append(f'&mut {p}')
                else:
                    v = self.name()
                    out.append(f'(mut({v}) : {t[5:]}) = {self.expr(t[5:], 0)}')
                    args.append(f'&mut {v}')
            else:
                v = self.name()
                out.append(f'{v} := {self.expr(t, 1)}')
                args.append(v)
        v = self.name()
        out.append(f'(mut({v}) : {f.ret}) = fn{f.n}({", ".join(args)})')
        self.vars[f.ret].append(v)
        self.mut[f.ret].append(v)
        return ';\n  '.join(out)

    def holder(self, depth):
        """A statement about an array, a list or an option."""
        rnd = self.rnd
        if not self.held or rnd.random() < 0.3:
            v, t, kind = self.name(), rnd.choice(INTS), rnd.choice(['array', 'list', 'option'])
            self.held.append((v, kind, t))
            if kind == 'array':
                return f'(mut({v}) : [{t} ; 3]) = [{", ".join(self.expr(t, 1) for _ in range(3))}]'
            if kind == 'option':
                return f'(mut({v}) : Option({t})) = if({self.cond()}, .Some({self.expr(t, 1)}), .None)'
            return ';\n  '.join([f'mut({v}) := ArrayList({t}).new()'] + [f'{v}.push({self.expr(t, 1)})' for _ in range(rnd.randint(0, 3))])
        v, kind, t = rnd.choice(self.held)
        k = rnd.random()
        if kind == 'option':
            if k < 0.3:
                return f'{v} = {rnd.choice([f".Some({self.expr(t, 1)})", ".None"])}'
            if k < 0.6:
                if rnd.random() < 0.4:
                    taken = self.local(t, f'{v}.take().unwrap_or({self.expr(t, 0)})')
                    return f'{taken};\n  assert({v}.is_none() == {rnd.choice(["true", self.cond()])}, "claimed")'
                return self.local(t, f'match({v}, .Some(x) => x, .None => {self.expr(t, 1)})')
            w = self.name()
            def some():
                self.vars[t].append(w)
                return self.inner(depth)
            return f'match({v}, .Some({w}) => {self.scoped(some)}, .None => {self.inner(depth)})'
        at = rnd.choice(['usize(0)', 'usize(1)', f'({self.var("usize")} % {"usize(3)" if kind == "array" else v + ".len()"})', self.var('usize')])
        if k < 0.35:
            return self.local(t, f'{v}({at})')
        if k < 0.7:
            e = self.name()
            return f'{e} := {self.expr(t, 1)};\n  {v}({at}) = {e}'
        if kind == 'array':
            return f'assert({v}({at}) {self.rel()} {self.expr(t, 0)}, "claimed")'
        if k < 0.75:
            s = self.local(t, self.expr(t, 0))
            place = self.mut[t][-1]
            return f'{s};\n  for({v}.iter(), w => {{ {place} = {place}.wrapping_add(w.*); }})'
        if k < 0.82:
            return f'{v}.push({self.expr(t, 1)})'
        if k < 0.9:
            return self.local(t, f'{v}.pop().unwrap_or({self.expr(t, 0)})')
        return self.local('usize', f'{v}.len()')

    def straight(self, depth):
        """Statements with one way out, during which the global keeps its address."""
        self.apart += 1
        out = [self.stmt(3) for _ in range(self.rnd.randint(0, 2))]
        self.apart -= 1
        return out

    def poked(self, depth):
        """A write by the address that the caller kept, and a claim about a global or a parameter that may be it."""
        before, place = self.name(), self.rnd.choice(['total', 'fixed', 'fixed'] + [p for p in self.vars['u32'] if p.endswith('.*')])
        out = [f'{before} := {place}'] + self.straight(depth) + [f'poke({self.expr("u32", 1)})']
        self.vars['u32'].append(before)
        return ';\n  '.join(out + [f'assert({place} {self.same()} {before}, "claimed")'])

    def two_names(self, depth):
        """A write of a place by an address that something kept, and claims about the place.

        The storage of the place is there at each write: what a destructor or a callee left in the global is used in the
        same block, and nothing in between leaves the block or keeps another address."""
        rnd, e = self.rnd, lambda: self.expr('u32', 1)
        k = rnd.choice(['drop', 'way', 'part', 'lent', 'keeper', 'cell', 'closure', 'total', 'fixed'])
        out, x = [], self.name()
        write = f'poke({e()})'
        if k in ('drop', 'way', 'part', 'lent', 'total', 'fixed'):
            if self.apart:
                return self.claim_stmt()
            self.keeps = True
        if k == 'cell':
            y = self.name()
            out += [f'{x} := Rc.new(Cell(u32).new({e()}))', f'{y} := Rc.clone({x})']
            before = self.name()
            out.append(f'{before} := {x}.*.get()')
            self.vars['u32'].append(before)
            out += self.straight(depth)
            out.append(f'{rnd.choice([x, y])}.*.set({e()})')
            out.append(f'assert({rnd.choice([x, y])}.*.get() {self.same()} {before}, "claimed")')
            out.append(self.local('u32', f'{x}.*.get()'))
            return ';\n  '.join(out)
        if k in ('total', 'fixed'):
            place = k
            out.append(f'keep_{k}()')
        elif k in ('lent', 'keeper', 'closure'):
            if not self.mut['u32']:
                out.append(self.local('u32', e()))
            place = rnd.choice(self.mut['u32'])
            if k == 'lent':
                out.append(f'keep(&mut {place})')
            elif k == 'keeper':
                out.append(f'{x} := Keeper(_p : unsafe(addr_of({place})))')
                write = f'poke_kept(&{x}, {e()})'
            else:
                v = self.name()
                out.append(f'{v} := {e()}')
                write = f'call_it(&mut ({{ y : &mut {place} }}(w) => {{ y.* = w; }}), {v})'
        else:
            whole = (lambda: f'Holder(d : Leaver(n : {e()}), m : {e()})') if k == 'part' else (lambda: f'Leaver(n : {e()})')
            place = f'{x}.d.n' if k == 'part' else f'{x}.n'
            out.append(f'mut({x}) := {whole()}')
            if k == 'way' or (k == 'part' and rnd.random() < 0.5):
                c = self.name()
                out += [f'{c} := {self.cond()}', f'if({c}, {"eat_holder" if k == "part" else "eat"}({x}))']
                write = f'if(!{c}, poke({e()}))'
            else:
                out.append(f'consume({x})')
            out.append(f'{x} = {whole()}')
            self.vars['u32'].append(place)
            self.mut['u32'].append(place)
        before = self.name()
        if k != 'closure':
            out.append(f'{before} := {place}')
            self.vars['u32'].append(before)
            out += self.straight(depth)
        out.append(write)
        out.append(f'assert({place} {self.same()} {rnd.choice([before if k != "closure" else self.lit("u32"), self.expr("u32", 0)])}, "claimed")')
        return ';\n  '.join(out)

    def own_places(self):
        return [p for p in self.mut['u32'] if p.startswith('p') and p.endswith('.*')]

    def own(self, depth):
        """A parameter that may be the global: one is written, then the other, and the first is read."""
        one, two = self.rnd.sample([self.rnd.choice(self.own_places()), 'total'], 2)
        before = self.name()
        out = [f'{one} = {self.expr("u32", 1)}'] if self.rnd.random() < 0.6 else []
        out.append(f'{before} := {one}')
        self.vars['u32'].append(before)
        out += self.straight(depth) if self.rnd.random() < 0.5 else []
        write = f'{two} = {self.expr("u32", 1)}'
        if self.rnd.random() < 0.3:
            write = f'if({self.cond()}, {{ {write}; }})'
        return ';\n  '.join(out + [write, f'assert({one} {self.same()} {before}, "claimed")'])

    def promise(self, depth):
        """A call of which its `ensures` are known, and claims that follow from them or not quite."""
        rnd, x, before, by, r = self.rnd, self.name(), self.name(), self.name(), self.name()
        k = rnd.choice(['grow', 'grow_late', 'set_total', 'set_total_late', 'low'])
        place = 'total' if k.startswith('set') else x
        out = [f'{by} := {self.expr("u32", 1)}'] + ([] if place == 'total' else [f'(mut({x}) : u32) = {self.expr("u32", 1)}'])
        out.append(f'{before} := {place}')
        if place != 'total':
            self.vars['u32'].append(x)
            self.mut['u32'].append(x)
        # The global may be the parameter, too.
        self.vars['u32'] += [before, by]
        lent = '&mut addr_of(total).*' if place != 'total' and rnd.random() < 0.3 else f'&mut {x}'
        seen = 'total' if 'total' in lent else place
        call = lambda c: f'unsafe({c})' if 'total' in lent else c
        if seen != place:
            out.append(f'total = {before}')
        after = f'{before}.wrapping_add({by})'
        if k == 'grow':
            out.append(f'{r} := ' + call(f'grow({lent}, {by})'))
            claims = [f'{seen} == {after}', f'{r} == {before}', f'{seen} {self.same()} {before}', f'{seen} >= {r}', f'{seen}.wrapping_sub({by}) == {r}']
        elif k == 'grow_late':
            late = self.name()
            out += [f'{late} := Late(_at : unsafe(addr_of({seen})))', call(f'grow_late({lent}, {late}, {by})')]
            claims = [f'{seen} == {after}', f'{seen} == {after}.wrapping_add(u32(1))', f'{seen} {self.same()} {before}']
        elif k == 'low':
            out.append(f'{r} := ' + call(f'low({lent}, ({by} % u32({rnd.choice([100, 100, 101, 8])})))'))
            claims = [f'{r} <= u32(99)', f'{r} <= u32(9)', f'({seen} == ({by} % u32(100))) || ({r} == u32(0))', f'{seen} == ({by} % u32(100))', f'{seen} {self.same()} {before}', f'{r} == {seen}']
        else:
            if k == 'set_total_late':
                late = self.name()
                out += [f'{late} := Late(_at : unsafe(addr_of(total)))', f'{k}({late}, {by})']
            else:
                out.append(f'{k}({by})')
            claims = [f'total == {by}', f'total == {by}.wrapping_add(u32(1))', f'total {self.same()} {before}']
        if rnd.random() < 0.3:
            out += self.straight(depth)
        return ';\n  '.join(out + [f'assert({c}, "claimed")' for c in rnd.sample(claims, rnd.choice([1, 2]))])

    def others(self, depth):
        """A global, a box, a cell with a closure, an option by reference, a trait's method, recursion."""
        rnd, x, e = self.rnd, self.name(), lambda: self.expr('u32', 1)
        k = rnd.choice(['global', 'global', 'global', 'box', 'refcell', 'option', 'trait', 'dyn', 'again'])
        before = self.name()
        if k in ('trait', 'dyn'):
            f = rnd.choice(['a', 'b'])
            lent = f'bump_it(&mut {x}, {e()})' if k == 'trait' else f'bump_dyn(dyn(&mut {x}), {e()})'
            out = [f'mut({x}) := Two(a : {e()}, b : {e()})', f'{before} := {x}.{f}', lent, f'assert({x}.{f} {self.same()} {before}, "claimed")']
            self.vars['u32'] += [f'{x}.a', f'{x}.b']
            self.mut['u32'] += [f'{x}.a', f'{x}.b']
        elif k == 'box':
            out = [f'mut({x}) := Box(u32).new({e()})', f'{before} := {x}.*']
            self.vars['u32'].append(f'{x}.*')
            # No local borrow reaches into a box, so it is written here alone.
            out += self.straight(depth) + [f'{x}.* = {rnd.choice([before, e(), e()])}', f'assert({x}.* {self.same()} {before}, "claimed")']
        elif k == 'refcell':
            y, v = self.name(), self.name()
            out = [f'{x} := Rc.new(RefCell(u32).new({e()}))', f'{y} := Rc.clone({x})', f'{before} := {x}.*.with(c => c.*)', f'{v} := {e()}',
                   f'{y}.*.with_mut({{ {v} }}(c) => {{ c.* = c.*.wrapping_add({v}); }})', f'assert({x}.*.with(c => c.*) {self.same()} {before}, "claimed")']
        elif k == 'option':
            out = [f'{before} := {e()}', f'(mut({x}) : Option(u32)) = if({self.cond()}, .Some({e()}), .None)', f'match(&mut {x}, .Some(w) => {{ w.* = {before}; }}, .None => ())',
                   f'assert(match({x}, .Some(w) => (w {self.rel()} {rnd.choice([before, e()])}), .None => {rnd.choice(["true", self.cond()])}), "claimed")']
        elif k == 'global':
            # A place that may be the global too: a parameter whose caller made it of the global's address.
            if self.own_places() and rnd.random() < 0.7:
                return self.own(depth)
            place = rnd.choice([p for p in self.vars['u32'] if p.endswith('.*')] or ['total'])
            out = [f'{before} := {place}', self.call() if self.earlier and rnd.random() < 0.4 else f'total = {rnd.choice([e(), f"total.wrapping_add({e()})"])}']
            out.append(f'assert({place} {self.same()} {before}, "claimed")')
        else:
            out = [self.local('u32', e())]
            place = self.mut['u32'][-1]
            out += [f'{before} := {place}', f'again(&mut {place}, ({self.var("u32")} % u32(4)))', f'assert({place} {self.same()} {before}, "claimed")']
        self.vars['u32'].append(before)
        return ';\n  '.join(out)

    def lending(self):
        """Two places that std exchanges, or a `&mut` that a callee gives back."""
        rnd, x = self.rnd, self.name()
        t = rnd.choice(INTS)
        roots = sorted({p.split('.')[0] for p in self.mut[t]})
        if len(roots) < 2 or rnd.random() < 0.4:
            q = self.name()
            out = [f'mut({x}) := Two(a : {self.expr("u32", 1)}, b : {self.expr("u32", 1)})', f'{q} := pick(&mut {x}, {self.cond()})', f'{q}.* = {q}.*.wrapping_add(u32({rnd.randint(1, 3)}))']
            for p in ('a', 'b'):
                self.vars['u32'].append(f'{x}.{p}')
                self.mut['u32'].append(f'{x}.{p}')
            return ';\n  '.join(out + [f'assert({x}.{rnd.choice("ab")} {self.rel()} {self.expr("u32", 1)}, "claimed")'])
        a, b = (rnd.choice([p for p in self.mut[t] if p.split('.')[0] == r]) for r in rnd.sample(roots, 2))
        was = self.name()
        out = [f'{was} := {a}']
        self.vars[t].append(was)
        if rnd.random() < 0.5:
            out.append(f'swap(&mut {a}, &mut {b})')
        else:
            out += [f'{x} := {self.expr(t, 1)}', f'{b} = replace(&mut {a}, {x})']
        return ';\n  '.join(out + [f'assert({rnd.choice([a, b])} {self.rel()} {rnd.choice([was, self.expr(t, 0)])}, "claimed")'])

    def loop(self, depth):
        i, t = self.name(), self.rnd.choice(['u8', 'usize', 'u32', 'i32'])
        end = self.rnd.choice([f'({self.var(t)} % {t}(9))', f'{t}({self.rnd.randint(0, 9)})'])
        n = self.name()
        def make():
            self.vars[t] += [i, n]
            before = []
            if self.rnd.random() < 0.3 and not self.apart:
                before.append(f'if({self.cond()}, {{ {self.rnd.choice(["break", "continue"])}; }})')
            if self.rnd.random() < 0.2:
                before.append(self.claim_stmt())
            return self.inner(depth, before)
        start = self.rnd.choice([0, 0, 0, 1])
        body = self.scoped(make)
        step = self.rnd.choice([f'({i} + {t}(1))', f'{i}.wrapping_add({t}(1))'])
        out = f'{n} := {end};\n  (mut({i}) : {t}) = {t}({start});\n  while({i} < {n}, {i} = {step}, {body})'
        self.vars[t] += [i, n]
        return out

    def stmt(self, depth):
        k = self.rnd.random()
        if k < 0.10:
            t = self.rnd.choice(INTS)
            return self.local(t, self.expr(t))
        if k < 0.30:
            t, p = self.write()
            return f'{p} = {self.expr(t)}'
        if k < 0.36:
            t, p = self.write()
            q = self.name()
            e = self.name()
            return f'{e} := {self.expr(t)};\n  {q} := &mut {p};\n  {q}.* = {q}.*.wrapping_add({e})'
        if k < 0.49 and depth < 4:
            c = self.cond()
            if self.rnd.random() < 0.5:
                return f'if({c}, {self.inner(depth)})'
            return f'if({c}, {self.inner(depth)}, {self.inner(depth)})'
        if k < 0.52 and not self.apart:
            return f'if({self.cond()}, {{ return({self.expr(self.ret, 1)}); }})'
        if k < 0.63 and depth < 3:
            return self.loop(depth)
        if k < 0.70 and self.earlier:
            return self.call()
        if k < 0.83:
            return self.poked(depth) if self.handed and self.rnd.random() < 0.7 else self.two_names(depth)
        if k < 0.87:
            return self.lending()
        if k < 0.93:
            return self.promise(depth) if self.rnd.random() < 0.3 else self.others(depth)
        if k < 0.97:
            return self.holder(depth)
        return self.claim_stmt()

    def run(self):
        out, args, twice = [], [], None
        for k, (p, t) in enumerate(self.params):
            pick = lambda j, ty: f'{ty}(_edge(_mix(usize({self.n}), k, usize({j}))))'
            if t == '&mut Rec':
                out.append(f'mut({p}) := Rec(f : {pick(k, "i32")}, g : {pick(k + 10, "u8")})')
                args.append(f'&mut {p}')
            elif t.startswith('&mut '):
                out.append(f'(mut({p}) : {t[5:]}) = {pick(k, t[5:])}')
                args.append(f'&mut {p}')
                twice = len(args) - 1 if t == '&mut u32' else twice
            else:
                args.append(pick(k, t))
        out.append(f'total = {pick(20, "u32")}')
        if self.handed:
            out.append(self.rnd.choice(['keep_total()', 'keep_fixed()']))
        name = lambda xs: f'fn{self.n}({", ".join(xs)})'
        if twice is None:
            out.append(f'_r := {name(args)}')
        else:
            # Every other time the parameter is a second name of the global.
            both = args[:twice] + ['&mut addr_of(total).*'] + args[twice + 1:]
            out.append(f'_r := if((k % usize(2)) == usize(0), unsafe({name(both)}), {name(args)})')
        return f'    if(which == usize({self.n}), {{ ' + '; '.join(out) + f'; {SAYS} }});\n'


class Later:
    """A function whose locals are lent somewhere: not yet, in the other arm, in the next turn of a loop, or while it waits.

    Its body is a function's, a task's, a generator's or a coroutine's. Whatever writes through the kept address runs in
    between: a call, another task, the caller of `next` or of `resume`."""

    def __init__(self, rnd, n):
        self.rnd, self.n, self.names, self.text = rnd, n, 0, ''
        self.kind = rnd.choice(['plain', 'task', 'task', 'gen', 'gen', 'coro'])
        # What moves between two steps leaves its old addresses behind, so nothing keeps one there.
        self.moves = self.kind in ('gen', 'coro') and rnd.random() < 0.4
        self.locals = [f'x{i}' for i in range(rnd.randint(1, 3))]
        self.budget = rnd.randint(4, 12)
        body = [f'(mut({x}) : u32) = {rnd.choice(["p0", "p1", self.lit()])}' for x in self.locals] + ['kept_at = .None'] + self.block(0, False)
        x = rnd.choice(self.locals)
        body.append(f'assert({x} {self.same()} {self.expr()}, "claimed")')
        p = 'p0 : u32, p1 : u32'
        lines = ';\n  '.join(body)
        if self.kind == 'plain':
            self.text = f'fn{n} :: (fn({p}) -> u32)({{\n  {lines};\n  {x}\n}});\n'
        elif self.kind == 'task':
            self.text = f'fn{n} :: (fn({p}, io : Io) -> u32)(io.await(io.async({{ p0, p1 }}(io) => {{\n  {lines};\n  {x}\n}})));\n'
        elif self.kind == 'gen':
            self.text = f'it{n} :: (fn({p}) -> Impl(Iterator(Item :: u32)))(gen({{ p0, p1 }}() => {{\n  {lines};\n  yield({x});\n}}));\n'
            step = 'match(g.next(), .Some(v) => { last = v; }, .None => { break; })'
        else:
            self.text = f'it{n} :: (fn({p}) -> Impl(Coroutine(u32)(Yield :: u32, Return :: u32)))(coro({{ p0, p1 }}(first : u32) => {{\n  consume(first);\n  {lines};\n  {x}\n}}));\n'
            step = 'match(g.resume(p1.wrapping_add(last)), .Yielded(v) => { last = v; }, .Complete(_) => { break; })'
        if self.kind in ('gen', 'coro'):
            between = rnd.choice(['poke(p0)', 'poke(last)', 'total = p1', 'poke(turn.wrapping_mul(p1))'])
            if self.moves:
                move = 'mut(h) := g;\n    clobber();\n    '
                again = step.replace('g.', 'h.')
                self.text += (f'fn{n} :: (fn({p}) -> u32)({{\n  (mut(last) : u32) = p0;\n  mut(g) := it{n}(p0, p1);\n  (mut(turn) : u32) = u32(0);\n'
                              f'  while(turn < u32({rnd.randint(1, 3)}), turn = (turn + u32(1)), {{\n    {step.replace("break", "return(last)")};\n    {between};\n  }});\n  {move}'
                              f'turn = u32(0);\n  while(turn < u32(40), turn = (turn + u32(1)), {{\n    {again};\n    {between};\n  }});\n  last\n}});\n')
            else:
                self.text += (f'fn{n} :: (fn({p}) -> u32)({{\n  (mut(last) : u32) = p0;\n  mut(g) := it{n}(p0, p1);\n  (mut(turn) : u32) = u32(0);\n'
                              f'  while(turn < u32(40), turn = (turn + u32(1)), {{\n    {step};\n    {between};\n  }});\n  kept_at = .None;\n  last\n}});\n')

    lit = lambda self: f'u32({self.rnd.choice([0, 1, 2, 7, 100, 4294967295, 4294967294])})'
    same = lambda self: self.rnd.choice(['==', '==', '==', '<=', '>=', '!='])

    def name(self):
        self.names += 1
        return f'v{self.names}'

    def expr(self):
        x = self.rnd.choice(self.locals + ['p0', 'p1'])
        return self.rnd.choice([x, x, self.lit(), f'{x}.wrapping_add({self.lit()})', f'{x}.wrapping_mul(u32(3))'])

    def write(self, x):
        """Somebody else runs, and writes through the address that was kept last."""
        rnd = self.rnd
        if self.kind == 'plain' or rnd.random() < 0.25:
            return f'poke({self.expr()})'
        if self.kind == 'task':
            v = self.name()
            k = rnd.random()
            if k < 0.25 and not self.moves:
                return f'{v} := {self.expr()};\n  io.await(io.async({{ y : &mut {x}, {v} }}(_io) => {{ y.* = {v}; }}))'
            if k < 0.4:
                # A second task writes, or polls the future that does.
                f, h = self.name(), self.name()
                held = f'{f} := io.async({{ {v} }}(_io) => poke({v}))'
                inner = f'io.spawn(io.async({{ {f} }}(io) => {{ io.await({f}); }}))' if rnd.random() < 0.5 else f'io.spawn({f})'
                stop = '' if rnd.random() < 0.7 else f'{h}.abort();\n  '
                return f'{v} := {self.expr()};\n  {held};\n  {h} := {inner};\n  io.await(io.async(_io => ()));\n  {stop}consume({h}.await())'
            if k < 0.5:
                return f'{x} = io.await(io.async(_io => _edge(u64(11)) as_u32))'.replace('_edge(u64(11)) as_u32', 'u32(4294967295)')
            return f'{v} := {self.expr()};\n  io.await(io.async({{ {v} }}(_io) => poke({v})))'
        if self.kind == 'coro' and rnd.random() < 0.5:
            return f'{x} = yield({self.expr()})'
        return f'_{self.name()} := yield({self.expr()})' if self.kind == 'coro' else f'yield({self.expr()})'

    def lend(self, x):
        if self.moves:
            return f'{x} = {self.expr()}'
        v = self.name()
        return self.rnd.choice([
            f'keep(&mut {x})', f'keep(&mut {x})', f'unsafe({{ kept_at = .Some(addr_of({x})); }})',
            f'call_it(&mut ({{ y : &mut {x} }}(w) => {{ keep(&mut y.*); y.* = w; }}), {self.lit()})',
            f'match({self.option()}, .Some(_) => keep(&mut {x}), .None => ())',
            f'(mut({v}) : u32) = u32(0);\n  while({v} < u32(1), {v} = ({v} + u32(1)), {{ keep(&mut {x}); }})',
        ])

    option = lambda self: f'if({self.cond()}, Option(u32).Some(p0), Option(u32).None)'

    def cond(self):
        return f'({self.rnd.choice(self.locals + ["p0", "p1"])} {self.rnd.choice(["<", "==", "!=", ">"])} {self.expr()})'

    def look(self, deep):
        """A place, a write by somebody else, and the place again."""
        x, before = self.rnd.choice(self.locals), self.name()
        out = [f'{before} := {x}'] + ([self.rnd.choice([self.lend, self.lend, self.write])(self.rnd.choice(self.locals))] if self.rnd.random() < 0.4 else [])
        return out + [self.write(self.rnd.choice(self.locals)), f'assert({x} {self.same()} {before}, "claimed")']

    def block(self, deep, loop):
        out = []
        while self.budget > 0 and len(out) < 12:
            self.budget -= 1
            k, x = self.rnd.random(), self.rnd.choice(self.locals)
            if k < 0.35:
                out += self.look(deep)
            elif k < 0.55:
                out.append(self.lend(x))
            elif k < 0.65:
                out.append(f'{x} = {self.expr()}')
            elif k < 0.72 and loop:
                out.append(f'if({self.cond()}, {{ {self.rnd.choice(["break", "continue"])}; }})')
            elif k < 0.85 and deep < 2:
                i = self.name()
                head = f'{i} < u32({self.rnd.randint(1, 3)})'
                if not self.moves and self.rnd.random() < 0.2:
                    head = f'kept(&mut {x}) && ({head})'
                inner = ';\n  '.join(self.block(deep + 1, True) or [f'{x} = {self.expr()}'])
                out.append(f'(mut({i}) : u32) = u32(0);\n  while({head}, {i} = ({i} + u32(1)), {{\n  {inner}; }})')
            elif deep < 3:
                a = ';\n  '.join(self.block(deep + 1, loop) or [f'{x} = {self.expr()}'])
                b = ';\n  '.join(self.block(deep + 1, loop) or [f'{x} = {self.expr()}'])
                out.append(f'if({self.cond()}, {{\n  {a}; }}, {{\n  {b}; }})' if self.rnd.random() < 0.6 else f'match({self.option()}, .Some(_) => {{\n  {a}; }}, .None => {{\n  {b}; }})')
            if self.rnd.random() < 0.25:
                break
        return out

    def run(self):
        a, b = f'u32(_edge(_mix(k, usize({self.n}), usize(1))) & u64(4294967295))', f'u32(_edge(_mix(k, usize({self.n}), usize(2))) & u64(4294967295))'
        io = ', io' if self.kind == 'task' else ''
        return f'    if(which == usize({self.n}), {{ _r := fn{self.n}({a}, {b}{io}); {SAYS} }});\n'


class Defaults:
    """Traits with members of one name and defaults for them, over types that write some of the members and leave
    others: a call by name inside an impl means its own trait's member, and the default of its own type."""

    def __init__(self, rnd, n):
        self.n, self.kind = n, 'plain'
        c = lambda: f'usize({rnd.randrange(1, 10)})'
        out, calls = [], []
        types = []
        for t in range(rnd.randint(1, 2)):
            if rnd.random() < 0.3:
                out.append(f'Dt{n}_{t} :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T));')
                types.append((f'Dt{n}_{t}', [('u8', 'u8(1)'), ('u64', 'u64(1)')]))
            else:
                out.append(f'Dt{n}_{t} :: struct(a : usize);')
                types.append((f'Dt{n}_{t}', None))
        impls = []
        # Members of one name in two traits of a type: a call that does not say which is E0616, but a trait's own clause means its own.
        same = rnd.random() < 0.5
        for k in range(rnd.randint(1, 3)):
            generic = rnd.random() < 0.3
            args = rnd.sample(['u8', 'u16', 'u64'], rnd.randint(1, 2)) if generic else [None]
            m = '' if same else k
            size = 'size_of(A)' if generic else c()
            also, given = (', x : A', 'x, ') if generic else ('', '')
            limit = not same and len(args) == 1 and rnd.random() < 0.7
            bound = lambda: rnd.choice([f'self.lim{m}()'] * 3 + [c(), size]) if limit else rnd.choice([c(), size])
            sign = f'(fn(self : &Self{also}, i : usize) -> bool)'
            members = []
            if limit:
                lim = f'lim{m} : (fn(self : &Self) -> usize)'
                members.append(f'({lim}) ?= (self -> {rnd.choice([c(), size])})' if rnd.random() < 0.5 else lim)
            fits = f'fits{m} : {sign}'
            default = rnd.random() < 0.8
            members.append(f'({fits}) ?= ((self, {given}i) -> (i < {bound()}))' if default else fits)
            clause = f', requires(self.fits{m}({given}i))' if rnd.random() < 0.9 else ''
            after = f', ensures(self.fits{m}({given}r))' if rnd.random() < 0.3 else ''
            res = '(r : usize)' if after else 'usize'
            members.append(f'at{k} : (fn(self : &Self{also}, i : usize{clause}{after}) -> {res})')
            rnd.shuffle(members)
            head = f'Dr{n}_{k}'
            body = ',\n  '.join(members)
            out.append(f'{head} :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(\n  {body}\n));' if generic else f'{head} :: trait(\n  {body}\n);')
            for name, insts in types:
                for arg in args:
                    a = f', x : {arg}' if arg else ''
                    s = c() if not insts else rnd.choice([c(), 'size_of(T)'])
                    got = []
                    if limit and (')) ?= (self' not in ''.join(members) or rnd.random() < 0.4):
                        got.append(f'lim{m} : (fn(self : &Self) -> usize)({s})')
                    if not default or rnd.random() < 0.25:
                        got.append(f'fits{m} : (fn(self : &Self{a}, i : usize) -> bool)(i < {rnd.choice([c(), s])})')
                    claim = rnd.choice([f'assert(i < {c()}, "claimed"); '] * 3 + ([] if same else [f'assert(self.fits{m}({given}i), "claimed"); ']) + [''])
                    got.append(f'at{k} : (fn(self : &Self{a}, i : usize) -> usize)({{ {claim}i }})')
                    rnd.shuffle(got)
                    tr = f'{head}({arg})' if arg else head
                    impls.append(f'impl({"generic(T : Type), " if insts else ""}{name}{"(T)" if insts else ""}, {tr}(\n  ' + ',\n  '.join(got) + '\n));')
                    for inst in insts or [None]:
                        value = f'{name}({inst[0]})(a : {inst[1]})' if inst else f'{name}(a : usize(0))'
                        calls.append((value, k, f'{arg}(1), ' if arg else ''))
            if rnd.random() < 0.25:
                plain = [t for t, i in types if not i]
                if plain:
                    impls.append(f'impl({rnd.choice(plain)}, own{k} : (fn(self : &Self) -> usize)({c()}));')
        rnd.shuffle(impls)
        rnd.shuffle(calls)
        lines = []
        for j, (value, k, x) in enumerate(calls[:4]):
            lines.append(f'v{j} := {value};')
            lines.append(f'if((p1 % u32({min(len(calls), 4)})) == u32({j}), {{ r{j} := v{j}.at{k}({x}{rnd.choice(['i', c()])}); assert(r{j} < {c()}, "claimed"); }});')
        text = '\n'.join(out + impls)
        body = '\n  '.join(lines)
        self.text = f'{text}\nfn{n} :: (fn(p0 : u32, p1 : u32) -> u32)({{\n  i := usize(p0 % u32(11));\n  {body}\n  p0\n}});\n'

    def run(self):
        return f'    if(which == usize({self.n}), {{ _r := fn{self.n}(u32(_mix(k, usize({self.n}), usize(1)) & u64(65535)), u32(_mix(k, usize({self.n}), usize(2)) & u64(65535))); {SAYS} }});\n'



BEHIND = '''{ memset } :: import("std/libc/string");
// References, cells and closures that `unsafe` helpers keep behind a raw pointer, and that come out of it again.
Lent :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(u32, p)));
lent :: (fn(generic(p : Origin), r : &mut(u32, p)) -> Lent(p))(Lent(p)(r : &mut r.*));
Within :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : u32, i : Lent(p)));
within :: (fn(generic(p : Origin), r : &mut(u32, p)) -> Within(p))(Within(p)(a : u32(0), i : Lent(p)(r : &mut r.*)));
Seen :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(c : &(Cell(u32), p)));
seen :: (fn(generic(p : Origin), c : &(Cell(u32), p)) -> Seen(p))(Seen(p)(c : c));
Hidden :: struct(_p : *void);
hide :: (fn(generic(T : Type), h : &mut T) -> Hidden)(unsafe(Hidden(_p : (*void)(addr_of(h.*)))));
(mut(hidden_at) : ?*void) = .None;
hide_away :: (fn(k : &Hidden) -> unit)({ hidden_at = .Some(k._p); });
put :: (fn(p : &mut u32, v : u32) -> unit)({ p.* = v; });
put_lent :: (fn(h : Lent(static), v : u32) -> unit)({ h.r.* = v; });
put_first :: (fn(t : &mut [u32], v : u32) -> unit)({ t(usize(0)) = v; });
// The place was lent by a `&` alone.
Shown :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(c : &(u32, p)));
shown :: (fn(generic(p : Origin), c : &(u32, p)) -> Shown(p))(Shown(p)(c : c));
hide_shown :: (fn(generic(p : Origin), h : &mut Shown(p)) -> Hidden)(unsafe(Hidden(_p : (*void)(addr_of(h.c.*)))));
'''


class Behind:
    """Safe code that lends a place to an `unsafe` helper, which keeps it behind a raw pointer; another helper gets it back
    and writes. The write itself need not go through a raw pointer: what was read out of one may be a reference, a struct
    with one, a cell, a closure. How far the prover looks into the writer is left to chance, too."""

    def __init__(self, rnd, n):
        self.rnd, self.n, self.kind = rnd, n, 'plain'
        lit = lambda: f'u32({rnd.choice([0, 1, 2, 7, 100, 4294967295])})'
        # What lies behind the pointer: the reference to the place, by one of the shapes, or the place itself.
        what = rnd.choice(['lent', 'lent', 'lent', 'within', 'place', 'place', 'shown', 'shown', 'cell', 'rc', 'closure', 'boxed'])
        at = 'at'
        moved = lambda t: f'h := unsafe(__yo_ptr_read((*{t})({at})))'
        ways = {
            'lent': [f'{moved("Lent(static)")}; h.r.* = v', f'{{ r }} := unsafe(__yo_ptr_read((*Lent(static))({at}))); r.* = v', f'{moved("Lent(static)")}; put(&mut h.r.*, v)',
                     f'{moved("Lent(static)")}; put_lent(h, v)', f'{moved("Lent(static)")}; h.r.* = h.r.*.wrapping_add(v)', f'{moved("Lent(static)")}; (mut(y) : u32) = v; swap(&mut h.r.*, &mut y)',
                     f'{moved("Lent(static)")}; _was := replace(&mut h.r.*, v)', f'unsafe({{ (*Lent(static))({at}).*.r.* = v; }})', f'{moved("Lent(static)")}; again(&mut h.r.*, v & u32(3))',
                     f'{moved("Lent(static)")}; call_it(&mut ({{ y : &mut h.r.* }}(w) => {{ y.* = w; }}), v)'],
            'within': [f'{moved("Within(static)")}; h.i.r.* = v', f'{moved("Within(static)")}; put(&mut h.i.r.*, v)', f'h := unsafe(__yo_ptr_read(addr_of((*Within(static))({at}).*.i))); h.r.* = v'],
            'place': [f'unsafe({{ (*u32)({at}).* = v; }})', f'unsafe(__yo_ptr_write((*u32)({at}), v))', f'unsafe(put(&mut (*u32)({at}).*, v))',
                      f'_r := unsafe(memset({at}, int(v & u32(127)), usize(4)))'],
            'cell': [f'{moved("Seen(static)")}; h.c.set(v)', f'c := unsafe((*Seen(static))({at}).*.c); c.set(v)'],
            'rc': [f'c := unsafe(Rc.clone((*Rc(Cell(u32)))({at}).*)); c.*.set(v)', f'unsafe((*Rc(Cell(u32)))({at}).*.*.set(v))'],
            'closure': [f'unsafe(call_it(&mut (*F)({at}).*, v))'],
            'boxed': [f'unsafe((*Box(Dyn(FnMut(w : u32) -> unit)))({at}).*.*(v))'],
        }
        way = rnd.choice(ways['place' if what == 'shown' else what])
        # How far the writer is from the claim: walked into, called again and again, too long to walk into, too deep, known by its `ensures`, run by a clause.
        far = rnd.choice(['near', 'again', 'again', 'long', 'longer', 'deep', 'said', 'loop', 'clause'])
        world = rnd.random() < 0.25
        arg, given = ('_k : &Hidden', '_k') if world else ('k : &Hidden', 'k')
        of = ''
        if what == 'closure':
            # Its type has no name, so the helper is told it.
            arg, given, of = 'comptime(F) : Type, ' + arg, 'F, ' + given, 'type_of(f), '
        get = 'at := match(hidden_at, .Some(q) => q, .None => { return(()); })' if world else 'at := k._p'
        pad = lambda m: [f'(mut(t) : u32) = v'] + [f't = (t.wrapping_mul(u32({2 * j + 3})) ^ u32({j}))' for j in range(m)] + ['consume(t)']
        core = [get, way]
        out = []
        head = lambda name, extra='': f'{name} :: (fn({arg}, m : u32, v : u32{extra}) -> unit)'
        if far == 'near':
            out.append(f'{head(f"wr{n}")}({{ consume(m); {"; ".join(core)}; }});')
        elif far == 'again':
            out.append(f'{head(f"wr{n}")}({{ if(m > u32(0), {{ recur({given}, (m - u32(1)), v); return(()); }}); {"; ".join(core)}; }});')
        elif far in ('long', 'longer'):
            out.append(f'{head(f"wr{n}")}({{ consume(m); {"; ".join(pad(15 if far == "long" else 60) + core)}; }});')
        elif far == 'said':
            out.append(f'{head(f"wr{n}", ", ensures(m == old(m))")}({{ {"; ".join(pad(15) + core)}; }});')
        elif far == 'clause':
            out.append(f'{head(f"do{n}")}({{ if(m > u32(0), {{ recur({given}, (m - u32(1)), v); return(()); }}); {"; ".join(core)}; }});')
            out.append(f'does{n} :: (fn({arg}, m : u32, v : u32) -> bool)({{ do{n}({given}, m, v); true }});')
            clause = f'{rnd.choice(["requires", "ensures"])}(does{n}({given}, m, v))'
            out.append(f'{head(f"wr{n}", ", " + clause)}(());')
        elif far == 'loop':
            out.append(f'{head(f"wr{n}")}({{ (mut(j) : u32) = u32(0); while(j < (m % u32(3)), j = (j + u32(1)), {{ {"; ".join(core)}; }}); }});')
        else:
            out.append(f'{head(f"wr{n}_0")}({{ consume(m); {"; ".join(core)}; }});')
            for j in range(1, 8):
                out.append(f'{head(f"wr{n}_{j}" if j < 7 else f"wr{n}")}({{ wr{n}_{j - 1}({given}, m, v); }});')
        # The place, and the caller's code around the write.
        cells = what in ('cell', 'rc', 'boxed')
        spot = 'local' if cells else rnd.choice(['local', 'local', 'field', 'handed'] + ([] if what == 'closure' else ['array', 'box']) + (['global'] if what in ('place', 'shown') else []))
        first = 'p0'
        decl, place, lend = {
            'local': (f'(mut(x) : u32) = {first}', 'x', 'x'),
            'field': (f'mut(x) := Two(a : {first}, b : p1)', 'x.a', 'x.a'),
            'handed': (f'x.* = {first}', 'x.*', 'x.*'),
            'array': (f'mut(x) := [{first}, p1]', 'x(usize(0))', 'x(usize(0))'),
            'box': (f'mut(x) := Box(u32).new({first})', 'x.*', 'x.*'),
            'global': (f'total = {first}', 'total', 'total'),
        }[spot]
        if what == 'cell':
            decl, place = f'x := Cell(u32).new({first})', 'x.get()'
            keeps = ['mut(h) := seen(&x)', 'k := hide(&mut h)']
        elif what == 'rc':
            decl, place = f'x := Rc.new(Cell(u32).new({first}))', 'x.*.get()'
            keeps = ['mut(h) := Rc.clone(x)', 'k := hide(&mut h)']
        elif what == 'boxed':
            decl, place = f'x := Rc.new(Cell(u32).new({first}))', 'x.*.get()'
            keeps = ['(mut(h) : Box(Dyn(FnMut(w : u32) -> unit))) = dyn(Box.new({ y : Rc.clone(x) }(w : u32) => y.*.set(w)))', 'k := hide(&mut h)']
        elif what == 'closure':
            keeps = [f'(mut(f) : Impl(FnMut(w : u32) -> unit)) = ({{ y : &mut {lend} }}(w : u32) => {{ y.* = w; }})', 'k := hide(&mut f)']
        elif spot == 'global':
            keeps = ['k := unsafe(Hidden(_p : (*void)(addr_of(total))))']
        elif what == 'shown':
            keeps = [f'mut(h) := shown(&{lend})', 'k := hide_shown(&mut h)']
        elif what == 'place':
            keeps = [f'k := hide(&mut {lend})']
        else:
            keeps = [f'mut(h) := {what}(&mut {lend})', 'k := hide(&mut h)']
        if world:
            keeps.append('hide_away(&k)')
        body = [decl, '(mut(z) : u32) = p1'] + ([f'before := {place}'] if what == 'closure' else []) + keeps
        # The type of the closure is asked for at each call, so nothing else touches the place before the last one.
        if what != 'closure':
            if not cells and spot != 'array' and rnd.random() < 0.5:
                body.append(f'{place} = {rnd.choice(["p0", "p1", lit()])}')
            body.append(f'before := {place}')
        times = rnd.choice(['u32(1)', 'u32(2)', '(p1 % u32(4))'])
        call = f'wr{n}({of}&k, {times}, {rnd.choice(["p1", "p0.wrapping_add(u32(1))", lit()])})'
        k = rnd.random() * (0.75 if what == 'closure' else 1)
        same = rnd.choice(['==', '==', '==', '<=', '>=', '!='])
        claim = f'assert({place} {same} before, "claimed")'
        if what in ('lent', 'place', 'shown') and rnd.random() < 0.25:
            # The helper gives the reference back, and safe code writes through it.
            inner = f'h := unsafe(__yo_ptr_read((*Lent(static))(k._p))); &mut h.r.*' if what == 'lent' else 'unsafe(&mut (*u32)(k._p).*)'
            step = 'consume(m)' if rnd.random() < 0.4 else 'if(m > u32(0), { return(recur(&mut k.*, m - u32(1))); })'
            out = [f'back{n} :: (fn(k : &mut Hidden, m : u32) -> &mut u32)({{ {step}; {inner} }});']
            body = [b.replace('k := ', 'mut(k) := ') if b.startswith('k := ') else b for b in body if not b.startswith(('before := ', 'hide_away('))]
            write = rnd.choice(['t.* = {}', 'put(&mut t.*, {})', 'again(&mut t.*, {} & u32(3))', 't.* = t.*.wrapping_add({})']).format(rnd.choice(['p1', lit()]))
            if rnd.random() < 0.3:
                write = f'(mut(i) : u32) = u32(0); while(i < (p1 % u32(3)), i = (i + u32(1)), {{ {write}; }})'
            body += [f't := back{n}(&mut k, {times})', f'before := {place}', write, claim]
        elif k < 0.6:
            body += [call, claim]
        elif k < 0.75:
            body += [f'if(p1 > {lit()}, {{ {call}; }})', claim]
        elif k < 0.9:
            body.append(f'(mut(i) : u32) = u32(0); while(i < u32({rnd.randint(1, 3)}), i = (i + u32(1)), {{ {claim}; {call}; }})')
            body.append(claim)
        else:
            body.append(f'call_it(&mut ({{ k : &k, p1 }}(w) => {{ wr{n}({of}k, p1 % u32(3), w); }}), p0)')
            body.append(claim)
        body.append(f'assert(z {rnd.choice(["==", "==", "<="])} p1, "claimed")')
        after = f', ensures(r {rnd.choice(["==", "==", ">="])} p0)' if rnd.random() < 0.4 else ''
        extra = 'x : &mut u32, ' if spot == 'handed' else ''
        name = f'fn{n}_in' if spot == 'handed' else f'fn{n}'
        out.append(f'{name} :: (fn({extra}p0 : u32, p1 : u32{after}) -> (r : u32))({{\n  ' + ';\n  '.join(body) + f';\n  {place}\n}});')
        if spot == 'handed':
            out.append(f'fn{n} :: (fn(p0 : u32, p1 : u32) -> u32)({{ (mut(x) : u32) = u32(0); fn{n}_in(&mut x, p0, p1) }});')
        self.text = '\n'.join(out) + '\n'

    run = Later.run



CALLED = '''{ AllocOps, GlobalAllocator } :: import("std/allocator");
{ Display } :: import("std/fmt");
{ GlobalAlloc } :: import("std/heap");
{ System, SystemAlloc } :: import("std/heap/system");
{ HashMap } :: import("std/collections/hash-map");
{ Deque } :: import("std/collections/deque");
// Program code that the run time, or std, calls: each piece adds one to a place whose address it keeps.
add_one :: (fn(at : *u32) -> unit)(unsafe({ at.* = at.*.wrapping_add(u32(1)); }));
// The heap of the whole program tells a place of each block, while one is set.
(mut(heap_at) : ?*u32) = .None;
heap_to :: (fn(x : &mut u32) -> unit)({ heap_at = .Some(unsafe(addr_of(x.*))); });
heap_tells :: (fn() -> unit)(match(heap_at, .Some(at) => unsafe(add_one(at)), .None => ()));
Meter :: struct(_n : usize);
impl(
  Meter,
  GlobalAlloc(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({ consume(state); heap_tells(); SystemAlloc.alloc(unsafe(addr_of(System)), size, align) }),
    realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void)({ consume(state); heap_tells(); SystemAlloc.realloc(unsafe(addr_of(System)), ptr, new_size, align) }),
    free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)({ consume(state); heap_tells(); SystemAlloc.free(unsafe(addr_of(System)), ptr, align); })
  )
);
global_allocator :: Meter(_n : usize(0));
// An allocator for `alloc`.
Toll :: struct(_at : *u32);
impl(
  Toll,
  AllocOps(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({ consume(align); unsafe(add_one(state.*._at)); unsafe(GlobalAllocator.malloc(size)) }),
    realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)({ consume(old_size + align); unsafe(add_one(state.*._at)); unsafe(GlobalAllocator.realloc(ptr, new_size)) }),
    free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)({ consume(size + align); unsafe(add_one(state.*._at)); unsafe(GlobalAllocator.free(ptr)); })
  )
);
toll :: (fn(x : &mut u32) -> Toll)(unsafe(Toll(_at : addr_of(x.*))));
pays :: (fn(t : &mut Toll) -> Allocator)(unsafe(Allocator.from_raw(addr_of(t.*))));
// A value with a destructor.
Ring :: struct(_at : *u32);
impl(Ring, Drop(drop : (fn(self : &mut Self) -> unit)(unsafe(add_one(self._at)))));
ring :: (fn(x : &mut u32) -> Ring)(unsafe(Ring(_at : addr_of(x.*))));
one_ring :: (fn(g : Ring) -> ArrayList(Ring))({ mut(l) := ArrayList(Ring).new(); l.push(g); l });
Named :: trait(named : (fn(self : &Self) -> u32));
impl(Ring, Named(named : (fn(self : &Self) -> u32)(unsafe(self._at.*))));
hang :: (fn(g : Ring) -> Box(Dyn(Named)))(dyn(Box.new(g)));
// The last count of a cell, given back by hand.
Loose :: struct(_cell : *void);
loosen :: (fn(h : Rc(Ring)) -> Loose)({
  mut(slot) := MaybeUninit(Rc(Ring)).new();
  cell := (*void)(unsafe(unsafe.cast(&h, *Ring)));
  unsafe(__yo_ptr_write((*Rc(Ring))(addr_of(slot)), h));
  Loose(_cell : cell)
});
// A value whose text, copy, hash and order are the program's.
Tell :: struct(_at : *u32);
impl(Tell, Display(fmt : ((self, f) -> { unsafe(add_one(self._at)); f.write(&`tell`) })));
impl(Tell, Clone(clone : (fn(self : &Self) -> Self)({ unsafe(add_one(self._at)); Tell(_at : self._at) })));
impl(Tell, Eq(Tell)((==) : (fn(lhs : &Self, rhs : &Self) -> bool)({ consume(rhs._at); unsafe(add_one(lhs._at)); true })));
impl(Tell, Hash(hash : (fn(generic(H : Type), self : &Self, hasher : &mut H, where(H <: Hasher)) -> unit)({ unsafe(add_one(self._at)); hasher.write_i32(i32(7)); })));
tell :: (fn(x : &mut u32) -> Tell)(unsafe(Tell(_at : addr_of(x.*))));
two_tells :: (fn(w : Tell) -> ArrayList(Tell))({ mut(l) := ArrayList(Tell).new(); l.push(Tell(_at : w._at)); l.push(w); l });
Steps :: struct(_at : *u32, n : u32);
impl(Steps, Iterator(Item : u32, next : (fn(self : &mut Self) -> Option(u32))({
  if(self.n == u32(0), { return(.None); });
  self.n = (self.n - u32(1));
  unsafe(add_one(self._at));
  .Some(self.n)
})));
steps :: (fn(x : &mut u32) -> Steps)(unsafe(Steps(_at : addr_of(x.*), n : u32(2))));
// A value inside something that waits.
in_gen :: (fn(g : Ring) -> Impl(Iterator(Item :: u32)))(gen({ g }() => { yield(u32(1)); consume(g.named()); yield(u32(2)); }));
in_coro :: (fn(g : Ring) -> Impl(Coroutine(u32)(Yield :: u32, Return :: u32)))(coro({ g }(first : u32) => { a := yield(first); consume(g.named()); a }));
'''


class Called:
    """A value whose own code writes a place, and something ordinary that is done with it. The code runs from inside the run
    time or std: an allocator given to `alloc` or bound for the whole program, a destructor at a last release, a text, a copy,
    a hash, a step of an iterator. The caller sees no write."""

    # The type of the value, how it is made (`@` is the place), and what is done with the value `c`.
    ROWS = [
        ('Allocator', 'pays(&mut t)', ['consume(Rc.new(v, alloc : .Some(c)))', 'consume(Arc.new(v, alloc : .Some(c)))', 'consume(Box.new(v, alloc : .Some(c)))', 'd := Rc.new(v, alloc : .Some(c))',
                                       'd := Arc.new(v, alloc : .Some(c))', 'd := Box.new(v, alloc : .Some(c))', 'mut(l) := ArrayList(u32).new(alloc : .Some(c)); l.push(v)',
                                       'mut(l) := Deque(u32).new(alloc : .Some(c)); l.push_back(v)', 'mut(l) := HashMap(u32, u32).new(alloc : .Some(c)); consume(l.insert(v, v))']),
        ('Rc(u32)', 'Rc.new(p1, alloc : .Some(pays(&mut t)))', ['consume(c)', 'consume(Rc.try_unwrap(c))']),
        ('Arc(u32)', 'Arc.new(p1, alloc : .Some(pays(&mut t)))', ['consume(c)', 'consume(Arc.try_unwrap(c))']),
        ('Box(u32)', 'Box.new(p1, alloc : .Some(pays(&mut t)))', ['consume(c)']),
        ('ArrayList(u32)', 'ArrayList(u32).new(alloc : .Some(pays(&mut t)))', ['mut(q) := c; q.push(v)', 'mut(q) := c; q.push(v); consume(q)', 'mut(q) := c; q.reserve(usize(9))']),
        ('Ring', 'ring(&mut @)', ['consume(c)', '_e := c', '_e := Rc.new(c)', 'consume(Box.new(c))']),
        ('Rc(Ring)', 'Rc.new(ring(&mut @))', ['consume(c)', 'd := Rc.clone(c); consume(c); consume(d)', 'consume(Rc.try_unwrap(c))']),
        ('Box(Ring)', 'Box.new(ring(&mut @))', ['consume(c)']),
        ('Box(Dyn(Named))', 'hang(ring(&mut @))', ['consume(c)']),
        ('ArrayList(Ring)', 'one_ring(ring(&mut @))', ['consume(c)', 'mut(q) := c; q.clear()', 'mut(q) := c; consume(q.pop())', 'mut(q) := c; q.truncate(usize(0))']),
        ('Option(Ring)', 'Option(Ring).Some(ring(&mut @))', ['consume(c)', 'mut(q) := c; q = .None', 'mut(q) := c; consume(q.take())']),
        ('Rc(RefCell(Option(Ring)))', 'Rc.new(RefCell(Option(Ring)).new(.Some(ring(&mut @))))', ['c.*.with_mut(q => { q.* = .None; })', 'consume(c)']),
        ('Loose', 'loosen(Rc.new(ring(&mut @)))', ['unsafe(__yo_decr_rc(c._cell))']),
        ('Tell', 'tell(&mut @)', ['consume(`${c}`)', 'consume(c.clone())', 'consume(c == c)', 'mut(q) := HashMap(Tell, u32).new(); consume(q.insert(c, v))']),
        ('ArrayList(Tell)', 'two_tells(tell(&mut @))', ['consume(c.clone())', 'consume(c == c)', 'consume(c.contains(&c(usize(0))))']),
        ('Steps', 'steps(&mut @)', ['mut(q) := c; consume(q.next())', 'for(c, w => consume(w))', 'consume(c.collect(ArrayList(u32)))', 'consume(c.fold(v, (a, b) => a.wrapping_add(b)))']),
        ('Impl(Iterator(Item :: u32))', 'in_gen(ring(&mut @))', ['consume(c)', 'mut(q) := c; consume(q.next())', 'mut(q) := c; consume(q.next()); consume(q.next()); consume(q.next())', 'for(c, w => consume(w))']),
        ('Impl(Coroutine(u32)(Yield :: u32, Return :: u32))', 'in_coro(ring(&mut @))', ['consume(c)', 'mut(q) := c; consume(q.resume(v))', 'mut(q) := c; consume(q.resume(v)); consume(q.resume(v))']),
        # The block of a task comes from an allocator, and it ends with what it holds.
        ('Allocator', 'pays(&mut t)', ['consume(io.spawn(io.async({ v }(_io) => v), alloc : .Some(c)).await())', 'j := io.spawn(io.async({ v }(_io) => v), alloc : .Some(c)); consume(j.await())']),
        ('Ring', 'ring(&mut @)', ['consume(io.spawn(io.async({ c }(_io) => consume(c.named()))).await())', 'io.await(io.async({ c }(_io) => consume(c.named())))']),
        ('u32', 'p1', ['consume(io.spawn(io.async({ c, v }(_io) => (c ^ v))).await())', 'consume(io.await(io.async({ c, v }(_io) => Rc.new(c ^ v))))']),
        ('u32', 'p1', ['consume(Rc.new(c ^ v))', 'd := Rc.new(c ^ v)', 'd := Arc.new(c ^ v)', 'd := Box.new(c ^ v)', 'mut(l) := ArrayList(u32).new(); l.push(c ^ v)', 'consume(`${c ^ v}`)', 'd := Rc.new(Cell(u32).new(c ^ v))']),
    ]

    def __init__(self, rnd, n):
        self.n = n
        lit = lambda: f'u32({rnd.choice([0, 1, 2, 7, 100, 4294967295])})'
        of, make, acts = rnd.choice(self.ROWS + self.ROWS[:1])
        act = rnd.choice(acts)
        self.kind = 'task' if 'io.' in act else 'plain'
        takes, io = (', io : Io', ', io') if self.kind == 'task' else ('', '')
        spot = rnd.choice(['local', 'local', 'local', 'field', 'handed'])
        decl, place = {'local': ('(mut(x) : u32) = p0', 'x'), 'field': ('mut(x) := Two(a : p0, b : p1)', 'x.a'), 'handed': ('x.* = p0', 'x.*')}[spot]
        body = [decl, '(mut(z) : u32) = p1']
        if 'pays(' in make:
            body.append(f'mut(t) := toll(&mut {place})')
        if of == 'u32':
            body.append(f'heap_to(&mut {place})')
        body.append(f'c := {make.replace("@", place)}')
        if rnd.random() < 0.5:
            body.append(f'{place} = {rnd.choice(["p0", "p1", lit()])}')
        body.append(f'before := {place}')
        far = rnd.choice(['here', 'near', 'again', 'again', 'long'])
        out = []
        head = f'act{n} :: (fn(c : {of}, m : u32, v : u32{takes}) -> unit)'
        if far == 'near':
            out.append(f'{head}({{ consume(m); {act}; }});')
        elif far == 'again':
            out.append(f'{head}({{ if(m > u32(0), {{ recur(c, (m - u32(1)), v{io}); return(()); }}); {act}; }});')
        elif far == 'long':
            out.append(f'{head}({{ consume(m); (mut(y) : u32) = v; ' + ' '.join(f'y = (y.wrapping_mul(u32({2 * j + 3})) ^ u32({j}));' for j in range(60)) + f' consume(y); {act}; }});')
        body += [f'v := {rnd.choice(["p1", lit()])}', act] if far == 'here' else [f'act{n}(c, u32({rnd.randint(0, 2)}), {rnd.choice(["p1", lit()])}{io})']
        claim = f'assert({place} {rnd.choice(["==", "==", "==", "<=", ">=", "!="])} before, "claimed")'
        if far != 'here' and of in ('Allocator', 'u32') and rnd.random() < 0.4:
            # What a turn of a loop leaves alone is asked for in another way.
            body[-1] = f'(mut(i) : u32) = u32(0);\n  while(i < u32(2), i = (i + u32(1)), {{ {claim}; {body[-1]}; }})'
        body.append(claim)
        if of == 'u32':
            body.append('heap_at = .None')
        body.append(f'assert(z {rnd.choice(["==", "<="])} p1, "claimed")')
        name, extra = (f'fn{n}_in', 'x : &mut u32, ') if spot == 'handed' else (f'fn{n}', '')
        out.append(f'{name} :: (fn({extra}p0 : u32, p1 : u32{takes}) -> u32)({{\n  ' + ';\n  '.join(body) + f';\n  {place}\n}});')
        if spot == 'handed':
            out.append(f'fn{n} :: (fn(p0 : u32, p1 : u32{takes}) -> u32)({{ (mut(x) : u32) = u32(0); fn{n}_in(&mut x, p0, p1{io}) }});')
        self.text = '\n'.join(out) + '\n'

    run = Later.run



HIDDEN_HEADER = '''#ifndef FUZZ_TICK_H
#define FUZZ_TICK_H
#include <stdint.h>
/* A name that Yo reads as a value, and that is a call. */
static uint32_t *fuzz_tick_at;
static uint32_t fuzz_ticks;
static inline uint32_t fuzz_tick(void) { if (fuzz_tick_at) ++*fuzz_tick_at; return ++fuzz_ticks; }
#define FUZZ_TICK fuzz_tick()
static inline void fuzz_tick_to(void *at) { fuzz_tick_at = (uint32_t *)at; }
#endif
'''
READ = '''{ atomic_int } :: import("std/libc/stdatomic");
{ Thread } :: import("std/thread");
{ sleep_blocking } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");
{ on_signal, Signal } :: import("std/signal");
{ FUZZ_TICK, fuzz_tick_to } :: c_include("\\"fuzz_tick.h\\"", FUZZ_TICK : u32, fuzz_tick_to : (fn(at : ?*void) -> unit));
extern("c", ualarm : (fn(after : u32, every : u32) -> u32));
// What a read or a wait runs: it writes the place whose address is here.
(mut(read_at) : ?*u32) = .None;
read_to :: (fn(x : &mut u32) -> unit)({ read_at = .Some(unsafe(addr_of(x.*))); });
read_writes :: (fn() -> u32)({ match(read_at, .Some(at) => unsafe({ at.* = at.*.wrapping_add(u32(1)); }), .None => ()); u32(1) });
tick_to :: (fn(x : &mut u32) -> unit)(unsafe(fuzz_tick_to(.Some((*void)(addr_of(x.*))))));
rung :: (fn(data : *u8) -> unit)({ consume(data); consume(read_writes()); });
// Its caller reads the place after this call: read before it, the place would be forgotten here, and the sleep would have
// nothing to forget. Another thread may get the signal, so the sleep is long enough for that one to wake on a busy machine.
ring_soon :: (fn(x : &mut u32) -> unit)({ read_to(&mut x.*); consume(on_signal(&Signal.Alarm, rung)); consume(unsafe(ualarm(u32(3000), u32(0)))); });
nap :: (fn() -> unit)(sleep_blocking(Duration.from_millis(i64(25))));
Lazy :: struct(n : u32, k : u32);
derive(Lazy, Copy, Clone);
seen_one :: (fn(x : &u32) -> u32)(x.*);
// Another thread writes the place between `go` and `done`, and the reader of `done` waits for it: nobody races.
Flags :: struct(go : atomic_int, done : atomic_int);
Far :: struct(x : *u32, f : *Flags);
unsafe(impl(Far, Send()));
far_to :: (fn(x : &mut u32, f : &mut Flags) -> Far)(Far(x : unsafe(addr_of(x.*)), f : unsafe(addr_of(f.*))));
other_to :: (fn(x : &mut u32, f : &mut Flags) -> Thread(unit))({
  far := far_to(&mut x.*, &mut f.*);
  Thread(unit).spawn({ far }(io) => {
    while(unsafe(i32(far.f.*.go)) == i32(0), ());
    unsafe({ far.x.* = far.x.*.wrapping_add(u32(1)); far.f.*.done = atomic_int(i32(1)); });
  })
});
is_done :: (fn(f : &mut Flags) -> bool)(i32(f.done) != i32(0));
'''


class Read:
    """A read, or a wait, that runs code: the first read of a `thread_local` runs its initializer, a name of a C header may be
    a macro that calls something, a signal handler runs while the thread sleeps, and a plain read of an atomic is an acquire:
    what another thread wrote before its store is there afterwards."""

    def __init__(self, rnd, n):
        self.n, self.kind = n, 'plain'
        lit = lambda: f'u32({rnd.choice([0, 1, 2, 7, 100, 4294967295])})'
        what = rnd.choice(['lazy', 'lazy', 'field', 'mut', 'macro', 'macro', 'signal', 'wait', 'wait'])
        out, z = [], f'lz{n}'
        if what in ('lazy', 'mut'):
            out.append(f'(thread_local({z if what == "lazy" else f"mut({z})"}) : u32) = read_writes();')
        elif what == 'field':
            out.append(f'(thread_local({z}) : Lazy) = Lazy(n : read_writes(), k : u32(3));')
        e = {'lazy': z, 'mut': z, 'field': rnd.choice([f'{z}.n', f'{z}.k']), 'macro': 'FUZZ_TICK'}.get(what, '')
        acts = [f'y := {e}; consume(y)', f'(mut(y) : u32) = v; y = {e}; consume(y)', f'if({e} > v, consume(v))', f'consume({e}.wrapping_add(v))']
        if what not in ('macro', 'mut'):
            acts += [f'consume(seen_one(&{e}))']
        if what == 'mut':
            acts += [f'{z} = v', f'{z} = {z}.wrapping_add(v)']
        if what == 'signal':
            acts = ['nap()', 'sleep_blocking(Duration.from_millis(i64(25)))']
        if what == 'wait':
            acts = ['while(i32(f.done) == i32(0), ())', '(mut(w) : i32) = i32(0); while(w == i32(0), { w = i32(f.done); })',
                    'while(!(is_done(&mut f.*)), ())', 'while(i32(f.done) == i32(0), consume(is_done(&mut f.*)))']
        act = rnd.choice(acts)
        spot = rnd.choice(['local', 'local', 'local', 'field', 'handed'])
        decl, place = {'local': ('(mut(x) : u32) = p0', 'x'), 'field': ('mut(x) := Two(a : p0, b : p1)', 'x.a'), 'handed': ('x.* = p0', 'x.*')}[spot]
        body = [decl, '(mut(z) : u32) = p1']
        if what == 'wait':
            body += ['mut(flags) := Flags(go : atomic_int(i32(0)), done : atomic_int(i32(0)))', f't := other_to(&mut {place}, &mut flags)']
        else:
            body.append(f'{ {"macro": "tick_to", "signal": "ring_soon"}.get(what, "read_to") }(&mut {place})')
        if what != 'signal' and rnd.random() < 0.5:
            body.append(f'{place} = {rnd.choice(["p0", "p1", lit()])}')
        body.append(f'before := {place}')
        far = rnd.choice(['here', 'here', 'near', 'again', 'long', 'clause'])
        head = f'act{n} :: (fn(m : u32, v : u32' + (', f : &mut Flags' if what == 'wait' else '')
        f = ', &mut f.*' if what == 'wait' else ''
        if far == 'near':
            out.append(f'{head}) -> unit)({{ consume(m); {act}; }});')
        elif far == 'again':
            out.append(f'{head}) -> unit)({{ if(m > u32(0), {{ recur(m - u32(1), v{f}); return(()); }}); {act}; }});')
        elif far == 'long':
            out.append(f'{head}) -> unit)({{ consume(m); (mut(y0) : u32) = v; ' + ' '.join(f'y0 = (y0.wrapping_mul(u32({2 * j + 3})) ^ u32({j}));' for j in range(60)) + f' consume(y0); {act}; }});')
        elif far == 'clause':
            clause = {'signal': f'napped{n}()', 'wait': f'unsafe(waited{n}(m, m, addr_of(f.*)))'}.get(what, f'(({e} ^ m) >= u32(0))')
            if what == 'signal':
                out.append(f'napped{n} :: (fn() -> bool)({{ nap(); true }});')
            elif what == 'wait':
                # A clause lends no `&mut` of a parameter (E0959), and behind a `&` the flags would be a copy.
                out.append(f'waited{n} :: (fn(m : u32, v : u32, f : *Flags) -> bool)({{ consume(m); consume(v); unsafe({{ {act.replace("f.done", "f.*.done")}; }}); true }});')
            far_address = 'mut(far) := v; consume(unsafe(addr_of(far)));' if rnd.random() < 0.6 else 'consume(v);'
            out.append(f'{head}, {rnd.choice(["requires", "ensures"])}({clause})) -> unit)({{ {far_address} }});')
        does = [f'v := {rnd.choice(["p1", lit()])}', act] if far == 'here' else [f'act{n}(u32({rnd.randint(0, 2)}), {rnd.choice(["p1", lit()])}{f})']
        if what == 'wait':
            does = ['flags.go = atomic_int(i32(1))', 'f := &mut flags'] + does
        claim = f'assert({place} {rnd.choice(["==", "==", "==", "<=", ">=", "!="])} before, "claimed")'
        k = rnd.random()
        if k < 0.3:
            body.append(f'(mut(i) : u32) = u32(0);\n  while(i < u32({rnd.randint(1, 2)}), i = (i + u32(1)), {{ {claim}; {"; ".join(does)}; }})')
        elif k < 0.45:
            body.append(f'if({rnd.choice(["p1", "p0"])} {rnd.choice([">", "!="])} {lit()}, {{ {"; ".join(does)}; }})')
        else:
            body += does
        body.append(claim)
        if what == 'macro':
            if rnd.random() < 0.3:
                body += ['one := FUZZ_TICK', 'two := FUZZ_TICK', f'assert(one {rnd.choice(["==", "!=", "<="])} two, "claimed")']
            body.append('unsafe(fuzz_tick_to(.None))')
        elif what == 'wait':
            body += ['flags.go = atomic_int(i32(1))', 't.join()']
        else:
            body.append('read_at = .None')
        body.append(f'assert(z {rnd.choice(["==", "<="])} p1, "claimed")')
        name, extra = (f'fn{n}_in', 'x : &mut u32, ') if spot == 'handed' else (f'fn{n}', '')
        out.append(f'{name} :: (fn({extra}p0 : u32, p1 : u32) -> u32)({{\n  ' + ';\n  '.join(body) + f';\n  {place}\n}});')
        if spot == 'handed':
            out.append(f'fn{n} :: (fn(p0 : u32, p1 : u32) -> u32)({{ (mut(x) : u32) = u32(0); fn{n}_in(&mut x, p0, p1) }});')
        self.text = '\n'.join(out) + '\n'

    run = Later.run


TURNS = '''// A struct with a reference, which a turn of a loop gives another one.
Tied :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(u32, p)));
tied :: (fn(generic(p : Origin), r : &mut(u32, p)) -> Tied(p))(Tied(p)(r : &mut r.*));
set_by :: (fn(p : &mut u32, v : u32) -> unit)({ p.* = v; });
// A box is about to be replaced: an address of its value that something kept is none to write by after that.
let_go :: (fn(p : &u32) -> unit)(match(kept_at, .Some(at) => if(unsafe(usize(at)) == unsafe(usize(addr_of(p.*))), { kept_at = .None; }), .None => ()));
'''


class Turns:
    """Loops whose turns depend on the ones before: a write that reaches its place only after some turns, a place written through
    a reference that an earlier turn made, a local set in one turn and read in a later one, values that are moved out and made
    anew, loops in loops, and turns that end in `break`, `continue` or `return`."""

    def __init__(self, rnd, n):
        self.rnd, self.n, self.kind, self.fresh, self.saved, self.keeps = rnd, n, 'plain', 0, [], False
        shapes = {'a': ('(mut(a) : u32) = {}', 'a'), 'b': ('(mut(b) : u32) = {}', 'b'), 'c': ('(mut(c) : u32) = {}', 'c'), 't': ('mut(t) := Two(a : {}, b : {})', 't.a', 't.b'),
                  'x': ('x.* = {}', 'x.*'), 'g': ('total = {}', 'total'), 'e': ('mut(e) := [{}, {}, {}]', 'e(usize(0))', 'e(usize(2))'), 'h': ('(mut(h) : Box(u32)) = Box(u32).new({})', 'h.*')}
        have = ['a', 'b'] + rnd.sample(['c', 't', 'x', 'g', 'e', 'h'], rnd.randint(1, 6))
        self.has = set(have)
        body, self.places = [], []
        # Places that begin with one value change one turn after the other, each only when the one before it did.
        same = rnd.choice([None, None, None, 'p0', 'p1'])
        for k in have:
            decl, *at = shapes[k]
            body.append(re.sub(r'\{\}', lambda _: same or rnd.choice(['p0', 'p1', self.lit()]), decl))
            self.places += at
        self.names = ['p0', 'p1']
        if rnd.random() < 0.3:
            body.append('(mut(o) : Option(u32)) = .None')
            self.has.add('o')
        for at in rnd.sample(self.places, 2):
            body.append(self.save(at))
        keeps = rnd.random() < 0.3
        if keeps:
            # The address is kept before the loop, or in one of its turns (see `step`). One that the last call kept, and left
            # by a `return`, is of a place that is gone.
            self.has.add('keep')
            self.keeps = True
            body.insert(0, 'kept_at = .None')
            if rnd.random() < 0.5:
                body.append(self.lend('keep(&mut {})'))
        for _ in range(rnd.randint(1, 2)):
            body.append(self.tied() if rnd.random() < 0.4 else self.loop(0))
            body += [self.claim() for _ in range(rnd.randint(1, 3))]
        if keeps:
            body.append('kept_at = .None')
        last = rnd.choice(self.places)
        after = f', ensures(r {rnd.choice(["==", "<=", ">=", "!="])} {rnd.choice(["p0", "p1", self.lit()])})' if rnd.random() < 0.4 else ''
        inner = 'x' in self.has
        name, extra = (f'fn{n}_in', 'x : &mut u32, ') if inner else (f'fn{n}', '')
        out = [f'{name} :: (fn({extra}p0 : u32, p1 : u32{after}) -> (r : u32))({{\n  ' + ';\n  '.join(body) + f';\n  {last}\n}});']
        if inner:
            out.append(f'fn{n} :: (fn(p0 : u32, p1 : u32) -> u32)({{ (mut(x) : u32) = u32(0); fn{n}_in(&mut x, p0, p1) }});')
        self.text = '\n'.join(out) + '\n'

    def lit(self):
        return f'u32({self.rnd.choice([0, 1, 2, 3, 7, 100, 4294967295])})'

    def new(self, name):
        self.fresh += 1
        return f'{name}{self.fresh}'

    def save(self, at):
        name = self.new('was')
        self.saved.append((name, at))
        return f'{name} := {at}'

    def value(self):
        r = self.rnd
        k = r.random()
        one = lambda: r.choice(self.places + self.places + self.names)
        if k < 0.45:
            return one()
        if k < 0.65:
            return self.lit()
        if k < 0.8:
            return f'{one()}.wrapping_add({r.choice([self.lit(), one()])})'
        return f'({one()} {r.choice(["^", "&", "|"])} {r.choice([self.lit(), one()])})'

    def test(self):
        r = self.rnd
        turns = [x for x in self.names if x.startswith('turn')]
        if turns and r.random() < 0.6:
            return f'({r.choice(turns)} {r.choice(["==", "==", ">", "!=", "<"])} u32({r.randint(0, 3)}))'
        return f'({r.choice(self.places + ["p0", "p1"])} {r.choice(["==", "!=", "<", ">"])} {r.choice([self.lit(), "p0", "p1"])})'

    def truth(self):
        """Something that may hold at this point: often of a place and what it was."""
        r = self.rnd
        saved = [x for x in self.saved if x[1] in self.places]
        if saved and r.random() < 0.7:
            name, at = r.choice(saved)
            return f'({at} {r.choice(["==", "==", "==", "<=", ">="])} {name})'
        at = r.choice(self.places)
        return f'({at} {r.choice(["==", "!=", "<=", ">="])} {r.choice([self.lit(), "p0", "p1"] + [x for x in self.places if x != at])})'

    def claim(self):
        truth = self.truth() if self.rnd.random() < 0.8 else f'({self.test()} || {self.truth()})'
        return f'assert({truth}, "claimed")'

    def step(self, depth):
        r = self.rnd
        at = r.choice(self.places)
        ways = [lambda: f'{at} = {self.value()}', lambda: f'{at} = {self.value()}', self.chain, self.chain, self.claim, self.claim,
                lambda: f'if({self.test()}, {{ {self.step(depth)}; }})', lambda: f'if({self.test()}, {{ {self.step(depth)}; }}, {{ {self.step(depth)}; }})',
                lambda: f'if({self.test()}, {{ {r.choice(["break", "break", "continue", f"return({at})"])}; }})',
                lambda: self.lend('set_by(&mut {}, {})'), lambda: self.lend('again(&mut {}, {} & u32(3))'), lambda: self.lend('_got := grow(&mut {}, {})'),
                lambda: self.lend('call_it(&mut ({{ y : &mut {} }}(w) => {{ y.* = w; }}), {})')]
        two = [x for x in self.places if not x.startswith('e(') and x != 'total']
        if len(two) > 1:
            ways.append(lambda: 'swap(&mut {}, &mut {})'.format(*r.sample(two, 2)))
        if 't' in self.has and 't.a' in self.places:
            ways.append(self.picked)
        if 'h' in self.has and 'h.*' in self.places:
            v, go = self.new('v'), 'let_go(&h.*); ' if self.keeps else ''
            ways += [lambda: f'{go}{v} := h; h = Box(u32).new({v}.*.wrapping_add({self.lit()}))', lambda: f'{go}h = Box(u32).new({self.value()})']
        if 'e' in self.has and depth and 'e(usize(0))' in self.places:
            ways.append(lambda: f'e(usize({r.choice([x for x in self.names if x.startswith("turn")])} % u32(3))) = {self.value()}')
        if 'o' in self.has:
            k = self.new('k')
            ways += [lambda: f'match(o, .Some({k}) => {{ {at} = {k}; }}, .None => {{ o = .Some({self.value()}); }})', lambda: f'o = {r.choice([".None", f".Some({self.value()})"])}']
        if 'keep' in self.has:
            ways += [lambda: self.lend('keep(&mut {})'), lambda: f'poke({self.value()})', lambda: f'poke({self.value()})']
        if depth < 3:
            ways += [lambda: self.loop(depth)] * (2 if depth < 2 else 1)
        return r.choice(ways)()

    def lend(self, call):
        """A call that gets a place by `&mut`, and maybe a value, which is read before. A module's own variable cannot be lent."""
        at = self.rnd.choice([x for x in self.places if x != 'total' and not (x.startswith(('h', 'e')) and 'call_it' in call)] or ['(nothing)'])
        if at == '(nothing)':
            return self.chain()
        v = self.new('v')
        return '{ ' + f'{v} := {self.value()}; {call.format(at, v)}' + '; }' if call.count('{}') > 1 else call.format(at)

    def picked(self):
        v, w = self.new('v'), self.new('w')
        return f'{{ {v} := {self.test()}; {w} := {self.value()}; set_by(pick(&mut t, {v}), {w}); }}'

    def chain(self):
        """One value goes from place to place, a turn for each, or all at once when the order is the other one."""
        r = self.rnd
        on = r.sample(self.places, min(len(self.places), r.randint(2, 10)))
        return '; '.join([f'{a} = {b}' for a, b in zip(on, on[1:])][::r.choice([1, 1, 1, -1])] + ([f'{on[-1]} = {self.value()}'] if len(on) < 2 or r.random() < 0.6 else []))

    def turns(self, steps, depth):
        """A loop over the statements that `steps()` writes. Nothing else sets its counter, so it ends."""
        r = self.rnd
        i = self.new('turn')
        end = r.choice(['u32(1)', 'u32(2)', 'u32(3)', 'u32(4)', '(p1 % u32(4))', '(p0 % u32(3))'] + ([] if depth else ['u32(9)', '(p1 % u32(12))']))
        known = len(self.saved)
        says = ''.join(f' invariant({self.truth()}),' for _ in range(r.choice([0, 0, 0, 1, 1, 2])))
        self.names.append(i)
        inner = steps()
        self.names.remove(i)
        del self.saved[known:]
        return f'(mut({i}) : u32) = u32(0);\n  while({i} < {end}, {i} = ({i} + u32(1)),{says} {{\n    ' + ';\n    '.join(inner) + ';\n  })'

    def loop(self, depth):
        def steps():
            out = [self.claim()] if self.rnd.random() < 0.5 else []
            if self.rnd.random() < 0.3:
                out.append(self.save(self.rnd.choice(self.places)))
            return out + [self.step(depth + 1) for _ in range(self.rnd.randint(1, 4))]
        return self.turns(steps, depth)

    def tied(self):
        """A reference that one turn binds to another place and a later turn writes through. Its places have no other use in the loop."""
        r = self.rnd
        on = ['a', 'b'] + (['c'] if 'c' in self.has and r.random() < 0.5 else [])
        q = self.new('q')
        r.shuffle(on)
        first = on.pop()
        way = r.choice(['plain', 'plain', 'struct', 'option'])
        if way == 'plain':
            decl, to, bind = f'(mut({q}) : &mut u32) = &mut {first}', f'{q}.*', lambda x: f'{q} = &mut {x}'
        elif way == 'struct':
            decl, to, bind = f'mut({q}) := tied(&mut {first})', f'{q}.r.*', lambda x: f'{q} = tied(&mut {x})'
        else:
            decl, to, bind = f'(mut({q}) : Option(&mut u32)) = .None', 'z.*.*', lambda x: f'{q} = .Some(&mut {x})'
        places, self.places = self.places, [x for x in self.places if x not in ('a', 'b', 'c')] + [f'd{q}']
        before = f'(mut(d{q}) : u32) = {r.choice(["p0", "p1", self.lit()])}'
        kept, self.saved = self.saved, [x for x in self.saved if x[1] not in on]
        had = set(self.has)
        self.has.discard('keep')

        def write():
            v, k = self.value(), self.new('v')
            w = r.choice([f'{{ {k} := {v}; {to} = {k}; }}', f'{{ {k} := {v}; set_by(&mut {to}, {k}); }}', f'again(&mut {to}, u32({r.randint(0, 3)}))', f'{{ {k} := {to}.wrapping_add({v}); {to} = {k}; }}'])
            return f'match(&mut {q}, .Some(z) => {{ {w}; }}, .None => ())' if way == 'option' else w

        def steps():
            # Each place is bound once in the text: a second time it would still be lent.
            out = [write()]
            if way == 'option':
                on.append(first)
            for x in on:
                then = r.choice(['', '', '; break', '; continue', f'; {write()}'])
                out.append(f'if({self.test()}, {{ {bind(x)}{then}; }})' if then or r.random() < 0.7 else bind(x))
            if r.random() < 0.3:
                out.append(self.turns(lambda: [write()], 1))
            out += [self.step(2) for _ in range(r.randint(0, 2))]
            r.shuffle(out)
            return out
        text = self.turns(steps, 0)
        end = [write()] if r.random() < 0.3 else []
        self.places, self.saved, self.has = places, kept, had
        return ';\n  '.join([before, decl, text] + end)

    run = Later.run


def program(seed, functions, inputs, later, defaults, behind, called, read, turns):
    rnd = random.Random(seed)
    fns, all_ = [], []
    for n in range(functions):
        if later and rnd.random() < later:
            all_.append(Later(rnd, n))
            continue
        if defaults and rnd.random() < defaults:
            all_.append(Defaults(rnd, n))
            continue
        fns.append(Fn(rnd, n, [f for f in fns if len(f.text) < 700]))
        all_.append(fns[-1])
    # Beside the others and each from a source of its own, so that the others of a seed stay what they are.
    all_ += [Behind(random.Random(f'behind/{seed}/{n}'), n) for n in range(functions, functions + behind)]
    all_ += [Called(random.Random(f'called/{seed}/{n}'), n) for n in range(functions + behind, functions + behind + called)]
    all_ += [Read(random.Random(f'read/{seed}/{n}'), n) for n in range(functions + behind + called, functions + behind + called + read)]
    k = functions + behind + called + read
    all_ += [Turns(random.Random(f'turns/{seed}/{n}'), n) for n in range(k, k + turns)]
    main = '''main :: (fn(io : Io) -> unit)({
  which := _given("FUZZ_FUNCTION");
  (mut(k) : usize) = _given("FUZZ_INPUT");
  while(k < usize(%d), k = (k + usize(1)), {
    eprintln(`@${k}`);
%s  });
});
export(main);
''' % (inputs, ''.join(f.run() for f in all_))
    return HEAD + (BEHIND if behind else '') + (CALLED if called else '') + (READ if read else '') + (TURNS if turns else '') + ''.join(f.text for f in all_) + main


ROW = re.compile(r'^\S*?([^/\s:]+\.yo:\d+:\d+): (?:\S+: )?(.*?): (proved|runs|cannot run|nothing to prove)')
AT = re.compile(r'\(at \S*?([^/\s:]+\.yo:\d+:\d+)\)')


def waits_for_a_signal(text):
    """The numbers of the functions that ask for a signal."""
    found, n = set(), None
    for line in text.split('\n'):
        m = re.match(r'fn(\d+)(_in)? ::', line)
        if m:
            n = int(m.group(1))
        if n is not None and 'ring_soon(' in line:
            found.add(n)
    return found


def by_input(r):
    """What a run said of each input, and how it ended with the last one."""
    said = re.split(r'^(?=@\d+$)', r.stderr, flags=re.M)
    return said[:-1] + [f'{said[-1]}[{r.returncode}]']


def agree(run, exe, kept, by_clock):
    """Whether the build without its proved checks does what the other one does, whose run from this input on is `kept`.

    On a busy machine a signal may miss the sleep that it is meant for, and then one build does not agree with itself either. So
    a function that waits for one runs eight times, and what it did for an input twice, the other build has to do for it too."""
    gone = run(exe + '-erased')
    if not by_clock:
        return (gone.returncode, gone.stderr) == (kept.returncode, kept.stderr)
    times = Counter(by_input(gone))
    for _ in range(7):
        times.update(by_input(run(exe + '-erased')))
    does = set(by_input(kept))
    for _ in range(40):
        if all(n < 2 or said in does for said, n in times.items()):
            return True
        does.update(by_input(run(exe)))
    return False


def judge(opts, seed, where):
    """What came of one program, `None` when the time is up."""
    if opts.until and time.time() > opts.until:
        return None
    name = f'g{seed}'
    path = os.path.join(where, f'{name}.yo')
    with open(path, 'w') as f:
        if opts.shape == 'bodies':
            functions, inputs = opts.functions + opts.behind + opts.called + opts.read + opts.turns, opts.inputs
            f.write(program(seed, opts.functions, opts.inputs, opts.later, opts.defaults, opts.behind, opts.called, opts.read, opts.turns))
        else:
            _, functions, inputs = shapes.SHAPES[opts.shape]
            f.write(shapes.program(opts.shape, seed))
    exe = os.path.join(where, name)
    by_clock = waits_for_a_signal(open(path).read())
    c = subprocess.run([opts.yo, 'compile', path, '--std-path', os.path.abspath(opts.std_path), '--report', '--optimize', '1', '-I', where, '-o', exe] + opts.compile, capture_output=True, text=True, cwd=where)
    if c.returncode != 0 or not os.path.exists(exe):
        lines = [l for l in (c.stdout + c.stderr).split('\n') if l]
        at = next((i for i, l in enumerate(lines) if l.startswith('error')), max(0, len(lines) - 12))
        return dict(seed=seed, broken='\n'.join(lines[at:at + 12]))
    if opts.erased:
        e = subprocess.run([opts.yo, 'compile', path, '--std-path', os.path.abspath(opts.std_path), '--proved-checks', 'erase', '--optimize', '1', '-I', where, '-o', exe + '-erased'] + opts.compile,
                           capture_output=True, text=True, cwd=where)
        if e.returncode != 0:
            return dict(seed=seed, broken='without its proved checks:\n' + '\n'.join((e.stdout + e.stderr).split('\n')[-12:]))
    open_, proved, rows, told = set(), set(), 0, []
    for line in c.stdout.split('\n'):
        m = ROW.match(line)
        if m:
            rows += 1
            (proved if m.group(3) == 'proved' and ' of ' not in m.group(2) else open_).add(m.group(1))
    watched = proved - open_
    failed, unlisted, ended, wrong, lost = set(), set(), 0, [], []
    for fn in range(functions):
        k = 0
        while k < inputs:
            def run(which):
                return subprocess.run([which], capture_output=True, text=True, timeout=120, env=dict(os.environ, FUZZ_FUNCTION=str(fn), FUZZ_INPUT=str(k)))

            try:
                r = run(exe)
            except subprocess.TimeoutExpired:
                lost.append(f'{name}: fn{fn} did not end within 120 s, from input {k} on')
                break
            if opts.erased:
                try:
                    same = agree(run, exe, r, fn in by_clock)
                except subprocess.TimeoutExpired:
                    same = False
                if not same:
                    told.append(f'{name}: fn{fn} from input {k} on: a build without its proved checks does something else: {path}')
                    break
            at = [int(l[1:]) for l in r.stderr.split('\n') if re.fullmatch(r'@\d+', l)]
            last = at[-1] if at else k
            ended += last - k + (r.returncode == 0)
            if r.returncode == 0:
                break
            m = AT.search(r.stderr + r.stdout)
            if not m:
                lost.append(f'{name}: fn{fn} on input {last} ended with {r.returncode} and named no place: {(r.stderr + r.stdout)[-200:]!r}')
                break
            failed.add(m.group(1))
            if m.group(1).startswith(name + '.yo:') and m.group(1) not in proved | open_:
                unlisted.add(m.group(1))
            if m.group(1) in watched:
                wrong.append(f'{name}: fn{fn} on input {last}: a proved check failed at {m.group(1)}: {path}')
                break
            k = last + 1
    for f in wrong + told + lost + [f'{name}: the check at {at} failed and is not in the report: {path}' for at in sorted(unlisted)]:
        print(f, flush=True)
    return dict(seed=seed, broken=None, rows=rows, proved=len(watched), failed=len(failed - unlisted), ended=ended, wrong=len(wrong), lost=len(lost), told=len(told), unlisted=len(unlisted))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--yo', required=True)
    p.add_argument('--std-path', default='./std')
    p.add_argument('--seed', type=int, default=1)
    p.add_argument('--programs', type=int, default=8, help='how many (ignored with --seconds)')
    p.add_argument('--seconds', type=int, help='begin no program after this time')
    p.add_argument('--functions', type=int, default=50)
    p.add_argument('--inputs', type=int, default=40)
    p.add_argument('--later', type=float, default=0.3, help='the share of functions whose locals are lent somewhere (class Later)')
    p.add_argument('--defaults', type=float, default=0.1, help='the share of functions that call members which an impl leaves to the default of its trait (class Defaults)')
    p.add_argument('--behind', type=int, default=10, help='how many functions more, whose places an `unsafe` helper keeps behind a raw pointer (class Behind)')
    p.add_argument('--called', type=int, default=10, help='how many functions more, in which the run time or std calls code of the program that writes a place (class Called)')
    p.add_argument('--read', type=int, default=6, help='how many functions more, in which a read or a wait runs code that writes a place (class Read)')
    p.add_argument('--turns', type=int, default=8, help='how many functions more, whose loops have turns that depend on earlier ones (class Turns)')
    p.add_argument('--shape', choices=['bodies'] + list(shapes.SHAPES), default='bodies', help='which programs: those of this script, or those of proved_checks_shapes.py, which have a fixed number of functions and inputs')
    p.add_argument('--erased', action='store_true', help='build each program without its proved checks too, and compare what both do')
    p.add_argument('--jobs', type=int, default=3)
    p.add_argument('--keep', help='write the programs to this directory and leave them there')
    p.add_argument('--compile', action='append', default=[], help='an option more for `yo compile`')
    opts = p.parse_args()
    opts.yo = os.path.abspath(opts.yo)
    opts.until = time.time() + opts.seconds if opts.seconds else None
    count = 100000 if opts.seconds else opts.programs
    with tempfile.TemporaryDirectory() as tmp:
        where = os.path.abspath(opts.keep or tmp)
        os.makedirs(where, exist_ok=True)
        with open(os.path.join(where, 'fuzz_tick.h'), 'w') as f:
            f.write(HIDDEN_HEADER)
        with open(os.path.join(where, 'overlaid.h'), 'w') as f:
            f.write(shapes.OVERLAID)
        with ThreadPoolExecutor(opts.jobs) as pool:
            got = list(pool.map(lambda s: judge(opts, s, where), range(opts.seed, opts.seed + count)))
    got = [g for g in got if g]
    broken = [g for g in got if g['broken']]
    good = [g for g in got if not g['broken']]
    for g in broken:
        print(f'g{g["seed"]} did not compile:\n{g["broken"]}')
    total = lambda k: sum(g[k] for g in good)
    print(f'{len(good)} program(s) from seed {opts.seed}: {total("rows")} checks, {total("proved")} proved places watched, {total("failed")} other places failed, {total("ended")} calls returned')
    print(f'WRONG PROOFS: {total("wrong")}')
    if opts.erased:
        print(f'FUNCTIONS THAT DO SOMETHING ELSE WITHOUT THEIR PROVED CHECKS: {total("told")}')
    print(f'programs that did not compile: {len(broken)}; functions that ended without naming a check: {total("lost")}')
    print(f'checks that failed and are not in the report: {total("unlisted")}')
    sys.exit(3 if total('wrong') or total('told') else 4 if broken or total('lost') else 5 if total('unlisted') else 0)


if __name__ == '__main__':
    main()
