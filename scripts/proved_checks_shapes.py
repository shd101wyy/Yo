"""Two more shapes of programs for proved-checks-fuzz.py (`--shape`), by a reader of the prover who had only its rules.

`nested`: values inside values (structs, enums with a payload, the null pointer as a variant, C unions, arrays of arrays,
boxes, lists), written through fields, matches, callees, closures, swaps and destructors. A claim says that a place still has
the value that was read before, or a small constant.
`integers`: expressions over all ten integer types, with casts, shifts and wrapping members, under random guards, called at
the ends of the type.

`program(shape, seed)` is the text of one program, and `SHAPES[shape]` how many functions it has and how many inputs each takes.
"""
import random, re

# The header that `nested` needs beside the program, named as in its `c_include`.
OVERLAID = """#ifndef OVERLAID_H
#define OVERLAID_H
#include <stdint.h>
typedef union { uint32_t x; uint32_t y; } U;
typedef union { int32_t x; int32_t y; } V;
#endif
"""
START = """{ getenv, atoi } :: import("std/libc/stdlib");
{ assert } :: import("std/assert");
{ eprintln } :: import("std/fmt");
_given :: (fn(name : &str) -> usize)({
  text := name.to_owned().to_cstr_checked().unwrap();
  match(unsafe(getenv((*char)(text.ptr().unwrap()))), .Some(v) => usize(unsafe(atoi(v))), .None => usize(0))
});
"""


def main_of(inputs, before, calls):
    """`main`: the function and the first input come from the environment, and each input is named before its call."""
    return ('main :: (fn() -> unit)({\n  which := _given("FUZZ_FUNCTION");\n  (mut(i) : usize) = _given("FUZZ_INPUT");\n'
            f'  while(i < usize({inputs}), i = (i + usize(1)), {{\n    eprintln(`@${{i}}`);\n{before}    cond(\n'
            + ''.join(f'      (which == usize({n})) => {c},\n' for n, c in enumerate(calls))
            + '      true => ()\n    );\n  });\n});\nexport(main);\n')


