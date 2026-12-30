# gcc deletes the increment of a cloned count, and the program frees a value that is in use

**Severity:** S1 — a program that is right corrupts its heap when gcc compiles its C at `-O2` or `-O3`, from the default emitter too. gcc 11 to 14.3 and 15.1. clang is not affected. GitHub issue #2977.

**Found:** 2026-12-30, when the compiler's own C, compiled by gcc 14.3 with another inlining limit, crashed in `check ./src`. **Status:** fixed (v0.2.97).

## Reproducer

The Yo program (`tests/cli-cases/gcc-keeps-the-count-of-a-cloned-option`), built with `yo compile main.yo --cc gcc --optimize 2`, has to print `6 6 6`. Without the repair it ends with glibc's `unaligned tcache chunk detected`, with gcc 11.5, 12.4, 13.3, 14.3 and 15.1, at `-O2` and `-O3`; the C of `YO_EMIT_VIA=yir` does so at `-O2`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Id :: struct(shared : Rc(u64));
derive(Id, Clone);
Kind :: enum(Block, Function, Loop);
derive(Kind, Clone);
Scope :: struct(outer : Option(Id), env : Option(Rc(u64)), live : bool, kind : Option(Kind), used : bool, depth : Option(i32), last : Option(Id), was : Option(Kind));
derive(Scope, Clone);
Unit :: struct(size : Option(usize), open : bool, of : Option(Kind), kind : Kind, name : Option(String), scope : Scope);
derive(Unit, Clone);
at_a :: (fn(s : &Unit) -> Unit)(s.clone());
at_b :: (fn(s : &Unit) -> Unit)(s.clone());
at_c :: (fn(s : &Unit) -> Unit)(s.clone());
at_d :: (fn(s : &Unit) -> Unit)(s.clone());
main :: (fn() -> unit)({
  a := Rc(u64).new(u64(1));
  b := Rc(u64).new(u64(2));
  c := Rc(u64).new(u64(3));
  scope := Scope(outer : .Some(Id(shared : a.clone())), env : .Some(b.clone()), live : true, kind : .Some(Kind.Loop), used : true, depth : .Some(i32(4)), last : .Some(Id(shared : c.clone())), was : .Some(Kind.Loop));
  one := Unit(size : .Some(usize(3)), open : true, of : .Some(Kind.Loop), kind : Kind.Loop, name : .Some(`text`), scope : scope);
  w := at_a(&one);
  x := at_b(&one);
  y := at_c(&one);
  z := at_d(&one);
  println(`${Rc.strong_count(&a)} ${Rc.strong_count(&b)} ${Rc.strong_count(&c)}`);
  println(`${w.open} ${x.open} ${y.open} ${z.open}`);
});
export(main);
```

The published v0.2.96 has the fault. Of 170 random programs that clone nested values, compiled by gcc 14.3 at `-O2`, `-O3` and `-O2 -flto` without the repair, 23 went wrong, 15 of them with the default emitter's C.

Before v0.2.97: use clang, or pass `--cflags=-fno-tree-pta`.

The same in C, with no Yo in it. gcc 11.5, 12.4, 13.3, 13.5, 14.3 and 15.1 print `9 9 5 9 9` at `-O2`; gcc 14.4, 15.3 and 16.2 print `9 9 9 9 9`:

```c
/* gcc 11 to 15 at -O2: prints "9 9 5 9 9"; right is "9 9 9 9 9". */
#include <stdio.h>
#include <stddef.h>
#include <stdbool.h>

typedef struct { unsigned n; } Count;
typedef struct { Count *p; } Id;
typedef struct { int tag; union { Id v; } u; } OptId;                 /* tag 1: v is there */
typedef struct { int kind; bool live; Id a; OptId b, c; Count *d; OptId e; } Scope;
typedef struct { int tag; union { Scope v; } u; } OptScope;