NESTED = r"""{ ArrayList } :: import("std/collections/array-list");
{ swap, replace } :: import("std/mem");
U :: struct(x : u32, y : u32);
c_include("\"overlaid.h\"", U : Type);
V :: struct(x : i32, y : i32);
c_include("\"overlaid.h\"", V : Type);
Vh :: struct(v : V, k : i32);
P :: struct(x : i32, y : u8);
derive(P, Copy, Clone);
E :: enum(A, B(v : i32), C(p : P), D(a : Array(i32, usize(2)), k : usize));
derive(E, Copy, Clone);
N :: enum(Nil, Pt(q : *i32));
derive(N, Copy, Clone);
Q :: struct(p : P, a : Array(i32, usize(3)), o : Option(i32), e : E, k : usize, n : N, b : bool);
derive(Q, Copy, Clone);
O :: struct(q : Box(Q), l : ArrayList(i32), m : Array(Array(i32, usize(3)), usize(2)), f : Option(Box(i32)));
(mut(g) : i32) = i32(0);
(mut(cell) : i32) = i32(7);
ptr :: (fn(z : bool) -> *i32)({ n := usize(0); if(z, unsafe(unsafe.cast(addr_of(n), **i32).*), unsafe(addr_of(cell))) });
mkq :: (fn(n : i32) -> Q)(Q(p : P(x : n, y : u8(1)), a : [n, i32(2), i32(3)], o : if(n > i32(3), .Some(n), .None), e : if(n > i32(2), E.B(v : n), E.A), k : usize(1), n : if(n > i32(1), N.Pt(q : ptr(n > i32(4))), N.Nil), b : (n > i32(0))));
mko :: (fn(n : i32) -> O)(O(q : Box.new(mkq(n)), l : ArrayList(i32).from([n, i32(4), i32(5)]), m : [[n, i32(1), i32(2)], [i32(3), i32(4), n]], f : if(n > i32(2), .Some(Box.new(n)), .None)));
h_i :: (fn(x : &mut i32, n : i32) -> unit)({ x.* = (n & i32(15)); });
h_ie :: (fn(x : &mut i32, n : i32, ensures(x.* == (n & i32(15)))) -> unit)({ for(usize(0) .. usize(2), _i => ()); x.* = (n & i32(15)); });
h_if :: (fn(x : &mut i32, n : i32) -> i32)({ o := x.*; if(n > i32(3), { x.* = i32(1); return(i32(0)); }); o & i32(31) });
h_k :: (fn(x : &mut usize, n : i32) -> unit)({ x.* = if(n > i32(2), usize(2), usize(0)); });
h_p :: (fn(p : &mut P, n : i32) -> unit)({ if(n > i32(2), { p.* = P(x : i32(0), y : u8(9)); }, { p.x = (n & i32(7)); }); });
h_e :: (fn(e : &mut E, n : i32) -> unit)({ match(e, .B(v) => { v.* = (n & i32(7)); }, .C(p) => h_p(&mut p.*, n), .D(a, k) => { a(usize(0)) = i32(3); k.* = usize(0); }, .A => { }); if(n == i32(5), { e.* = E.D(a : [n, n], k : usize(1)); }); });
h_q :: (fn(q : &mut Q, n : i32) -> unit)({ h_p(&mut q.p, n); h_e(&mut q.e, n); if(n == i32(4), { q.a = [i32(0), i32(0), i32(0)]; }); });
h_qe :: (fn(q : &mut Q, n : i32, ensures(q.p.x == old(q.p.x)), ensures(q.k <= usize(2))) -> unit)({ h_e(&mut q.e, n); q.k = if(n > i32(1), usize(2), usize(1)); q.b = !q.b; });
h_n :: (fn(x : &mut N, n : i32) -> unit)({ match(x, .Pt(q) => { q.* = ptr(n > i32(2)); }, .Nil => { x.* = N.Pt(q : ptr(n > i32(3))); }); });
h_o :: (fn(o : &mut Option(i32), n : i32) -> unit)({ match(o, .Some(v) => { v.* = (n & i32(3)); }, .None => ()); if(n == i32(3), { _t := o.take(); }); });
h_l :: (fn(l : &mut ArrayList(i32), n : i32) -> unit)({ if(n > i32(3), { _p := l.pop(); }, { l.push(n); }); });
r_q :: (fn(q : &Q) -> i32)(match(&q.e, .B(v) => (v.* & i32(63)), .C(p) => (p.x & i32(63)), .D(a, k) => if(k.* < usize(2), a(k.*) & i32(63), i32(1)), .A => i32(0)));
pick :: (fn(a : &mut i32, b : &mut i32, c : bool) -> &mut i32)(if(c, &mut a.*, &mut b.*));
run0 :: (fn(f : &mut Impl(FnMut(n : i32) -> unit), n : i32) -> unit)({ f(n); });
run1 :: (fn(f : &mut Impl(FnMut(n : i32) -> unit), n : i32) -> unit)({ for(usize(0) .. usize(2), _i => f(n)); });
Dr :: struct(at : &mut i32, v : i32);
impl(Dr, Drop(drop : (fn(self : &mut Self) -> unit)({ self.at.* = self.v; })));
"""
LOCALS = [
    'g = i32(0);', 'mut(q) := mkq(n);', 'mut(o) := mko(n);', 'mut(e) := if(c, E.B(v : n), E.C(p : P(x : n, y : u8(4))));',
    'mut(z) := N.Pt(q : ptr(false));', 'mut(x0) := n;', 'mut(x1) := i32(1);', 'mut(k0) := k;',
    'mut(arr) := [i32(1), n, i32(3), i32(4)];', 'mut(t) := (P(x : n, y : u8(1)), i32(2));',
    'mut(vh) := Vh(v : V(x : n, y : n), k : n);', 'mut(vs) := [V(x : i32(1), y : i32(1)), V(x : n, y : n)];',
]
VARIANTS = ['A', 'B(_)', 'C(_)', 'D(_, _)']


class Nested:
    """Writes one function: `i32s`, `counts` and `written` are the names in scope (integers, `usize` ones, and the `usize`
    ones that may be written), and `saved` the values read so far, each with the place it was read from."""

    def __init__(self, seed):
        self.rnd, self.names = random.Random(seed), 0

    def new(self, prefix):
        self.names += 1
        return f'{prefix}{self.names}'

    def index(self, length):
        """An index that is below `length` most of the time."""
        r = self.rnd.random()
        if r < 0.5:
            return f'usize({self.rnd.randrange(length)})'
        if r < 0.75:
            return self.rnd.choice(self.counts)
        return f'({self.rnd.choice(self.counts)} & usize(1))'

    def q(self):
        return self.rnd.choice(['q', 'q', 'o.q.*'])

    def place(self):
        """An `i32`."""
        r, q = self.rnd.randrange(17), self.q()
        if r < 3:
            return self.rnd.choice(self.i32s)
        return [f'{q}.p.x', f'{q}.a({self.index(3)})', f'o.m({self.index(2)})({self.index(3)})', f'o.l({self.index(3)})', f'arr({self.index(4)})', 'g',
                f'{q}.p.x', f'{q}.a({self.index(3)})', 't.1', 't.0.x', 'vh.v.x', 'vh.v.y', 'vs(usize(0)).x', 'vs(usize(0)).y'][r - 3]

    def count_place(self):
        return self.rnd.choice(self.written + [self.q() + '.k'])

    def enum_place(self):
        return self.rnd.choice(['e', 'e', self.q() + '.e'])

    def niche_place(self):
        return self.rnd.choice(['z', self.q() + '.n'])

    def value(self, depth=0):
        r, rnd = self.rnd.randrange(12), self.rnd
        if r < 3:
            return f'i32({rnd.randrange(9)})'
        if r < 6 or depth > 1:
            return self.place()
        if r < 7:
            return f'(({self.value(depth + 1)} & i32(63)) + i32({rnd.randrange(4)}))'
        if r < 8:
            return f'({self.value(depth + 1)} & i32({rnd.choice([1, 3, 7, 15])}))'
        if r < 9:
            return f'if({self.test(depth + 1)}, {self.value(depth + 1)}, {self.value(depth + 1)})'
        if r < 10:
            return f'i32({self.q()}.p.y)'
        if r < 11:
            return f'r_q(&{self.q()})'
        return f'(({self.value(depth + 1)} & i32(31)) - ({self.value(depth + 1)} & i32(31)))'

    def small(self):
        """A value that reads no place a match holds."""
        return self.rnd.choice(['n', 'x0', f'i32({self.rnd.randrange(9)})', '(x1 & i32(7))'])

    def count(self):
        return self.rnd.choice([f'usize({self.rnd.randrange(4)})', self.count_place(), f'({self.count_place()} & usize(3))', 'o.l.len()', self.rnd.choice(self.counts)])

    def is_variant(self):
        return f'match(&{self.enum_place()}, .{self.rnd.choice(VARIANTS)} => true, _ => false)'

    def is_pointer(self):
        return f'match(&{self.niche_place()}, .Pt(_) => true, .Nil => false)'

    def test(self, depth=0):
        r = self.rnd.randrange(9)
        if r < 3:
            return f'({self.value(depth + 1)} {self.rnd.choice(["<", "<=", "==", "!=", ">", ">="])} {self.value(depth + 1)})'
        if r < 4:
            return f'({self.count()} {self.rnd.choice(["<", "<=", "==", ">"])} {self.count()})'
        if r < 5:
            return 'c'
        if r < 6:
            return f'{self.q()}.b'
        if r < 7:
            return f'{self.q()}.o.is_some()'
        return self.is_pointer() if r < 8 else self.is_variant()

    def to_save(self):
        r = self.rnd.randrange(12)
        if r < 5:
            return self.place()
        return [self.count_place, lambda: 'o.l.len()', lambda: self.q() + '.o.is_some()', self.is_pointer, self.is_variant,
                lambda: f'r_q(&{self.q()})', lambda: 'o.f.is_some()'][r - 5]()

    def enum_value(self):
        return self.rnd.choice(['E.A', f'E.B(v : {self.value(1)})', f'E.C(p : P(x : {self.value(1)}, y : u8(2)))', f'E.D(a : [{self.value(1)}, i32(1)], k : {self.count()})'])

    def block(self, depth, length, more=None):
        """Statements, one step to the right. What they name ends with them; `more` is a counter they may read."""
        kept = list(self.i32s), list(self.counts), list(self.written), list(self.saved)
        if more:
            self.counts.append(more)
        out = [line for _ in range(length) for line in self.step(depth)]
        self.i32s, self.counts, self.written, self.saved = kept
        return ['  ' + line for line in out]

    def claim(self):
        if self.saved and self.rnd.random() < 0.75:
            name, place = self.rnd.choice(self.saved[-6:])
            return [f'assert({place} == {name}, "claimed");']
        return [f'assert({self.rnd.choice([self.test, lambda: f"({self.place()} == i32({self.rnd.randrange(9)}))", lambda: f"({self.place()} <= i32(63))", lambda: f"({self.count_place()} < usize(3))"])()}, "claimed");']

    def call(self):
        """A call that is lent a place, a swap, a closure or a destructor."""
        rnd = self.rnd
        r = rnd.randrange(10)
        if r == 0:
            return [f'h_{rnd.choice(["i", "ie"])}(&mut {self.place()}, n);']
        if r == 1:
            name, place = self.new('w'), self.place()
            self.i32s.append(name)
            return [f'mut({name}) := h_if(&mut {place}, n);']
        if r == 2:
            return [f'h_e(&mut {self.enum_place()}, n);']
        if r == 3:
            return [f'h_{rnd.choice(["q", "qe"])}(&mut {self.q()}, n);']
        if r == 4:
            return [rnd.choice([f'h_n(&mut {self.niche_place()}, n);', f'h_o(&mut {self.q()}.o, n);', f'h_k(&mut {self.count_place()}, n);'])]
        if r == 5:
            return [rnd.choice(['h_l(&mut o.l, n);', '{ _t := o.f.take(); };', 'o.f = .Some(Box.new(n));', f'h_p(&mut {self.q()}.p, n);'])]
        if r == 6:
            return [rnd.choice(['swap(&mut q.a(usize(0)), &mut arr(usize(1)));', 'swap(&mut q.e, &mut e);', 'swap(&mut q, &mut o.q.*);', 'swap(&mut q.n, &mut z);',
                                '{ _o := replace(&mut q.p, P(x : n, y : u8(3))); };'])]
        if r == 7:
            return [f'{{ w := pick(&mut q.p.x, &mut arr({self.index(4)}), {self.test(1)}); w.* = i32({rnd.randrange(9)}); }};']
        if r == 8:
            place = rnd.choice(['q.p.x', 'x0', 'x1', 'arr(usize(2))', 'o.m(usize(1))(usize(2))', 'q.a(usize(1))'])
            return [f'{{ _d := Dr(at : &mut {place}, v : i32({rnd.randrange(9)})); }};']
        place = rnd.choice(['x0', 'x1', 'q.p.x', 'q.e', 'q'])
        does = {'q.e': 'h_e(&mut w.*, m);', 'q': 'h_q(&mut w.*, m);'}.get(place, 'w.* = (m & i32(7));')
        return [f'run{rnd.randrange(2)}(&mut ({{ w : &mut {place} }}(m) => {{ {does} }}), n);']

    def step(self, depth):
        rnd = self.rnd
        r = rnd.randrange(40)
        if r < 7:
            name, place = self.new('s'), self.to_save()
            self.saved.append((name, place))
            return [f'{name} := {place};']
        if r < 13:
            return self.claim()
        if r < 17:
            return [f'{self.place()} = {self.value()};']
        if r < 18:
            return [f'{self.count_place()} = {self.count()};']
        if r < 19:
            return [f'{self.enum_place()} = {self.enum_value()};']
        if r < 20:
            return [f'{self.q()}.o = {rnd.choice([".None", f".Some({self.value(1)})"])};']
        if r < 21:
            z = self.niche_place()
            out = [f'{z} = {rnd.choice(["N.Nil", "N.Pt(q : ptr(c))", "N.Pt(q : ptr(c))", "N.Pt(q : ptr(n > i32(2)))"])};']
            return out + ([f'assert(match(&{z}, .Pt(_) => true, .Nil => false), "claimed");'] if rnd.random() < 0.6 else [])
        if r < 22:
            return [f'q = {rnd.choice(["o.q.*", "mkq(n)"])};']
        if r < 32:
            return self.call()
        if depth >= 2:
            return self.claim()
        if r < 35:
            return [f'if({self.test()}, {{'] + self.block(depth + 1, rnd.randrange(1, 4)) + ['}, {'] + self.block(depth + 1, rnd.randrange(3)) + ['});']
        if r < 36:
            i = self.new('ix')
            inner = self.block(depth + 1, rnd.randrange(1, 4), i)
            leave = [f'  if({self.test()}, {rnd.choice(["break", "continue"])});'] if rnd.random() < 0.4 else []
            return [f'for(usize(0) .. usize({rnd.randrange(1, 4)}), {i} => {{'] + inner + leave + [f'  consume({i});', '});']
        if r < 37:
            j = self.new('j')
            inner = self.block(depth + 1, rnd.randrange(1, 4), j)
            return [f'mut({j}) := usize(0);', f'while({j} < {rnd.choice(["usize(2)", "usize(3)", "k"])}, {j} = ({j} + usize(1)), {{'] + inner + ['});']
        if r < 39:
            place, variant, name = self.enum_place(), rnd.choice(['B', 'C']), self.new('b')
            at = f'{name}.x' if variant == 'C' else f'{name}.*'
            lent, does = rnd.choice([('&', f'assert({at} <= i32(63), "claimed");'), ('&mut ', f'{at} = {self.small()};')])
            return [f'match({lent}{place}, .{variant}({name}) => {{ {does} }}, _ => ());']
        name = self.new('y')
        return [f'match({self.q()}.o, .Some({name}) => {{ x0 = ({name} & i32(15)); }}, .None => {{ x1 = i32(2); }});']

    def function(self, n):
        self.i32s, self.counts, self.written, self.saved = ['x0', 'x1', 'n'], ['k', 'k0'], ['k0'], []
        lines = [line for _ in range(self.rnd.randrange(9, 20)) for line in self.step(0)]
        # `n` is a parameter and `g` a global: neither is written or lent by its name here.
        lines = [re.sub(r'&mut (n|g)([,)])', r'&mut x0\2', line) for line in lines if not re.match(r'\s*n = ', line)]
        end = ['eprintln(`= ${x0} ${x1} ${k0} ${arr(usize(1))}`);']
        return '\n'.join([f'fn{n} :: (fn(n : i32, k : usize, c : bool) -> unit)(unsafe({{'] + ['  ' + line for line in LOCALS + lines + end] + ['}));', ''])