static inline Count *keep(Count *p) { if (p) p->n++; return p; }
static inline Id copy_id(Id s) { Id r = { keep(s.p) }; return r; }
static inline OptId copy_opt_id(OptId s) {
  OptId r;
  if (!s.tag) { r = (OptId){ .tag = 0 }; }
  else { Id v = copy_id(s.u.v); r = (OptId){ .tag = 1, .u = { .v = v } }; }
  return r;
}
static inline Scope copy_scope(Scope s) {
  Id a = copy_id(s.a);
  OptId b = copy_opt_id(s.b);
  OptId c = copy_opt_id(s.c);
  Count *d = keep(s.d);
  OptId e = copy_opt_id(s.e);
  Scope r = { .kind = s.kind, .live = s.live, .a = a, .b = b, .c = c, .d = d, .e = e };
  return r;
}
static inline OptScope copy_opt_scope(OptScope s) {
  OptScope r;
  if (!s.tag) { r = (OptScope){ .tag = 0 }; }
  else { Scope v = copy_scope(s.u.v); r = (OptScope){ .tag = 1, .u = { .v = v } }; }
  return r;
}
__attribute__((noinline)) void f0(OptScope *o, const OptScope *i) { *o = copy_opt_scope(*i); }
__attribute__((noinline)) void f1(OptScope *o, const OptScope *i) { *o = copy_opt_scope(*i); }
__attribute__((noinline)) void f2(OptScope *o, const OptScope *i) { *o = copy_opt_scope(*i); }
__attribute__((noinline)) void f3(OptScope *o, const OptScope *i) { *o = copy_opt_scope(*i); }
__attribute__((noinline)) void g(OptId *o, const OptId *i) { *o = copy_opt_id(*i); }

int main(void) {
  Count h[5] = { {5}, {5}, {5}, {5}, {5} };
  OptScope in = { .tag = 1, .u = { .v = { .kind = 1, .live = true, .a = { &h[0] },
    .b = { .tag = 1, .u = { .v = { &h[1] } } }, .c = { .tag = 1, .u = { .v = { &h[2] } } },
    .d = &h[3], .e = { .tag = 1, .u = { .v = { &h[4] } } } } } };
  OptScope out;
  f0(&out, &in); f1(&out, &in); f2(&out, &in); f3(&out, &in);
  printf("%u %u %u %u %u\n", h[0].n, h[1].n, h[2].n, h[3].n, h[4].n);
  return 0;
}
```

AddressSanitizer and UndefinedBehaviorSanitizer (gcc and clang), MemorySanitizer, TypeSanitizer and valgrind find nothing in it.

## Root cause

A fault of gcc: PR tree-optimization/120358, repaired in 14.4 and 15.2. gcc's points-to analysis splits a struct variable into fields and joins neighbors that hold no plain pointer. For a copy of a part of the variable (`s.c`, an `Option(Id)`) that starts inside such a joined field, it left out the fields behind it. The pointer of the copy then points to nothing, so the store of the increment through it counts as dead, and the pass `dse2` deletes it.

A clone in Yo is such a copy: the payload of an `Option` is passed by value to the clone function of its type, field by field. The next release of the count frees the value too early.

gcc 15 and 16 have another fault in the same analysis (PR 128198).

## Fix

The first lines of every C file that Yo writes switch the analysis off, for a gcc with a known fault (v0.2.97 did so for every gcc):

```c
#if defined(__GNUC__) && !defined(__clang__) && (__GNUC__ < 14 || (__GNUC__ == 14 && __GNUC_MINOR__ < 4) || __GNUC__ == 15 || __GNUC__ == 16)
#pragma GCC optimize ("no-tree-pta")
#endif
```

A pragma and not `-fno-tree-pta`: it needs no question to the compiler, it is in each unit and in the published `yo.c`, and for two programs that gcc breaks (gcc 11 to 16, `-O2` and `-O3`) the assembly is the same with either.

`yo compile`, `yo build` and `yo test` warn once when the C compiler is a gcc with a known fault: before 14.4, and all of 15 and 16.

Tests: the CLI case above, for both emitters, in one file and in units; `tests/internal/gcc-fault.test.yo` for the versions; `tests/internal/unit-declarations.test.yo` for the place of the pragma in a unit.