def nested(seed, functions, inputs):
    made = Nested(seed)
    text = ''.join(made.function(n) for n in range(functions))
    args = '    n := i32(i % usize(6));\n    k := ((i / usize(6)) % usize(2));\n    c := ((i / usize(12)) == usize(0));\n'
    return START + NESTED + text + main_of(inputs, args, [f'fn{n}(n, k, c)' for n in range(functions)])


TYPES = {name + str(bits): (bits, name == 'i') for bits in (8, 16, 32, 64) for name in 'ui'} | {'usize': (64, False), 'isize': (64, True)}


def literal(v, ty):
    return f'{ty}({v})' if v >= 0 else f'{ty}(-{-v})'


def ends(ty):
    """The values at the ends of a type and around zero: each function is called with every pair of them."""
    bits, signed = TYPES[ty]
    low, high = (-(1 << bits - 1), (1 << bits - 1) - 1) if signed else (0, (1 << bits) - 1)
    return sorted({low, low + 1, high, high - 1, 0, 1, 2, 7, high // 2, high // 2 + 1} | ({-1, -2, -7, -8} if signed else {bits - 1, bits}))


MOST_ENDS = max(len(ends(ty)) for ty in TYPES)


class Integers:
    """Writes one function over `a` and `b`, two values of one type."""

    def __init__(self, rnd):
        self.rnd, self.ty = rnd, rnd.choice(list(TYPES))
        self.bits, self.signed = TYPES[self.ty]

    def constant(self):
        near = [v for v in ends(self.ty) if -9 < v < 10]
        return literal(self.rnd.choice(ends(self.ty) if self.rnd.random() < 0.4 else near), self.ty)

    def value(self, depth=0):
        rnd, ty = self.rnd, self.ty
        r = rnd.randrange(17)
        if r < 5 or depth > 1:
            return rnd.choice(['a', 'b', 'a', 'b', self.constant()])
        x = self.value(depth + 1)
        if not re.search(r'\b[ab]\b', x):
            x = rnd.choice('ab')
        if r < 8:
            return f'({x} {rnd.choice("+-*")} {self.value(depth + 1)})'
        if r < 9:
            return f'({x} {rnd.choice("/%")} {rnd.choice([self.constant(), self.value(depth + 1)])})'
        if r < 11:
            return f'({x} {rnd.choice("&|^")} {rnd.choice([self.constant(), self.value(depth + 1)])})'
        if r < 13:
            by = rnd.choice([literal(rnd.randrange(self.bits), ty), f'(b & {literal(self.bits - 1, ty)})', f'(b & {literal(3, ty)})'])
            return f'({x} {rnd.choice(["<<", ">>"])} {by})'
        if r < 15:
            return f'({x}).wrapping_{rnd.choice(["add", "sub", "mul"])}({self.value(depth + 1)})'
        if r < 16:
            return f'{ty}({rnd.choice(list(TYPES))}({x}))'
        return rnd.choice([f'(~{x})', f'(-{x})' if self.signed else f'(~{x})', f'if({self.test(2)}, {x}, {self.value(depth + 1)})'])

    def test(self, depth=0):
        r = self.rnd.randrange(8)
        if depth < 2 and r == 0:
            return f'({self.test(depth + 1)} {self.rnd.choice(["&&", "||"])} {self.test(depth + 1)})'
        if depth < 2 and r == 1:
            return f'(!{self.test(depth + 1)})'
        return f'({self.value(1)} {self.rnd.choice(["<", "<=", "==", "!=", ">", ">="])} {self.value(1)})'

    def function(self, n):
        rnd = self.rnd
        body = [
            lambda: f'assert({self.test()}, "claimed");',
            lambda: f'if({self.test()}, {{ assert({self.test()}, "claimed"); }});',
            lambda: f'x := {self.value()}; y := {self.value()}; assert((x {rnd.choice(["<=", ">=", "==", "<"])} y), "claimed"); eprintln(`= ${{x}} ${{y}}`);',
            lambda: f'x := {self.value()}; assert((x {rnd.choice(["<=", ">=", "!="])} {self.constant()}), "claimed"); eprintln(`= ${{x}}`);',
            lambda: f'at := [u8(0), u8(1), u8(2), u8(3)]; x := {self.value()}; if({self.test()}, {{ eprintln(`= ${{at(usize(x))}}`); }});',
        ][rnd.randrange(5)]()
        return f'fn{n} :: (fn(a : {self.ty}, b : {self.ty}) -> unit)({{ {body} }});\n'


def integers(seed, functions, inputs):
    rnd = random.Random(seed)
    made = [Integers(rnd) for _ in range(functions)]
    text = ''.join(f'v_{ty} :: (fn(i : usize) -> {ty})({{ of := [{", ".join(literal(v, ty) for v in ends(ty))}]; of(i % usize({len(ends(ty))})) }});\n' for ty in TYPES)
    text += ''.join(f.function(n) for n, f in enumerate(made))
    return START + text + main_of(inputs, '', [f'fn{n}(v_{f.ty}(i / usize({MOST_ENDS})), v_{f.ty}(i % usize({MOST_ENDS})))' for n, f in enumerate(made)])


SHAPES = {'nested': (nested, 30, 24), 'integers': (integers, 70, MOST_ENDS * MOST_ENDS)}


def program(shape, seed):
    make, functions, inputs = SHAPES[shape]
    return make(seed, functions, inputs)
