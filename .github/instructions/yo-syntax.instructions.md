---
applyTo: "**/*.yo"
description: "Use when writing or editing Yo code: how everything is spelled — braces, calls, operators, functions, closures, parameters and borrows, bindings, match patterns, imports, strings, unsafe/FFI and contracts."
---

# Yo Language Syntax Rules

## Curly braces: `.{ … }` is a record, `{ names }` on a binding side picks fields, every other `{ … }` is a block

`plans/reference/BRACE_BLOCKS.md`.

- **A record value is always `.{ … }`**: `.{ x : 1, y : 2 }`, `.{ x, y }` (puns), `.{ x }`, `.{}` (empty
  record), `.{ &y }`. With an expected struct type it is that type's value
  (`(p : Point) = .{ x : 1, y : 2 }`), as `.Some(x)` is the expected enum's; with none it is an anonymous
  record. Effect records and build options too: `io.await(fut, .{ io, raise })`,
  `build.executable(.{ name : "n", root : "r" })`.
- **A bare `{ … }` in expression position is a block**: `{ e }` yields `e`, `{ s; e }` yields `e`, `{ s; }`
  and `{}` yield unit. A `,` or `label : value` directly inside a bare expression brace is E0007 (its
  `yo fix` repair inserts the dot).
- **Binder positions keep bare braces** (a field list, no dot): `{ a } := s`, `{ a : alias } = s`,
  `{ String } :: import("std/string")`, `{ ... } :: import("m")`, `match(p, { x, y } => …)`, `.V({ x })` /
  `.V({})` in a pattern, the closure capture list `{ y }(p) => …`, `{}() => …`. A dot there is E0007 (the
  repair deletes it).
- `(a, b)` is the only tuple spelling (`.{ 1, 2 }` is E0007 naming it); `Point(x : 1, y : 2)` is a named
  struct's constructor.
- No record spread: a `...` in a record value or a constructor call is E0012. To change some fields, move
  the value and assign them, `mut(q) := base; q.x = i32(1);` (the block `{ mut(q) := base; q.x = i32(1); q }`
  where an expression goes); a constant default is a field default, `(port : i32) ?= i32(8080)`.
- Record fields use spaces around `:`, and an infix field value is grouped: `.{ x : (1 + 2), y : 3 }`.
- Diagnostics print a record as `_(x : …, y : …)` (the parser's internal form).

```yo ignore
r := .{ x : i32(1), y : i32(2) }; // a record
v := { x };                        // a block yielding x
{ x, y } := r;                     // a field list (binder)
noop :: (fn() -> unit)({});        // the empty block is unit
io.async((io : Io) => { cond(done => .Ok(()), true => .Err(e)) }) // a block yielding the cond
```

## Calls: always immediate parentheses

- `func(a, b)`; never `func (a, b)` (space) or `func a, b` (paren-less, E0008).
- Keywords and control flow too: `cond(...)`, `match(...)`, `return(value)`, `return()`. `ctl` and `unwind`
  do not exist (ordinary unbound names, E0401). `return expr` is invalid; inside a `cond`/`match` arm use a block:
  `.None => { return(x); }`. When the whole body is one `match`/`cond`, use the expression body form and
  skip `return`.
- Write `cond(condition => result, true => default)`.
- **No macros**: `quote`, `unquote`, `unquote_splicing`, `gensym`, `Expr`, `ExprList`, `comptime_eval`,
  `derive_rule` and `DeriveContext` are ordinary unbound names (E0401; the hint says Yo has no macros,
  and for `derive_rule` to write the `impl`). A `quote(...)` parameter (also spelled `:(x)`), a variadic
  `...(quote(name))` and an `unquote(...)` or `quote(...)` result, labeled or not, are E0011 in every
  function signature (`macro_signature_error`, `src/evaluator/types/function.yo`). `#` is a lex error.
- `impl(...)` at top level is a statement and needs its trailing `;`, as every statement followed by another
  does. A missing one is E0008 at the end of the statement, "missing `;`", which `yo fix` inserts; where the
  next line begins with `{`, or with a `(` that is not assigned to, the message names the `;` and you edit.

### `if` is sugar for `cond`

`if(...)` is rewritten to `cond(...)` at parse time (`desugar_if_calls`, `src/expr.yo`); an `if` the
desugar cannot rewrite (odd arity, mismatched labels, a built AST) is an error.

```yo ignore
if(condition, then_body)        // → cond(condition => then_body, true => ())
if(condition, then_body, else)  // → cond(condition => then_body, true => else)
```

Use `if` for two-branch conditionals and comptime early-return guards; `cond` for more branches or large
ones.

```yo
if(arch == Arch.Wasm32, {
  printf("  skipped on wasm32\n");
  return();
});
```

## Operators

### No operator precedence

`plans/reference/OPERATOR_SET_AND_PRECEDENCE.md`.

1. **A chain of ONE operator left-associates at any length**: `a + b + c` is `(a + b) + c`,
   `a - b - c - d` is `(((a - b) - c) - d)`, `(A | B | C | D)` needs nothing.
2. **Adjacent DIFFERENT operators need parentheses**, else a parse error ("Adjacent different operators
   need parentheses to clarify grouping"): `(a + b) * c`, `((value <= 0x10FFFF) && ((value < 0xD800) || (value > 0xDFFF)))`.

Layout never affects grouping (no newline-based associativity).

Yo has no compound assignment: `x += 1`, `flags |= m`, `bits <<= 1` (and `-`, `*`, `/`, `%`, `&`, `^`, `>>`)
are E0010, written `x = (x + 1)`; `yo fix` rewrites the one-line form.

`:`, `:=`, `=`, `::` and `->` are ordinary operators, so a different operator beside them needs a group:
`x := a + b;` is E0003 — write `x := (a + b);`, `ok := (p && q);`, `end : (j + usize(1))`.

```yo ignore
next : (fn(self : &mut Self) -> Option(Self.Item)) // `:` vs `->`: wrap the fn type
FuncType :: (fn() -> void)                         // `::` vs `->`
(err1 : AnyError) = dyn(Box.new(ErrA(`error A`))); // `:` vs `=`: wrap the typed binding
is_neg := ((a == "-") && (b == 1));                // `:=` vs `&&`
```

### Prefix operators bind exactly ONE postfix expression

`plans/reference/PREFIX_OPERATOR_OPERAND_RULE.md` Rule 1. A bare prefix operator (`-` `!` `~` `&` `*` `?`)
binds one postfix expression — the primary plus its dot-chains and calls — and nothing more. A
no-whitespace `(` after the operator is the call form (`-(x)`, `!(ready)`). Prefer the bare form.

```yo ignore
x := -1;
assert(!d.is_empty(), "bare prefix binds the whole call chain");
show(&x);       // lends x to a `&T` parameter
t :: ?*u8;      // = ?(*(u8)) — Option of raw pointer
y := 3 - -3;    // infix minus, then prefix minus
-(1 + 2)        // an INFIX operand needs parens; -1 + 2 is (-1) + 2
!x && y         // (NOT x) AND y
!(x && y)       // NOT (x AND y)
call(&x, y)     // lends x, passes y (same as call(&(x), y))
```

- `&x` is only a borrow marker (decision 33); a raw pointer is `addr_of(x)`.
- **`*T(x)` is not a pointer cast**: `*void(p)` parses as `*(void(p))` and is rejected
  (`src/evaluator/calls/pointer.yo`). Write `(*void)(buf)`; `yo fmt` rewrites any prefix call in callee
  position to this form (`*(u8)(s)` → `(*u8)(s)`, `*(*(u8))(p)` → `(**u8)(p)`, `-(x)(y)` → `(-x)(y)`;
  `plans/reference/FMT_CALLEE_PREFIX_CANONICALIZATION.md`). In type position `**i32` is pointer-to-pointer
  and `?*u8` the optional pointer.
- Tight forms stay tight: `?T`, `?*T`, `T <: !Runtime` (never `? T` / `! Runtime`); fmt keeps `- -1`
  spaced and never tightens a pair that would re-lex as one token (`& &x`).
- Pointer dereference is `ptr.*`.

### The operator token set is closed

A run of operator characters is split greedily against the fixed table in `src/lexer.yo`
(`_is_two_char_operator` / `_is_one_char_operator`); an unknown run is a lex error, and `**x` lexes as
`*`,`*`,`x`. Reserved operators (`= := :: : => -> <: ?= && ||`, ranges) can never be bound or overloaded
(`is_reserved_operator_name`, `src/token.yo`). A new operator is a deliberate lexer-table edit.

### Paren hygiene: what `yo fmt` elides and keeps

`yo fmt` elides provably redundant parens and keeps every load-bearing group (a re-parse AST-equality gate
guards it; `plans/archive/FMT_PAREN_ELISION.md`). Write the bare forms directly.

- **Elided:** prefix calls (`-x`, `!flag`, `?*T`, `**T`, `-p.a`, `-f(x)`); atom-like operands
  (`x + y`, `y := -x`); left same-operator chains (`a + b + c`); a whole call argument (`f(a + b)`,
  `if(x == y, { ... })`, `assert(a == b, "m")`); lambda parameters (`err -> { ... }`).
- **Kept:** an operator's infix RHS (`y := (1 + 2)`, `true => (x / y)`, `.{ x : (1 + 2), y : 3 }`);
  mixed-operator groups (`(a + b) * c`); right operands (`3 + (4 - 5)` and `3 + (4 + 5)`); prefix calls
  with infix arguments (`-(1 + 2)`); the operand call of an operator with no bare prefix form
  (`...(entries)`); multi-argument operator calls (`-(a, b)`) and operator atoms (`(!)`).
- Single-line collection and tuple literals stay compact inside a multiline call: `[1, 2, 3]`, `(1, 2, 3)`.

## Reserved and discard names

- **Builtin-first names cannot be bound** (maintainer, 2026-11-27; `issues/fixed/builtin-name-shadows-user-definition.md`).
  Every binder a person wrote (`::`, `:=`, `(x : T) =`, a parameter or closure parameter, a capture entry, a
  labeled return, a pattern or destructuring binding, an import rename) named by a reserved word is E0407 with
  the help "`` `law` is a builtin; rename the binding (e.g. `law_`) ``" (`reject_reserved_binder`,
  `src/evaluator/memory-safety.yo`; a std module's own top-level definitions are exempt, keyed on the resolved std root: `reject_reserved_definition`). The set is read from the compiler, not
  listed: `builtin_call_head_names` (`src/expr.yo`: every identifier-spelled head of `_evaluate_expression`'s
  dispatch except `assert`/`exists`/`_`, plus `if` `for` `return` `break` `continue` `clone`;
  `tests/internal/reserved-names.test.yo` fails when a dispatch arm is missing), the builtin type names
  identifier resolution answers first (`builtin_type_keyword` minus `is_env_first_c_type_name`,
  `src/types/creators.yo`) and `mut`. The C interop type names (`int`, `short`, `char`, …) stay bindable: a local shadows
  the type. The repair renames the binder and every use its syntactic scope gives it (`scoped_atoms_of`,
  `src/expr.yo`) to `name_`, one `Repair` with `also_at` spans; there is none when a use heads a call, is a
  brace pun, the binder is an exported top-level name or a type name, or `name_` is taken.
  Names that collide in practice: `old` (a contract builtin), `gen` and `yield` (generator blocks).
- **`__yo_` is the compiler's namespace** (VERDICTS-72): outside the std tree, E0407 rejects every binder a person
  wrote with a name that starts with `__yo_`, and `unsafe(...)` does not unlock it (`src/`,
  `tests/` and fetched dependencies are user code). That is an `extern(...)` or `c_include(...)` member of either
  ABI (`reject_reserved_ffi_member`), and every other binder: `::`, `:=`, a typed `(x : T) =`, a parameter
  (closure parameters included), a pattern or destructuring binding, an import rename
  (`reject_reserved_binder`, `src/evaluator/memory-safety.yo`). A binder is judged by `TokenData.written`, the
  lexer's mark on an identifier it made from source text: the compiler mints `__yo_tpl_N`, `__yo_self`,
  `__yo_pat_s` and `__yo_contract_ret_K` into user modules under the user's path, and a minted token is never
  rejected (no list of minted names). A program the compiler synthesizes and lexes itself is
  exempt (`auto-generated://`); so is the `main` `yo test` appends to a test file it compiles with
  `--test-harness` (`__yo_test_env`, `__yo_test_idx`, `__yo_test_io`). Uses are legal: calling a builtin by name without
  declaring it, or `externs.__yo_file_open(…)` through a module value; destructuring such a name into a
  binding is not (`{ __yo_x } :: externs`). errno is `std/libc/errno`'s `last_errno()`, the I/O backend teardown
  `std/sys/process`'s `reset_io_backend()`; a white-box runtime test lives beside its std module.
- `size_of`, `align_of`, `type_of`, `type_id` are the only spellings (there is no `sizeof`).
- Positional words (`fn`, `generic`, `where`, `comptime`, `using`, `thread_local`, `export`, …), `sink`,
  `panic`, `assert`, `exists`, `imm` and `type` are ordinary identifiers. `Origin` is a reserved type name like `Type`.
- `___` (discard) cannot be bound twice in one scope (no shadowing). Prefer the bare call `foo();` when
  the result is unused. Keep a discard binding only where it is load-bearing: drop/borrow fixtures that
  count handles (`Rc.strong_count(&h)`) or test the discard's scope-end drop, and compile-error fixtures whose diagnostic
  fires only on the value-evaluation path a binding forces.

## Functions

- `(fn(param1 : Type1, param2 : Type2) -> ReturnType)({ body; return(expr); })` — a normal call: no space
  before `({`, never `(fn(...) -> T) { body }`.
- A function-type alias needs the group: `Callback :: (fn(x : i32) -> i32);`.
- Methods in `impl`: `name : (fn(self : Self) -> ReturnType)({ body })`.
- Use `Self` in method signatures and in `struct(...)`/`enum(...)` definitions: a type's own name is not
  available inside its definition (`Rc(Node)` inside `Node :: enum(...)` fails). In a generic type
  constructor `Self` is the current instantiation (`Tree(T)` inside `Tree`); `recur(i32)` there names a
  DIFFERENT instantiation.
- `struct(...)` is the record/effect-record type; `module(...)`, `Module` and `SelfModule` are gone (an
  imported file is a namespace struct; reflect it as `TypeInfo.Struct(...)`; compile-time type parameters
  and results are `Type`).
- **Recursion:** a free function may call itself (and other functions) by name, async ones included
  (`tests/async/fusion.test.yo`). `recur(args)` calls the NEAREST enclosing `fn` with matching argument
  types — inside `io.async((io : Io) => ...)` that is the async lambda, not the outer function. For a
  method, pass the receiver explicitly: `recur(self.left())`.
- **Struct construction takes named fields**: `Point(x : i32(1), y : i32(2))`; positional
  `Point(i32(1), i32(2))` is not supported. Enum variant construction is positional: `.Some(i32(42))`.

```yo
Tree :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    Leaf(value : T),
    Node(left : Rc(Self), right : Rc(Self)) // NOT Rc(Tree(T))
  )
);
```

### Default parameter values (`?=`)

- A `?=` default must be a compile-time-known VALUE: `i32(18)` and a payload-free variant (`.None`, even
  of `Option(Allocator)`) qualify; `Allocator.global()` (a global's address) and `seven()` (a call) do
  not — a runtime-call default is E1105. For a runtime default use `(p : Option(T)) ?= .None` and branch
  in the body; callers pass `.Some(x)` (no implicit `T` → `Option(T)` wrap: E0601).
- Names in a default resolve where the function is defined, not in the caller's module.
- A struct FIELD default follows the same rule: `(root_decl : String) ?= String.new()` is rejected, so a
  `String` or collection field is spelled at every construction site.
- The one per-call default: `(loc : SourceLocation) ?= caller_location()` receives the site of each direct
  call that omits it (a method call's site is its method name). A wrapper forwards `loc`; a call through a
  function value passes it. `caller_location()` anywhere else, or on a `comptime` parameter, is E1108;
  `source_location()` is the site where it is written. `file` is relative to the package root (`std/...`).
  In a `*.test.yo` run by `yo test` both name the test file and its source line (`yo test` compiles
  the file itself, `--test-harness`).

### Return-slot modifiers: `comptime` goes on the label; a borrow result is a projection

| Form                                                              | Verdict                                                                                            |
| ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `-> comptime(T)` (unlabeled), `-> (comptime(name) : T)` (labeled) | valid                                                                                              |
| `-> &T`, `-> &mut T`, `-> (name : &mut T)`                        | a projection (decision 24): the body yields `&place` / `&mut place` rooted at a borrow parameter   |
| `-> (name : comptime(T))`                                         | rejected — the modifier goes on the label                                                          |

Enforced in `src/evaluator/types/function.yo`; `tests/ref-return-ban.test.yo`. Projections: see
"Borrows" below.

## Return value rules

- The last expression of a block `{ ...; e }` (no `;`) is its value; `{ e }` yields `e`; `{ expr; }` is
  `unit`.
- **`()` is the unit VALUE; `unit` is the TYPE.** Never write `unit;` (it evaluates the type as a comptime
  value). To yield unit, end with `()` or omit the tail. An empty arm is `()` or `{}`; `.{}` is the empty
  RECORD.

## Enums

Variants are defined WITHOUT the `.`; the `.` is for construction and patterns.

```yo
Color :: enum(Red, Green, Blue); // NOT enum(.Red, .Green, .Blue)
Option :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(None, Some(value : T))
);

(c : Color) = .Red;
(x : Option(i32)) = .Some(i32(42));
match(
  c,
  .Red => println(`red`),
  .Green => println(`green`),
  .Blue => println(`blue`)
);
```

- "Failed to infer enum variant type" from a `match`/`cond` arm: qualify the variant (`TypeValue.Unit`).
- In large enum matches, do not bind a pattern variable with the same name as a variant field (prefer
  `struct_field_types` over `field_types`): some codegen paths emit invalid C for that shadowing shape.

### GADT variants

`-> recur(Type1, ...)` after the fields fixes the constructed type; with a discriminant, group the variant:

```yo
Value :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    IntVal(i : i32) -> recur(i32), // constructs Value(i32)
    BoolVal(b : bool) -> recur(bool),
    MGeneric(v : T) // no annotation = unconstrained
  )
);

Tagged :: (fn(comptime(T) : Type) -> comptime(Type))(
  enum(
    (TagInt(i : i32) -> recur(i32)) = 10,
    (TagBool(b : bool) -> recur(bool)) = 20
  )
);
```

## Bindings and mutability

- **Every binding is immutable unless declared `mut(name)`** (decision 47; Rust's `let mut` / `static mut`):
  `mut(x) := v`, `(mut(x) : T) = v`, `(mut(x) : T);`, `mut(x) :: v`, `comptime(mut(x)) := v`,
  `.Some(mut(v))` / `(mut(w) := p)` in a pattern, `{ a, mut(b) }` / `{ x : mut(b) }` / `(mut(a), b)` in a
  destructuring. A write to an unmarked binding is E0917: reassignment (the first assignment of a
  `(x : T);` declared without a value initializes it, per branch), a field or `Array` element write of its
  own storage, `&mut x` (argument, receiver, `y := &mut x`, `match(&mut x, …)`, capture). `(a, b) := expr`
  binds immutable names too: write `(mut(a), b) := expr` to reassign `a`.
- Writes through a door (`r.with_mut(...)` on a `RefCell`) need no marker; reassigning the binding does.
  `String` is a value, so `s.push_str(..)` needs `mut(s)`. A borrow (`x : &mut T`, `y := &mut p`, a `&mut`
  match binding) is written THROUGH, not written; re-pointing a local borrow (`cur = &mut n.next`) is not
  checked by this rule.
- Parameters (and closure parameters, capture entries, `for` element bindings) take no marker: writing one
  is E0917 naming a rebind `mut(p_m) := p;` (no shadowing, so a new name); reassigning one is E0902;
  `mut(x) : T` as a parameter is E0009.
- A malformed marker (`mut(x.f)`) is rejected; a run-time write of a `mut(x) ::` binding is still E0918.
- The marker is recorded by the name's token (`register_mut_binding` / `is_mut_binding`, `src/expr.yo`;
  checks `binding_require_mut` / `place_require_mut`, `src/evaluator/utils.yo`). The rule for bindings
  below module level is not enforced in `src/`, `scripts/`, the root `build.yo`, fetched dependencies and
  compiler-synthesized code, `auto-generated://` (`is_global_mut_rule_exempt`,
  `src/evaluator/memory-safety.yo`). `yo fix <path>` wraps
  one written binding per pass; `YO_AUDIT_MUT_BINDINGS=1` prints every write without rejecting.
- **Module-level runtime bindings:** `mut(G) := v`, `(mut(G) : T) = v`, `thread_local(mut(x)) := v`,
  `(thread_local(mut(x)) : T) = v`. A write to an unmarked global is E0917 (reassignment, a field/element
  write, `&mut G` / `&mut G.f`, a `&mut self` method). Door globals (`RefCell`, `std/sync`) are written
  through without the marker. Lending a `mut(...)` global or a place under it to a call (`f(&G)`,
  `G.get()`, `G == x`, `` `${G}` ``, `for(&G, …)`, `for(&mut G, …)`) is E0916: copy it out
  (`v := G; f(&v)`) and write it back after a `&mut` call. An unmarked global is lent freely except two
  handle conflicts: `&G(i)` when a `&mut self` method is called on `G` anywhere, and `&H.f` when `H.f` is
  written anywhere (lend `&H` and read the field in the callee). A place rooted in a `mut(G)` /
  `thread_local(mut(x))` binding lent to a borrowing future is E0909. `YO_AUDIT_GLOBAL_LEND=1` prints the
  sites without rejecting.
- A collection global the program writes is an unmarked `RefCell(T)` global:
  `(G : RefCell(ArrayList(i32))) = RefCell(ArrayList(i32)).new(ArrayList(i32).new());`, written with
  `G.with_mut(xs => xs.push(x))`, read with `G.with(xs => xs.len())`. Evaluate an argument that reaches `G`
  before the access: any access inside a `with_mut` body of the same cell, and a `with_mut` inside its
  `with` body, panics.
- **Runtime code cannot assign a `::` binding** (E0918): a runtime function, closure or test body writing a
  module-level `::` (`G = v`, `G.x = v`), an enclosing function's `::`, or a runtime value into its own `::`
  local. Every use of the constant was folded. Compile-time writes stay legal (module level,
  `-> comptime(...)` / `-> Type` bodies, CTFE, a `while(comptime(...))` counter, a body's
  `mut(a) :: 1; a = 2;`); an unmarked `a :: 1` is not reassignable (E0917). In a branch, an operand after
  `&&`/`||` or a loop that a run-time value decides about, only a binding declared in it is written
  (`EvalContext.run_time_region`), and a binding that the ways out of an unrolled loop leave with different
  values cannot be read until it is assigned again.
- **A compile-time function body declares compile-time locals** (E1104): in a fn returning `-> comptime(T)`,
  `-> Type`, … write `x :: v`, `(comptime(x) : T) = v`, `comptime(x) := v` or `comptime(x) : T`,
  never `x := v`, `(x : T) = v`, `x : T` or `y := &mut x`. A runtime fn literal nested inside (a method of
  the returned struct, a closure) and a runtime fn evaluated by `comptime_fn(f)` keep runtime locals.
  `yo fix` applies the rewrite.
- **Module level `::` vs `:=`:** `::` needs a compile-time value. A backtick literal is a runtime `String`,
  so ``NAME :: `…` `` is rejected ("Expected compile-time value"): use a `"..."` `str` constant, or put a big
  backtick blob inside the function that consumes it (precedent: `std/encoding/html-entities.yo`; a
  module-level `:=` global runs at module init and gets an unmangled C name). Conversely a comptime-known
  value bound with `:=` at module level is rejected ("Expected "::" instead of ":=""): untyped
  `arr := [1, 2, 3];` is `Array(comptime_int, N)`, so write `arr :: [1, 2, 3];` or type the elements
  (`arr := [i32(1), i32(2)];`). `Array(T, n).fill(v)` is a runtime value: bind it with `:=`. The same
  rejection covers the DESTRUCTURING form at every scope: `{ AF_UNIX } := import("std/sys/socket");` takes
  the same error (the right-hand side is a compile-time module value; a `{ x, y } := runtime_record` is
  unaffected).
- **A tuple TYPE is `Tuple(A, B)`** (`(fn(x : i32) -> Tuple(String, usize))`); `(A, B)` in type position is
  a tuple value holding types ("Cannot store a type value in tuple"). Tuple values are `(a, b)`.

## Parameters and call-site markers

`plans/reference/VALUES_AND_OWNERSHIP.md` decisions 30, 33, 42.

| Spelling | Means | Notes |
| --- | --- | --- |
| `x : T` | by value: a `Copy` argument is copied, anything else MOVED (the caller's binding ends; a later use is E0901) | the callee owns it (may write, store, return it; drops it otherwise). Copy explicitly with `x.clone()` / `Rc.clone(h)` |
| `x : &T`, `self : &Self` | read-only borrow | writing it is E0908 |
| `x : &mut T`, `self : &mut Self` | exclusive borrow | |
| `comptime(x) : &T`, `comptime(x) : &mut T` | compile-time borrow | the binding time wraps the name, the mode prefixes the type; erased at run time |
| `f(&x)` | lends `x` to a `&T` param, a generic one included, and to a by-value param whose type is a reference: a `&X` field, a binder the call solved to `&X`, or a binder nothing solved yet, which the lend makes `&X` (`id(&x)` is `T := &X`, VERDICTS-90) | to a by-value param of a value type (a binder another argument made `X` included): E0914 naming `x` / `x.clone()`; a temporary (`&mk()`) at a reference slot: E0914; to `*(T)`: naming `addr_of(x)`; to `&mut T`: naming `&mut x` |
| `f(&mut x)`, `f(&mut s.items)` | lends the place to a `&mut T` param | `&mut` is one prefix token; to any other param it is an error |
| `f(x)`, `x` a named place, param `&T`/`&mut T` | E0914 naming `&x` / `&mut x` | required for every type, `Copy` too. Exempt: receivers, temporaries/literals/closures, operator operands, a reference binding passed whole (`f(r)`), `::` constants and function names, ghost code |
| `addr_of(x)` | raw-pointer address-of → `*(T)` | inside `unsafe(...)` (see "unsafe") |
| `imm(x)`, `mut(x)`, `inout(x)`, `own(x)`, `sink(x)` as a parameter mode | deleted | E0009 naming `x : &T` / `x : &mut T` / `x : T`; `yo fix <path> --sink` rewrites `sink(x) : T` |

- **The mode is part of the function type for every type**: `fn(x : &i32)` and `fn(x : i32)` differ; an impl
  writes exactly the trait's modes. `Eq`/`Ord` (and `ComptimeEq`/`ComptimeOrd`) take `lhs : &Self, rhs : &Rhs`;
  arithmetic, bitwise and unary traits (and their `Comptime*` twins) take `lhs : Self, rhs : Rhs` /
  `self : Self` by value (decision 34). A by-value `self` has no vtable slot, so `Dyn(LogicalNot)` is E0614.
  Types print `x : T` / `x : &T` / `x : &mut T`.
- A NAMED function value (or a written `(fn(y : i32) -> i32)(…)` literal) fits a function-typed slot only
  with the slot's modes, wherever it goes (E0601 "a parameter's mode is part of the function type"):
  a callback for `f : (fn(e : &E) -> T)` is `(fn(raise : &Raise) -> i32)`; a `Refine(T, p)` predicate is
  `logic((fn(x : &i32) -> bool)(…))`. A lambda `(lhs, rhs) => …` takes its modes from the expected
  type; an annotated one spells them (`(v : &mut i32) => …`).
- `fn` and `Fn` parameters always need labels: `Fn(s : &String) -> usize`, never `Fn(&String)`.
- `&mut` cannot combine with `generic`/`using` parameters (erased at run time).
- Capability records (`io : Io`, a record of function values) and `Copy` scalars are passed by value, never `&`.
- The storing std APIs take their value by value (`push(value : T)`, `insert(key : K, value : V)`, `send`,
  `Mutex.new`).
- A value moved in SOME arms of a `cond`/`match` is dropped at the end of the others (E0907 only for loop
  exits, or when a `match` pattern in the branch binds the same name). An assignment drops an explicit-copy
  old value right after the store (`previous := (x = y)` keeps it; E0923 when the type can hold a reference,
  where `replace(&mut x, y)` keeps it).
- Compiler-generated source (backtick templates) must spell `self : &Self` where it borrows.

**Choosing a parameter shape:**

| Value | Shape |
| --- | --- |
| read-only struct/enum/primitive | `name : T` (consider `&T` for a large struct) |
| caller's value the callee writes | `name : &mut T` |
| a std collection (`ArrayList`, `HashMap`, `HashSet`, `Deque`, `BTreeMap`, `BTreeSet`, `PriorityQueue`, `OrderedMap`, `HeaderMap`, `StringBuilder`) the callee writes | `name : &mut T` (collections are uniquely owned values; their mutators take `self : &mut Self`) |
| shared `Rc(S)` / `Rc(RefCell(S))` the callee only uses | `name : &Rc(S)`; a callee that keeps the handle takes it by value and the caller passes `Rc.clone(h)` or moves it |
| receiver a method writes / only reads | `self : &mut Self` / `self : &Self` |
| raw FFI pointer | `name : *(T)` (a call passing one is written inside `unsafe(...)`) |

- Never a raw pointer where a borrow will do: `ctx : &mut EvalContext`, not `ctx : *(EvalContext)`; pass
  `&obj` / `&mut obj`, never `addr_of(obj)`.
- Trait declarations follow the dominant impl: a method that writes its receiver (`Hasher.write*`,
  `Iterator.next`, `Index`/`IndexMut`, `ComptimeIndex`, `log.Sink.write_line`) takes `self : &mut Self`; one
  that only reads it takes `self : &Self`, as in Rust: `Clone.clone`, `Display.fmt`, `Hash.hash`,
  `Hasher.finish`, `Debug.debug_fmt`, `ToJson.to_json`, `Error.source`, `Read`,
  `Write`, `BufRead`.
- A `&mut` argument and a `self : &mut Self` receiver need a place that may be written, whatever the callee does
  with it (E0908 behind a `&`, E0919 in an `Rc` or `Arc` payload, E0917 in a binding without `mut`). A method that
  only reads takes `self : &Self`.

### Two-phase argument rules (decision 28, E0910)

- A later argument may not move, assign to, or lend `&mut` a place an earlier argument lends:
  `f(&mut a, eat(a))`, `f(&a, { k := eat(a); k })`, `a.peek(eat(a))`, `a == make(eat(a))`,
  `peek(&p.s, { p = q; k })`, `peek(&p.s, reset(&mut p))` are errors. A read or `&` relend later is fine
  (`xs.push(xs.len())`), as is a write to a disjoint field. Move a copy (`eat(a.clone())`) or compute the
  later argument first (`k := reset(&mut p); peek(&p.s, k)`).
- The spelling of the later lend does not matter: with `x : &mut P`, a bare `count(x)`, `.Some(x)`, `H(x)(r : x)`
  or a block's `y := &mut x.xs` lends `x` as `count(&mut x.*)` does, so `f(x, count(x))` and
  `x.xs.push(count(x))` are E0910 whatever `count` returns. A helper `(fn(x : &mut P) -> &mut T)` lends all of `x`
  (its signature names no field); write a disjoint `&mut x.ys` in place.
- Two lends of one call may not overlap when one is `&mut` and both are rooted at the same value local
  (either order): `s.push_str(s.as_str())`, `f(&mut p, &p.name)`, `f(&mut p.name, &p)` — copy one side first
  (`t := s.clone(); s.push_str(t.as_str())`). Two `&` lends and disjoint fields pass; an `Rc` root is not a value
  root. The loan-facts pass judges it (`src/evaluator/loans/`).

### `&mut` parameters

```yo
swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({
  tmp := a.*;
  a.* = b.*;
  b.* = tmp;
});

main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(y) := i32(2);
  swap(&mut x, &mut y); // the call site lends each place with `&mut`
  assert(x == i32(2), "swapped");
});
```

- Inside the callee the parameter is a reference binding: the whole value is `a.*` (read and write);
  receivers, fields and indexing stay bare (`a.f`, `a.m()`, `a(i)`). See "Reference bindings".
- Pass a reference binding on to another reference parameter bare: `inner(x)`, or `inner(&mut x.*)`.
  `inner(&mut x)` lends the reference itself (`&mut &mut T`) and is E0601.
- `comptime(name) : &mut T` mutates a compile-time binding (the prelude's `ComptimeIndex` uses it); zero
  codegen impact.

## Borrows

### Reference bindings: `.*` is the deref (E0926)

`.*` on a reference binding (`v : &T` / `&mut T` parameter, `y := &x`, a `for(&xs, x => …)` element, a
`match(&x, …)` binding, a reference field `v.f`) is the reference's own deref:

- A whole-value read or write of the referent is `v.*` / `v.* = e`. The bare name in a by-value position
  (an operand, a by-value argument, an initializer, a return, `v = e`) is E0926.
- Bare stays legal for: receivers (`v.f`, `v.m()`, `v(i)`), `f(v)` into a reference parameter, the
  re-point `v = &place`, and a `match(v, …)` scrutinee (it matches through the reference; bindings borrow
  the payload). `match(&v, …)` on a reference is E0926.
- Through a reference to a `Box`/`Rc`/pointer the payload is `v.*.*`. Reading a reference field is
  `v.at.*`; `v.at = &place` (or a reference binding) re-points it, checked as the whole-holder store
  `v = H(at : &place, …)` is, and `v.at = value` is E0926. `&v.at` / `&mut v.at` lends the field itself
  (a `&&T` / `&mut &T`), as `&r` does on a reference binding; `&v.at.*` lends the place it refers to. The
  same holds for every place of reference type (`&p.*` with `p : *(&T)`, a tuple element), so a generic
  `&T` / `Option(&T)` result at `T := &U` is a `&&U` (2026-12-09).
- A call that returns `&T`, bare in a tuple, array or record literal with no declared type (`(at(&n), 1)`), or
  bare for a by-value type parameter nothing has fixed (`Box.new(at(&n))`), is E0926. Write `at(&n).*` or `at(&s).clone()` for the copy; bind it first or declare the literal's type for the
  reference. `xs(i)` is the element, not a reference, and needs nothing.
- An `io.async` capture of a reference parameter borrows it whole as `{ p : &p.* }` (`{ &p }` is E0926); a
  by-value capture entry `{ r }` of a reference binding copies the reference (`{ r : r.* }` copies the
  referent).
- An assignment's operator RHS stays grouped: `r.* = (a + b)`.

### Local borrows (decision 18)

- `y := &mut x;` names x's slot (`y.* = v` writes x; `c := y.*` copies); `y := &x;` (or `(y : &T) = &x;`) is
  read-only — writing through it, passing it to `&mut`, a writing method or `z := &mut y.f` is E0908.
- **Live until LAST USE, and it freezes its place** (E0911): under `&` no write/move of the place, a place
  inside it or one containing it; under `&mut` no access except through the borrow. Sibling fields are free
  (`a := &mut p.x; b := &mut p.y;`); below an `Rc`/`Arc` the CELL is the unit; liveness follows the paths, not
  the text (a use in one arm freezes nothing in another), and a whole assignment ends the borrows the binding
  held (`r = &b`, `h = .Some(&b)`); a loop that uses the borrow before assigning it again keeps it live for the
  whole loop; a borrow of a borrow keeps its source live; a borrow of a `mut` module-level place may not be live
  across a call or an `await`, nor be handed to one (argument, receiver, holder, capture); one through a local
  `Rc` or `Arc` handle may.
- **Accepted places:** a whole variable, a field path rooted at a value struct, a field path through an
  `Rc`/`Arc` handle (`h.n`; the innermost object is pinned for the binding's scope). **Rejected:** element
  places (`xs(i)`, `p.*` — iterate with `for(&coll, …)` or read in place with `match(&xs(i), …)`), rvalues,
  `Type.member`, compile-time roots, `::`, module-level declarations, and moving the root while the borrow
  lives.
- **Re-point** with `cur = &mut place` / `cur = &place` (decision 25): the place is a field of `cur`'s
  target, a field of a binding of a bare `match` over `cur`
  (`match(cur, .Some(n) => { cur = &mut n.next; }, .None => ())`; a unique `Box` on the way is a free step,
  so the mutable list is `Option(Box(Node))`; an `Rc` list walks only with `&`, E0919), or a place of another
  variable (`cur = &mut other.f`, a new loan: `mut(other)` for `&mut`; `cur` used after `other`'s scope is
  E0911). A call that takes `cur` steps it too: `cur = step(cur)`. Rejected: an index, a `.*` step, a binding of a
  by-value `match(cur.*, …)`. `n` is frozen after `cur = &mut n.next` while `cur` is used later; a borrow made
  through the old target stays valid after `cur = &mut other`.
- **A local borrow never crosses the function boundary** (E0912): `return(y)`, `return(y.f)`, or a body
  result that is the borrow. Copy out (`v := y.*; v`); `y.len()`, `xs(i)` and operations produce values and
  are fine.
- Inside an `io.async` body a borrow works across awaits (reference, pin and root live in task slots).
- A `&mut` ARGUMENT is a simple place: a variable or `var.field` rooted at a local/param; bind
  intermediate handles to a local first.

### Projections (`-> &T` / `-> &mut T`, decision 24)

- The body yields a place written with the result's sigil (`&self.a`, `&mut self.rows(i)`; every
  `cond`/`match` arm and `return(...)` likewise), a reference binding (`x` for `x : &T`; `&x.*` stays
  legal) or a call of another projection (`r.get()`, the reference it returns, lent on as `&r.get()` is;
  P8b), rooted at one of the projection's borrow parameters (a `&mut` result needs a `&mut` parameter). A
  field read is not a bare leaf: `&h.r.*`. Its `&T` parameters are passed
  by pointer.
- Reached through the subscript (`x(i)`: `Index.index` reads, `IndexMut.index_mut` writes) or a direct
  call by name (`t.index(i)`, `Trio.index(&t, i)`, `first(&t)`; not through a function value).
- A direct call's result is the PLACE: an operand (`t.index(i) + 1`), a receiver
  (`n.name_mut(0).push_str("!")`), a bare argument to a reference parameter (`f(t.index(i))`), a local
  borrow (`r := t.index(i)`, freezing the borrowed arguments until its last use, E0911; `(v : T) = t.index(i)`
  copies), and for `&mut` the left of `=` (`t.index_mut(i) = v`). A `&` projection's place is read-only
  (E0908). A projection call whose borrowed argument is a temporary cannot be bound. A projection may yield
  another's result (`&g.index(i).a`) rooted at its own parameters (`docs/en-US/TRAITS.md`).

### Origins (decision 43)

- A parameter may spell its reference's origin: `x : &(T, p)` / `x : &mut(T, p)` with `generic(p : Origin)`
  (a union is `&(T, (p, q))`). Same function type and C as `x : &T`; an origin binder does not make the
  function generic. A non-origin second argument (a type, an undeclared name, another parameter) is an uncoded error
  (a reference to a tuple is `&Tuple(A, B)`).
- A projection's result may spell its origin: `-> &(T, p)`, `-> &(T, xs)` (the reference parameter `xs`), a
  union `-> &(T, (p, xs))`; a by-value parameter there is E0912. A call freezes only the arguments the
  result origin names (elided = every reference parameter; an E0911 conflict on an elided call names the
  `-> &(T, keep)` spelling). A body yielding a place from a parameter the origin does not name is E0923
  (from a local or by-value parameter E0912); an impl's result origin must lie within its trait method's
  (E0923); a `Dyn` call uses the trait's origin. A reference-returning method with a callback slot spells
  its origin (`OnceLock.get_or_init : (fn(self : &Self, f : &mut Impl(FnMut() -> T)) -> &(T, self))`).
- `Fn(s : &T) -> &U` is a closure trait returning a reference (origin per call, never spelled; `-> &(U, o)`
  there is an error): filled by a named projection or a closure yielding `&place` from its own parameters
  (a captured place is E0923). A projection is callable through a `fn(...) -> &T` value and an
  `Impl`/`Dyn(Fn(...) -> &T)`.
- Outside a parameter slot `&T` / `&(T, o)` is a reference TYPE: a field, a type argument
  (`Option(&(i32, x))`), an alias. A type constructor takes `comptime(p) : Origin` and is applied to an
  origin by name (`View(x)` with `x` a local, parameter or module-level binding; an origin parameter; a
  union `(x, y)`). A field naming its own type's fields (`&(i32, self.value)`) is E0924; an `extern`
  signature or module-level binding whose type carries an origin is E0909. Origins are erased from identity
  (`View(x)` and `View(y)` are one C type).
- INLINE COMPOSITES over reference types have values: a value struct/enum (`Option(&mut i32).None`), a
  tuple, an array, a unique `Box` (`Box.new(&x)` is a `Box(&i32)`; decision `N2d-box`). A constructor call lends each reference field's place (`at : &x`), freezing the lent roots
  (E0911); returning one whose origin names a local is E0912. A `&T` field is `Copy`; a `&mut T` field makes
  the holder move-only unless it derives `Copy, Clone`. An `ArrayList(&T)` carries its element's origins
  (`s.split(",").collect(ArrayList(&str))` borrows `s`), and a cell over a reference (`RefCell(&T)`,
  `UnsafeCell(&mut T)`) carries it invariant (E0923; decision `N2d-cell`); a reborrow stored through a cell or
  a parameter keeps its source borrowed (`param-store-reborrow`). A reborrow through a `&mut` that is itself
  behind a reference (`&mut x.*.*`, `&mut self.m.*`) is for the outer borrow, never for the inner origin (E0923). A reference inside another container or a
  counted handle (`HashMap(K, &V)`, `Deque(&T)`, `Rc`, `Arc`) or one erased into a `Dyn` (`dyn(Box.new(v))`)
  is E0909.

## Values: moves, `Copy`, `Clone`, `Drop`

### Move-only and explicit-copy values

- A plain-data type WITHOUT `Copy` is copied only explicitly: `q := p` moves it (a later `p` is E0901, whose
  note names `derive(T, Copy, Clone)`). `String`, the collections and `Rc`/`Arc` handles are explicit-copy
  too (`s.clone()`, `xs.clone()`, `Rc.clone(h)`). A `&T` parameter or `match`/`for` binding of such a value
  borrows, so storing or returning it is E0901: take the parameter by value.
- A value type with `Drop`, or one that is neither `Copy` nor `Clone` (decision 36), is MOVE-ONLY, as is any
  aggregate holding one (`Option(Fd)`, `Tuple(Fd, i32)`, a field, a closure capture). Every copy point
  moves it (`:=`, `=`, a by-value argument, a field/element store, a constructor argument, a return, a capture). It
  cannot be copied out of a `&T` parameter or `match`/`for` binding, a `&mut` borrow, a module-level
  binding, a field (`h.fd`: no partial moves — `std/mem`'s `take(&mut h.fd)` / `replace(&mut h.fd, v)`) or a
  dereference. Lend it (`f(&fd)`).
- To split an OWNED holder, match it with a struct pattern: `match(e, { key : _, value : v } => v)` moves
  `v` out and drops `key` (`{ a, b } := e` only borrows).
- Unsafe container code moves a slot bitwise: `__yo_ptr_read(p)` takes the value out, `__yo_ptr_write(p, v)`
  puts one in without dropping the old bits; compare in place (`p.*.key == key`) rather than binding `p.*`.
- A shared cell (`Rc`, `Arc`) is never move-only. `Drop` on a primitive, tuple or pointer is rejected at
  the `impl`.
- A recursive enum with `Box(Self)` children is move-only even with `Clone`. `xs.get(i)` lends it
  (`Option(&T)`): read it in place with `xs(i)`, copy with `xs.get(i).cloned()` / `xs(i).clone()`, write with
  `xs.index_mut(i)` (or `xs(i).f = v`), lend with `f(&xs(i))`, walk with `for(&xs, …)` / `for(&mut xs, …)`, own with
  `pop`/`remove`. A local element borrow `e := &xs(i)` is rejected: match in place with
  `match(&xs(i), …)` (bindings borrow, nothing is copied). `match(&mut xs(i), …)` is rejected (a temporary).
- `YO_FLIP_REPORT=1 yo check <path>` prints each plain-data type that is explicit-copy (`[flip] <type>`)
  once, so one pass names every type that still needs a derive.

### `Copy` (decision 36)

- `Copy :: trait(where(Self <: Clone))` requires `Clone`. Integers, floats, `bool`, `char`, the
  C number types, `unit`, `&T` and `*(T)` are `Copy`; `Option(T)`/`Result(T, E)` under `where(T <: Copy)`.
- Opt in with `derive(T, Copy, Clone)` (also for function-local types), or `impl(T, Copy())` beside a
  `Clone` impl. Generic: `derive(generic(T : Type), where(T <: Clone), Pair(T), Clone)` plus
  `derive(generic(T : Type), where(T <: Copy), Pair(T), Copy)`. `derive(T, Copy)` alone is an error naming
  the pair; the compiler never writes a `Clone` impl. `where(T <: Copy)` gives `T <: Clone`.
- The impl is checked: a `Clone` impl covers it, every field/payload is `Copy` (the error names the first
  that is not), no `Drop` (either order), never a reference type. Tuples, arrays, closures, anonymous
  records and `fn` pointers cannot declare it: they are `Copy`/`Clone` exactly when all parts are
  (`Type.impls(Tuple(i32, bool), Copy)`; the prelude has tuple `Clone` impls for arities 1–12; `.clone()` on
  a `Copy` record/closure/fn pointer is the copy, on a `Clone`-not-`Copy` one it clones field-wise).
- A CLOSURE's parts are its capture record: a by-value capture (listed, or implicit — a closure bound to a
  name owns what it captures) counts with its type, a `&` capture is `Copy`, a `&mut` capture makes it
  neither `Copy` nor `Clone`. A non-`Copy` closure is explicit-copy: `d := c` moves `c` (E0901 names
  `c.clone()`); `where(T <: Copy)` rejects it (E0602).
- `derive(T, Clone)` is always allowed. A HAND-WRITTEN `Clone` is an error only where every instantiation it
  serves is `Copy`.
- A raw pointer's `p.clone()` copies the pointer: `p.m(...)` is always the pointer's own member, and a
  pointee member is `p.*.m(...)` (a pointee field read as `p.f` is E0623).
- Exempt from the explicit-copy rule: compile-time-only types, unions, C opaque types, refinements of a `Copy` type, types still mentioning a type variable
  (judged per instantiation).
- Iterator consumers/adapters take `self : Self` (by value).

### `Drop` (decision 45)

- `impl(T, Drop(drop : (fn(self : &mut Self) -> unit)(...)))` — Rust's receiver: the destructor may take a
  field out (`self.f = .None`); fields drop after it returns. `self : &Self` does not conform. `Dispose` is
  not recognized.
- **Never call the destructor by hand**: `x.drop()`, `T.drop(&x)`, `(T <: Drop).drop(&x)` are E0915. A
  destructor never calls a field's destructor.
- End a value early with the prelude's `drop(x)` (moves `x`). A resource released while other references
  live gets an inherent method its destructor delegates to (`TcpStream.close_sync()`).
- `drop_in_place(p)` (prelude, `p : *(T)`, unsafe): see "unsafe".

### `Rc` / `Arc` handles

- **Shared data** is an `Rc(S)` (payload read-only, E0919) or an `Rc(RefCell(S))` written through the door.
  There are no user-declared reference-semantics types (`ref(...)` / `atomic(...)` are E0009). Raw `*(T)` is
  for FFI.
- **A second handle is `h.clone()` / `Rc.clone(h)` / `Arc.clone(h)`** (decision 17): a count bump, no bound
  on `T`. `h.clone()` on a handle is always the handle's own `clone`, in a generic body too; `h.*.clone()` is
  the payload's. A handle's last use moves it; a copy whose source is used again,
  or any copy out of a borrow, a field or a module-level binding (`return(h)` of a `&Rc(T)` parameter,
  `n.label`), is E0901 (its help names `Rc.clone(h)`). A value holding a handle is explicit-copy too
  (`x.clone()`, derive `Clone`). A deep copy is `Rc.new(h.*.clone())`. `&Rc(T)` parameters borrow without a
  copy.
- **`.` never reads through a handle** (`Deref`): `x.name` is a member of `x`'s own type, read through any
  number of `&`/`&mut` (`r.x`, `r.m()`, `r(i)` on `r : &T` stay bare). `x.*` is the only dereference (a
  reference's referent, a raw pointer's pointee, a `Box`/`Rc`/`Arc` payload, an owner's view); `Deref` and
  `DerefMut` define `.*` and nothing else. A payload member takes one star per layer: `b.*.x`, `b.*.m()`,
  `b.*.items.push(v)` on a `Box(P)`, `bb.*.*.x` on `Rc(Rc(P))`, `h.*.items(i)` / `h.*.f(x)` in callee
  position, `a.*.with_lock(v => …)` on `Arc(Mutex(T))`, `d.*.area()` on `Box(Dyn(Area))`, `q.*.x` on a raw
  pointer. A reference to a handle takes two stars: `x : &Box(Node)` (a `for(&xs, x => …)` element, a
  `match(&self.next, .Some(b) => …)` binding) reads `x.*.*.value`; the idiomatic forms are the `Box(n)`
  pattern (`.Some(Box(n)) => n.total()`) and `x.as_ref().value`.
- **`b.x` with `.` alone is E0623** (`E_MEMBER_BEHIND_DEREF`): its help spells the full chain and its
  `yo fix` repair inserts the stars. A handle's own value traits stay on `.`: `${h}`, `h.to_string()`, `h == h2`, `h.cmp(&h2)` and `h.hash(hasher)` are the handle's declared impls (by payload), never E0623. `r(i)` on a handle is E0606 naming `r.*(i)`; `for(&r, …)` over a handle
  is E0623 naming `for(&r.*, …)`. Operators and parameters never dereference (`r.* + 1`, `takes(&r.*)`). In
  a safe file a write through an `Arc` is still rejected (`a.*.n = v`, a `&mut self` method).
- **Writes through an `Rc` payload are E0919** (decision 46): `h.*.push(x)`, `h.*(i).f = v`,
  `addr_of(h.*(i))`. Use `Rc.make_mut(&mut h).push(x)` (payload `Clone`) or an `Rc(RefCell(...))`.
- **`Deref` owners** (VERDICTS-63): `Deref` carries `deref : fn(self : &Self) -> &Self.Target`, `DerefMut`
  carries `deref_mut`, chosen like `Index`/`IndexMut` (a write, a `&mut` lend, a `&mut self` receiver and
  `addr_of` call `deref_mut`). `Box`/`Rc`/`Arc` are handles whose `.*` is native; any other `Deref` type is
  an owner (`Array(T, N)` with `Target : [T]`, a user type over `[T]`) whose `x.*` is its projection:
  `v := &x.*` binds `x.deref()`, `w := &mut x.*` binds `x.deref_mut()`. `x.m()` is the owner's own member and `x.*.m()` reaches the view's (`a.is_empty()` on an array is E0623). Nothing derefs at a parameter:
  pass `f(&s.*)`, never `f(&s)` (E0601 naming `&s.*`). Outside the prelude a `Deref` impl needs an unsized
  `Target` (`[T]`, `str`, a `Dyn`), else E0622. `ArrayList(T)` is an owner too (`Target : [T]`, with
  `DerefMut`): `&list.*` is a `&[T]`, and `list.*.m()` calls a `[T]` method on the elements. `String` does
  not implement `Deref`.
- A generic impl's `where` is not consulted when its method is resolved
  (`issues/fixed/2026-10-20-rc-clone-of-a-non-clone-payload-fails-inside-the-prelude.md`).

## `match`

### How a `match` takes its scrutinee (decision 26)

- **Bare scrutinee of a non-`Copy` type** (owned local, by-value parameter, temporary): MOVED into the
  match. The chosen arm's bindings own their parts; parts the arm does not bind are dropped when it is
  entered; guards see bindings as borrows. Below an `Rc` payload bindings borrow. A later use of the
  scrutinee is E0901 naming `match(&x, …)`.
- **`match(&x, …)`**: read-only borrows; each binding is a reference into `x`'s place (freezing `x` while
  live, E0911). `&temp` borrows a temporary held in a C local.
- **`match(&mut x, …)`** or a bare `&mut` binding scrutinee: bindings are `mut` PLACES (`v = …` writes the
  part, dropping the old value). While a binding lives, `x` is reached only through it;
  `cur = &mut n.next` is the one statement that may name `cur`. `&mut` of a `&` binding is E0908, of a
  temporary an error. Bindings below a cell stay copies. A place lives across an `await` unless its scrutinee passes through a cell or a
  module-level place (E0911).
- **A `Copy` value**: copied.
- **E0901 naming the borrow:** a by-value match of a module-level binding, a closure capture, a field
  `x.f`, an element `xs(i)` or a dereference `p.*` of a non-`Copy` type — write `match(&x.f, …)`.
  `(name := p)` in a consuming match needs `Copy` sub-bindings (none in a `mut` match); an or-pattern of a
  consuming match may not leave a part with a drop unbound (split the arm).
- The desugar peels the marker and records it (`borrowed_match_scrutinee_kind`).

### Pattern forms

Patterns compile to a pattern IR (`src/pattern.yo`, `plans/reference/MATCH_PATTERN_MATCHING.md`). Every
infix pattern needs its own parentheses.

| form | example | meaning |
| --- | --- | --- |
| `_` | `_ => …` | wildcard |
| identifier | `other => (other + 1)` | binds — unless it names a `::` constant holding a literal or enum value, which is COMPARED (`TEN => …`) |
| constant | `0`, `-1`, `true`, `'a'`, `"lit"`, `i32(5)`, `Color.Red` | compared with `==`; a `str` literal matches a `String` or `str` |
| variant | `.V`, `.V(p, q)`, `.V(label : p)`, `.V({ a, b : p })`, `.V(..)` | `.V` only for a variant without fields; `.V(..)` = any payload; sub-patterns at any depth: `.Ok(.Some(v))`, `.Of((48..=57))` |
| or | `(.Red \| .Green) => …`, `.Some((.A \| .B))` | alternatives bind the same names |
| range | `(0..10) => …`, `(10..=19) => …` | compile-time bounds |
| whole-value binding | `(whole := .Some(v)) => …` | binds the value AND matches |
| guard | `(.Some(v) && (v > i32(100))) => …` | runs when the pattern matches and the guard is true |
| struct | `Point(x : 0, y)`, `{ x, y }` (struct scrutinee) | bare names bind, unlisted fields match anything |
| tuple | `(a, b)` | exact arity |
| wrapper | `Rc(p)`, `Arc(p)`, `Box(p)`, `(c := Rc(p))` | looks through the cell; `Rc(x)` binds the payload (a borrow), `(c := Rc(p))` the cell |

```yo
Shape :: enum(
  Circle(radius : i32),
  Rectangle(width : i32, height : i32),
  Triangle(base : i32, height : i32, label : &(str, static))
);

area :: (fn(s : Shape) -> i32)(
  match(
    s,
    .Triangle({ base, height : h }) => (base * h), // preferred: curly, order-free, partial
    .Circle(radius : r) => (r * r), // labeled pairs: also fine
    .Rectangle(w, h) => (w * h) // positional: only for one- or two-field variants
  )
);
```

- **Prefer the curly form** `.Variant({ field1, field2 : alias })`: adding a field never shifts positions.
  `{ a }` binds `a`; `{ a : x }` renames; `{ a : _ }` asserts the field and ignores it; partial lists are
  fine; a bare `{ _ }` is rejected (`tests/match-curly.test.yo`).
- **Code in this repository writes `.V(..)` in an arm that ignores a variant's whole payload**, never
  `.V(_, _)` (`yo fix <path> --rest-patterns` rewrites it); `.V(_)` for one field and `.V(x, _)` stay.
- **A variant pattern has parentheses exactly when the variant has fields** (VERDICTS-88): `.Empty`;
  `.Rect(w, h)` / `.Rect(w : p)` / `.Rect({ w })`; `.Rect(..)` matches any payload and binds nothing (`..`
  written alone). A bare `.Rect` on a variant with fields, `.Rect()`, `.Rect({})` and `.Empty(..)` /
  `.Empty()` / `.Empty(_)` are E0626, a wrong positional count too; `yo fix` writes `.Rect(..)` or deletes
  the group. `..` anywhere else is E0609 (positional: one `_` per skipped element; labeled or struct:
  delete it) (`tests/match-bind-nothing.test.yo`).
- In a VARIANT payload, a nested struct sub-pattern uses the NAMED form: `.Holding(Outer(inner : { a, b }, tag))`;
  `.Holding({ inner : { a, b } })` is E0406 (its labels are read against the variant). Otherwise nesting is
  free: `.Foo({ a : .Some(x) })`, `.V((0, y))`, `.V(Point(x : 0, y))`.
- An `Rc(T)`/`Arc(T)` position takes ONLY the wrapper spelling (decision 31): `.Cons(h, .Cons(n, _))` through
  `tail : Rc(Self)` is E0609 naming `Rc(p)`; write `.Cons(h, Rc(.Cons(n, _)))`. A bare binding there binds the
  cell. A `Box` position is also looked through implicitly.
- Neither `match` nor a pattern reads through a raw pointer (E0623, in `unsafe` too): write
  `unsafe(match(p.*, …))`, or `match(&p.*, …)` for a value that is not `Copy`.
- **Exhaustiveness is structural** (E0607): `.Some(true), .None` reports `Missing case: .Some(false)`; a
  guarded arm never covers. Integer constants and ranges are intervals of the fixed-width type (`(0..=255)`
  covers `u8`; gaps print as ranges). `usize`/`isize`, floats and strings need a `_` or binding arm.
- **An arm that can never run is E0608**: a duplicate variant/literal, any arm after a catch-all, a range
  inside an earlier one, `(1 | 1)`, an empty range `(5..5)`, a GADT variant the scrutinee excludes. An arm
  the earlier arms cover only TOGETHER is a warning. Invalid pattern: E0609.
- **A guard reads the matched place and the arm's bindings, and never writes, moves or `&mut`-lends them**
  (E0911, also where it always holds), nor re-points a matched reference (`r = &b` in `match(r, …)`): write in
  the arm's body. A call in the guard of a `match` over a `mut`
  module-level place is refused too, since it can reach the place: match a copy.
- Every form works in an `io.async` arm that awaits, and `io.await(...)` may appear anywhere in an arm
  (`tests/match-async-arms.test.yo`).

### `match` pitfalls

- Never lend a match binding `&mut` when the arm can drop the last reference to its cell: `f(&mut n)` plants
  a borrow assert on the cell, and unlinking first frees it (ASan heap-use-after-free; the shape of a doubly
  linked `pop_front`). Read/write the fields you need BEFORE the assignments that drop handles.

## Loops

### `while`

- No `loop` function: `while(true, body)` is the infinite loop.
- `while(cond, body)` is always a run-time loop and its condition always a run-time expression: never
  `while(runtime(cond), …)`.
- `while(comptime(cond), body)` opts into compile-time unrolling; `cond` must be compile-time known, and an
  evident infinite loop (`while(comptime(true), ...)` with no `break`/`return`) is an error. Each iteration's
  body and step are emitted in sequence with that iteration's constants; `break` skips the copies that are
  left, and a condition a later iteration does not know at compile time is an error.
- A `break`/`continue` in a `while`'s condition or step belongs to the ENCLOSING loop.
- A comptime-only (`::`) variable in a bare `while` condition is an error (it could never change).

### `for(coll, x => body)`

`for` is desugared at parse time (`_desugar_for_call`, `src/expr.yo`) into a `while` over `.into_iter()`; a
user function named `for` is never called by it.

```yo
for(list, x => {
  process(x);
}); // value form: consumes list
for(&mut names, s => {
  s.push_str("!");
}); // borrowed form: writes in place
for(chain.map(f), y => println(&y)); // an iterator chain as the source
```

- **Value form `for(coll, x => …)`**: `coll.into_iter()` (`self : Self`), so it CONSUMES `coll` (a later use
  is E0901: use the read walk or `coll.clone()`). `into_keys`/`into_values`/`chunks`/`windows` consume their
  receiver too. `iter()`/`iter_mut()` (`keys()`/`values()`/`values_mut()` on a map) and a string's
  `chars`/`bytes`/`char_indices`/`lines` lend, like the read and write walks; `iter_raw()` yields raw pointers
  (read through inside `unsafe(...)`).
- **Borrowed form `for(&mut coll, x => …)`** (decision 39): the value form over `(&mut coll).into_iter()`,
  whose cursor (`ArrayListIterMut(T, p)`, …) holds the `&mut(C, p)` lend; `x` is a `&mut(T, p)` item
  (`x.* = …`; struct fields write in place). The hidden iterator carries the `for` position
  (`for_desugar_site_of`), so the body may NOT name `coll` at all (E0911, Rust's `iter_mut` rule). `x` is
  second-class (`return(x)` is E0912; `v := x.*`). To read or grow a list while walking it, walk positions:
  `for(xs.indices(), i => …)` with `xs(i)`. A non-place source is held by a hidden local; behind an `Rc` lend
  the payload: `for(&xs.*, …)`. Maps: `for(&mut m, (k, v) => …)` (key read-only; a single name binds the
  tuple). `HashSet`/`BTreeSet`/`PriorityQueue` have no `&mut` form. A `mut(G)` global source is E0911.
- **Read walk `for(&coll, x => …)`**: over `(&coll).into_iter()`, each element a `&(T, p)` reference,
  nothing copied. `x.* = …` / `x.f = …` are E0908; the body may read `coll` but not write it (E0911).
  `return(x)` is E0912. Maps: `for(&map, (k, v) => …)`. Every std collection is a read-walk source, and an `Array(T, N)` is a source of both walks. Works in
  an `io.async` body with awaits in the loop.
- A user type is a source by `impl(generic(p : Origin), &(C, p), IntoIterator(Item : &(T, p), IntoIter : MyCursor(p), …))`
  over a cursor struct holding `&(C, p)`.
- `for(x, arr, { body })` (3 arguments) is not valid source.
- **A function that returns an iterator writes a `gen` block**, not a cursor struct and an impl:
  `f :: (fn(xs : &ArrayList(T)) -> Impl(Iterator(Item :: &T)))(gen({ xs }() => { for(xs, x => { yield(x); }); }))`.
  The closure has no parameter (a capture list brings values in); `yield(v)` hands out an item; `return()` or
  the body's end finishes it. Its type has no name, so an `IntoIterator` impl (which names `IntoIter`) still
  needs a cursor struct. A recursive generator boxes its call; one that borrows keeps an explicit stack
  (E0944). Rules and diagnostics: `docs/en-US/GENERATORS.md`.
- **Async iteration is the written-out loop** (`std/async/stream.yo`):
  `mut(s) := stream; while(true, { n := io.await(s.next(io)); match(n, .Some(x) => body, .None => { break; }) });`.
  An `io.await` inside a function the task calls BLOCKS instead of suspending, so there is no named loop
  form.

## Indexing: `xs(i)`

`ArrayList(T)` implements `Index`/`IndexMut` (projections, `self : &Self` / `&mut Self` → `&Output`):

```yo ignore
val := list(usize(0));    // read (panics out of bounds)
list(usize(0)) = i32(99); // write in place
o := list.get(usize(0));  // Option(&T): a bounds-checked lend; `.copied()` / `.cloned()` own it
```

Prefer `xs(i)` / `xs(i) = v` over spelling `.index(i)` / `.index_mut(i)` or `addr_of(xs(i))`; keep
`addr_of(xs(i))` (inside `unsafe(...)`) only when the raw `*(T)` itself is needed.

## Closures and function values

### `=>` closures vs `fn` literals

- A `=>` closure infers parameter types from the expected `Fn(...)` signature. A `: Type` on a parameter is
  documentation only (the adopted signature wins; a mismatch is not diagnosed); it is the idiom in
  `io.async((io : Io) => ...)`.
- Use the full `fn(...)` form for a standalone signature:

```yo
pred :: (fn(x : &i32) -> bool)(x.* > i32(2));

main :: (fn() -> unit)({
  a := (i32(0) .. i32(5)).filter(x => (x.* > i32(2))); // inferred
  b := (i32(0) .. i32(5)).filter((x : &i32) => (x.* > i32(2))); // annotated
  c := (i32(0) .. i32(5)).filter(pred); // named fn
});
```

- **Nested `=>` needs a right group**: `(x : i32) => (y : i32) => ((x + y))` is a same-operator chain and
  parses as `((x) => (y)) => …` (an "Expected a function type" error later). Write
  `(x : i32) => ((y : i32) => ((x + y)))`.
- **Binding a closure to a local needs the expected type** and parentheses:
  `(cb : Impl(Fn(x : i32) -> i32)) = (x => (x + base));`; `cb := (x => ...)` fails with "Expected a function
  type, got: …".
- **A `fn` literal does NOT capture**: naming an enclosing run-time parameter or local inside
  `(fn(...) -> T)(body)` (bound with `::` or `:=`) is E0408 at the use, for a read or a write. A module-level
  binding of the same name is NOT read instead: that is E0408 too. Compile-time names of the enclosing scope
  (`comptime` parameters, `generic(...)` binders, earlier local `::` constants and types) stay visible. Pass the
  value in as a parameter, or write a closure: `f := Impl(Fn(...) -> R)(body)` or `=>`.
- **Closures capture BY VALUE**: an implicit capture copies a `Copy` value (an `i32` counter mutated inside
  never comes back out) and moves anything else. A `&T` is a `Copy` value: `() => p.len()` is `{ p }() => p.len()`, a
  copy of the REFERENCE, in a closure, `io.async`, `gen`, `coro` and `Thread.spawn` body alike (VERDICTS-44 R-CAP-1).
  So a body that must own the value, to be spawned, boxed or returned over a local, captures one: `{ n : p.* }`. A
  `&mut T` is captured in a list only (`{ m }` moves it, `{ m : &mut m.* }` reborrows). To share state, capture a second handle:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  calls := Rc.new(RefCell(ArrayList(i32)).new(ArrayList(i32).new()));
  (f : Impl(Fn() -> i32)) = ({ c : Rc.clone(calls) }() => {
    c.with_mut(xs => xs.push(i32(1)));
    i32(7)
  });
  f();
});
```

- **Result-type inference:** when an argument's return type must be inferred into a type variable
  (`o.map((x) -> ...)`, any `Impl(Fn(..) -> R)` / `where(F <: (Fn(..) -> R))` parameter), a capture-free `->`
  literal and a `=>` closure both bind `R`; pick `=>` only to capture. `->` stays required for effect
  handlers (their result is the per-call-site `ResumeType`).
- A closure's body is checked against the `Fn(...) -> R` it adopts (E0604). A `comptime(x) : T` parameter
  needs a compile-time argument (E1101).

### Capture lists: `{ x, &y, z : &mut w }(params) => body` (decisions 35, 38)

- `x` / `x : e` — by value (copy, or move). `&y` / `name : &place` — read-only borrow; `&mut z` /
  `name : &mut place` — writing borrow (the puns stand for `y : &y`, `z : &mut z`).
- The list is EXHAUSTIVE: the body reads only listed names and module-level items (`{}()` captures
  nothing).
- A borrow names a place rooted at a local: no temporary, no module-level binding, nothing through an
  `Rc`/`Arc` or `p.*` (capture the handle and re-derive); a `&mut` place must be writable.
- Captured borrows are reference bindings: read and write them with `.*`.
- A borrowing closure is an origin-carrying value: bind it, call it, pass it to a plain parameter, move it
  into a by-value `Impl(FnOnce(...))`/`Impl(Fn(...))`/generic `F` slot, and return it under the return rule
  (a local root is E0912). Never store it in a field or `Dyn`, capture it in `io.async`, name it in a type
  argument, or pass it to a slot carrying `Escapable` or `Send` (E0909). A `&mut` capture makes it
  move-only; `&` captures keep it `Copy`. A non-`Copy` by-value capture makes it explicit-copy. Its borrow
  captures are ordinary loans of the binding: each lasts from the binding to the closure's last use (its last
  call), or to the scope end when the capture record's type reaches a user `Drop` (E0911). A future that nothing
  awaits is live to its drop in the same way when a value it captured reaches one.
- `&f` to an `f : &Impl(Fn(...))` parameter lends the closure; to a by-value callable one (`Impl(Fn*(...))`, or
  `F` bounded by a call trait) `&f`/`&mut f` is E0914: a reference to a closure has no call trait (Rust's `&mut F: FnMut` has no
  counterpart), and a closure argument always moves, a `Copy` one too. Pass `f` at its last use (`yo fix`
  writes it there); to use `f` again afterwards, pass `{ &mut f }(v) => f.*(v)`. Passing a closure bare, `apply(f, 1)`, is legal.
- A capture list on an `io.async` body is not supported yet.

```yo
main :: (fn() -> unit)({
  mut(total) := i32(0);
  (i32(1) .. i32(4)).for_each({ &mut total }(x : i32) => {
    total.* = (total.* + x);
  });
  k := i32(1);
  w := i32(2);
  (h : Impl(Fn(m : i32) -> i32)) = ({ k, &w }(m : i32) => (m + k + w.*));
});
```

### `Fn`, `FnMut`, `FnOnce` (decision 37)

`Fn` implies `FnMut` implies `FnOnce`: an `Fn` closure fills any slot, an `FnMut` one an `FnMut`/`FnOnce`
slot. A value typed `FnMut` at an `Fn(...)` slot or boxed as `Dyn(Fn(...))`, or `FnOnce` at an `Fn`/`FnMut`
slot, is E0913. A closure literal takes the trait of its slot.

**`FnOnce`** — call-once:

- A call consumes the closure: a second call or later use is E0901 pointing at the first call.
- Only capture-list BY-VALUE entries are owned by the body: it may move one out (a by-value argument, a
  binding, the tail); the rest drop when the call ends. Moving out of an implicit capture, or of any capture
  in an `Fn` closure, is E0913.
- Call it from an API it escapes into: `f : Impl(FnOnce(...))`, by value. Calling through a borrowed
  `f : &Impl(FnOnce(...))` is E0901. A by-value closure called on one `cond`/`match` arm is dropped uncalled at
  the end of the others; ways out of a loop must agree (E0907). A generic callee may call its own `FnOnce`
  parameter once.
- `io.async` takes `Impl(FnOnce(e : E) -> T)`. Run-once std bodies take `body : Impl(FnOnce(...))`
  (`RefCell.with_mut`, `HashMap.entry`, `ArrayList.with`, `Deque.with`), so the body may move its captures:
  `cell.with_mut({ t }(xs) => xs.push(t))`.

**`FnMut`** — call repeatedly with state:

- A call borrows the closure exclusively. Its body may write its BY-VALUE capture entries (state kept
  across calls) and its `&mut` captures:
  `(mut(tick) : Impl(FnMut() -> i32)) = ({ n : i32(0) }() => { n = (n + i32(1)); n });`. Under
  `Fn`/`FnOnce` an entry write is E0917. Storing a reference to the call's parameter into the state is
  E0923, to a body local or another by-value entry E0912; a borrow capture
  (`{ o : &x, last : Option(&T).None }`, `last = .Some(o)`) is fine.
- An IMPLICIT capture is writable only in an `FnMut`/`FnOnce` closure that owns its record; in an `Fn`
  closure or a literal lent to a borrowing parameter (`run(&(() => …))`) it is E0913. Spell `{ &mut s }`.
  Calling an `FnMut` closure through a `&` capture (`{ r : &f }`) is E0908.
- An `FnMut` closure's implicit captures are owning moves: an implicit capture of a `&mut`
  reference is rejected, and one of a `&` copies the reference. Spell `{ &p }` / `{ p }` (copies the `&T`) / `{ m : &mut m.* }` (reborrow) / `{ v : p.clone() }`.
- While a closure's `&` capture of `x` is live (to the closure's last use), every `&mut` lend of `x` is
  E0911; a write or move of `x` is E0911 too. A `&mut` capture entry, `consume(x)` and a moving implicit
  capture count as accesses. A call passing a closure that holds a `&mut` capture beside an argument that
  reaches the borrowed place is E0910 (call arguments are exclusive).
- Call it through `mut(f)`, `f : &mut Impl(FnMut(...))`, `(mut(d) : Dyn(FnMut(...)))` or a temporary; an
  unmarked binding or by-value parameter is E0917 (rebind `mut(g) := f;`), `f : &Impl(FnMut(...))` is
  E0908, a call while a borrow of it lives E0911. A literal passed to `&mut Impl(FnMut(...))` needs no
  marker.
- A literal that HOLDS a `&mut` capture is `FnMut` by its captures alone, so at an `Fn(...)` slot it is
  E0913.
- An `FnMut` closure (and `Dyn(FnMut(...))`) is move-only. A `Sync` slot (`Impl(Fn(...), Sync)`) rejects a
  closure that writes a `&mut` capture or its state.
- The `Option`/`Result` combinators take `f : Impl(FnOnce(...))` by value, and the `Iterator` consumers
  (`for_each`, `fold`, `any`, `reduce`, …) `f : F` with `F <: FnMut(...)`: a named closure is passed bare
  (`opt.map(g)`, `it.for_each(g)`; `&mut g` is an error), and an `FnOnce` one may move a capture out. std's
  other non-escaping callbacks take `&mut Impl(FnMut(...))` (`retain`, `sort_by`, `RefCell.with`, `with_lock`
  bodies, `Once.call_once`, the `*_lazy` loggers), where a named closure is `&mut g`. A closure
  that holds a reference fills a by-value `Impl(FnOnce(...))`, `Impl(Fn(...))` or generic `F` slot; a slot
  carrying `Escapable` or `Send` keeps E0909 at the call. `Fn` remains only where the callback is shared,
  stored, or called from another thread (`thread.spawn_blocking`'s `cb`, the http `handler`).
- Combinator closures take the item by value, as Rust's (`opt.map(v => …)`, `it.map(x => …)`,
  `fold((acc, x) => …)`, `for_each`, `any`, `all`, `position`, `filter_map`, `find_map`, `flat_map`, `reduce`);
  `filter`, `find`, `take_while`, `skip_while`, `min_by_key`, `max_by_key`, `partition` and `Option.inspect` lend it (`&A`).

### Function-pointer slots

- **A `=>` closure never fills a bare `fn(...)` slot** (E0605): a `fn(...) -> R` parameter or field is a C
  function pointer; it takes a named `fn` or a capture-free `->` literal. Declare `Impl(Fn(...))` or
  `Dyn(Fn(...))` for closures.
- **A bare `fn(...)` slot type never mentions `Impl(Fn(...))`**: a parameter, field or result typed
  `(fn(x : i32) -> Impl(Fn() -> i32))` or `(fn(f : &Impl(Fn() -> i32)) -> i32)` is rejected at `check`
  (each `Impl` return is its own closure struct). Take the function generically
  (`mk : &Impl(Fn(x : i32) -> Impl(Fn() -> i32))`, or `generic(G : Type), mk : &Impl(Fn(x : i32) -> G), where(G <: (Fn() -> i32))`)
  or return `Dyn(Fn(...))`. Still valid: `fn(...) -> Impl(Future(...))`, a `comptime(f)` parameter, a local
  annotation.
- **An `Impl(Fn(...))` parameter accepts only a CALLABLE** (E0606 "Argument for parameter "f" is not
  callable"): a closure, an arrow literal, a named `fn`, a `(fn(...) -> T)(...)` literal, a
  `ClosureType({...})` value, a closure forwarded from another `Impl(Fn)`/`Dyn(Fn)` slot, or an unresolved
  type variable. `io.async` follows the same rule, so a bare block is an error:

```yo ignore
io.async({ w := i32(5); w })     // WRONG — a block is not a closure
io.async(e => { w := i32(5); w }) // CORRECT — name the `Io` parameter
```

## `Dyn`

### `Dyn` is unsized: `Box(Dyn(T))`, `Rc(Dyn(T))`, `&Dyn(T)` (decision 49)

`docs/en-US/TRAIT_OBJECTS.md`.

- `Dyn(T)`, `[T]` and a struct with an unsized last field live behind a pointer, and the owner is spelled:
  `dyn(Box.new(v))` → `Box(Dyn(T))`, `dyn(Rc.new(v))` → `Rc(Dyn(T))`, `dyn(&v)` / `dyn(&mut v)` →
  `&Dyn(T)` / `&mut Dyn(T)` (no allocation); `&b.*` lends an owned one.
- `downcast(&b.*, V)` gives `Option(&V)`; `upcast(p, Dyn(A))` keeps the pointer kind.
- An unsized type by value is E0619; `unsize(a)` of a value and `dyn(v)` of a plain value are E0620.
- `generic(T : ?Sized)` opts a generic in; a trait's associated type opts in the same way
  (`Target : ?Sized`; `Self.Target` then lives only behind a pointer).
- A `Dyn` spells the associated types its calls need: `Dyn(Iterator(Item :: i32))`,
  `Dyn(Coroutine(i64)(Yield :: i64, Return :: i64))`. A member whose signature names one the `Dyn` leaves
  unbound (`next` under `Dyn(Iterator)`) has no vtable slot; calling it is E0614.
- A box forwards `Iterator` and `Coroutine(R)` (`b.next()`, `b.resume(x)`, `for(b, …)`), the payload a
  `Dyn` too.
- `AnyError` is `Box(Dyn(Error))` (`std/error.yo`), move-only; `d.clone()` copies a `Dyn(Trait, Clone)`.
  `Error.source()` lends the cause (`Option(&Dyn(Error))`); `root_cause(&err.*)` and `error_chain(&err.*)`
  walk the chain.

### A callable into a `Dyn(Fn(...))` slot is always spelled (E0618)

A named closure, a named `fn`, an `Impl(Fn(...))` parameter or a closure literal passed BARE into a
`Dyn(Fn(...))` binding, reassignment, field, argument, variant payload or result is E0618; its help names the
erasure for the slot's pointer: `dyn(Box.new(f))`, `dyn(Rc.new(f))` or `dyn(&f)` (`Box.new` moves `f`, so one
closure fills one slot). `yo fix <path>` writes it for a named callable. An `Impl(Fn(...))` slot takes the
closure bare. `dyn(Box.new(nine))` of a named `fn` boxes its code pointer. A generic type's function taken
as a value (`ArrayList(i32).new`) is not emitted yet
(`issues/fixed/a-generic-types-function-taken-as-a-value-is-not-emitted.md`): wrap it,
`dyn(Box.new(() => ArrayList(i32).new()))`.

## Generics and traits

### Bounds

- `<:` is the bound operator, read *implements*: `L <: R` says type `L` implements trait `R`. `L` is a
  binder, `Self`, a projection `Self.X` or an application `F(A)`; `R` is a trait, an applied trait (`Eq(T)`,
  `Iterator(Item :: A)`), a grouped `(Fn(x : A) -> B)`, `!Tr`, or in `where` a tuple `(A, B)`. Yo has no
  subtyping: `<:` never relates two types or two traits.
- It is written in the `where(...)` of a function, a type constructor, a `trait(...)` (supertraits,
  associated-type bounds), an `impl` (on its own `generic(...)` binders only) and a `derive`; and as the
  expression `(T <: Tr)`, the impl used as a namespace (`(T <: Tr).m(a)`).
- A type binder's `:` takes a kind and nothing else: `Type`, `?Sized`, `Type.Struct`, `Origin`, `Trait`
  (`comptime(marker) : Trait`) or a constructor kind (`fn(comptime(T) : Type) -> comptime(Type)`).
  `generic(T : Tr)`, `generic(T : (A, B))`, `generic(T <: Tr)`, `where(T : Tr)` and `trait(Item : Tr)` are
  E0624 (`yo fix` moves the bound into a `where(...)`).
- A value's `:` takes a type: `Impl(Tr)`, `&Dyn(Tr)`, `Box(Dyn(Tr))`, never `Tr` (`a : Tr`, `a : &Tr`,
  `-> Tr`, `(x : Tr) = v`, `struct(v : Tr)` are E0625). `T <: Eq` is E0603: write `T <: Eq(T)`.
- Rust's `T: A + B` is `generic(T : Type), where(T <: (A, B))` (`T <: A + B` is E0003 with that hint).

### Generic calls

- Two arguments binding one `generic(A)` to different types is E0601; a literal and the type it adopts are
  one binding (`pair_same(i32(3), 4)` is fine).
- A `=>` closure or `->` literal argument is matched AFTER the others, against the solved parameter type:
  `apply((x) => (x + i32(1)), i32(3))` works; a body disagreeing with the solved result is E0604.
- A binder only the RESULT mentions (`mk :: fn(generic(T)) -> Option(T)`) comes from the expected type
  (`(x : Option(i32)) = mk()`) or `generic(...)`; `x := mk()` is E0613.
- Written type arguments pair by position, for a member too, with `_` for one to infer: over
  `m : (fn(generic(A, B), self : &W(A), b : B) -> …)`, `w.m(generic(_, bool), true)`. One that disagrees with the
  receiver or an argument is E0601, one too many E0603.
- A `generic(...)` binder does not take the name of a type parameter in scope (its impl's, the trait or type
  constructor's around it, an outer function's): E0412.
- A kind-annotated binder is inferred from an instantiation: `x : F(A)` given `Option(i32)` binds `F = Option`,
  `A = i32`.
- `where(I <: Iterator(Item :: A))` binds `A` from the argument's impl; `J` in `F <: (Fn(item : A) -> J)`
  comes from the closure's body; `Dyn(Fn(x : A) -> B)` parameters infer `A`/`B` too.
- **An associated-type binding on a parameterised trait is written after the application**:
  `where(Self <: Iterator(Item :: A))` binds on a bare trait name; for a trait constructor, apply, then bind:
  `where(T <: Add(T)(Output :: T))`. One application, `where(T <: Add(T, Output :: T))`, is E0603 (`Add(Rhs)`
  takes one argument). The plain bound (`where(T <: (Add(T), Default))`) lets specialization resolve `Output`.

### Calling a method through its type: `T.m(x)`

- `Point.norm(p)` is `p.norm()`. A generic type works with its arguments written (`Rc(i32).clone(w)`) or
  left out (`Rc.clone(w)`, `Pair.first(p)`): inferred from the FIRST argument, which must be an instance of
  the constructor (decision 32).
- A static method (first parameter not `Self`) infers them from every argument whose parameter type
  mentions the impl's binders: `Pair.make(i32(1), true)`, `Rc.new(x)`, `Rc.new(42)` is `Rc(i32)`. Not
  consulted: a closure literal, an enum shorthand `.X`, a `dyn(...)` value, a defaulted argument, the
  expected type — so `Rc.new(.None)` and `ArrayList.new()` are E0613 (write `Rc(Option(i32)).new(.None)`);
  disagreeing arguments are E0601; two fitting impls an ambiguous E0613; a failed impl bound E0602.
- A first argument of another type (`Rc.clone(b)` for `b : Rc(i32)`; no payload search) is E0613; a missing
  method E0610.
- The match is by constructor identity: an alias or a partial application (`Pair(i32, _)`) is its own
  constructor, so `IntPair.first(q)` for `q : Pair(i32, u8)` is E0613 (write `Pair.first(q)` or
  `IntPair(u8).first(q)`). A labeled receiver (`Pair.first(self : p)`) and a module-qualified constructor
  (`m.Pair.first(p)`) work.

### Trait method dispatch

```yo
use_t1 :: (fn(generic(T : Type), self : T, where(T <: T1)) -> i32)({
  return(self.get_number()); // implicit: dispatches to T1.get_number
});

use_t2 :: (fn(generic(T : Type), self : T, where(T <: T2)) -> i32)({
  return((T <: T2).get_number(self)); // explicit trait selection
});
```

Use the explicit form when a type has several traits with the same method name, or the receiver type does
not determine the trait.

### Partial application with `_`

`_` as an argument partially applies a COMPTIME function (one with a `comptime` return type); the argument
count must match; runtime functions do not take `_`.

```yo
IntResult :: Result(_, i32); // fn(comptime(T) : Type) -> comptime(Type)
add :: (fn(comptime(x) : i32, comptime(y) : i32) -> comptime(i32))(x + y);
add1 :: add(i32(1), _);
result :: add1(i32(2)); // 3
```

### Derives

- `derive` is a compiler builtin over seven traits: `Copy`, `Clone`, `Eq(T)`, `Hash`, `Ord(T)`, `Default`
  (prelude) and `Debug` (`std/fmt`: `{ Debug } :: import("std/fmt");` first, or E0401). It goes by what
  the argument names (`MyClone :: Clone; derive(P, MyClone)` works; a module's own trait named `Debug` is
  rejected). Any other trait at a `derive` is E0635: write the `impl`. `Error`, `ToJson`/`FromJson`
  included (an error enum writes `Display` with a `match` over `self` plus `Error()`, see
  `yo-design.instructions.md`). `Display` is never derived: write
  `impl(X, Display(fmt : (fn(self : &Self, f : &mut Formatter) -> unit)(...)))`.
- A `derive` of a type with a `_`-private field outside its module's directory is E0405 at the `derive`.
- A top-level `derive(T, …)` is order-independent like `impl(T, …)`.

## Modules

### Module imports

```yo
{ RegexNode, CharRange, GroupNameEntry } :: import("./node.yo"); // same directory: relative path
node_module :: import("./node.yo"); // whole module
{ ArrayList } :: import("std/collections/array-list"); // std: "std/<module>"
{ ... } :: import("std/string"); // glob destructure (there is no `open(...)`)
```

- Files in the same directory import each other with relative paths (`./file.yo`); std modules with
  `"std/module"`. There is no `import "path" as name` form.
- **Module file, directory and `[modules]` key names are kebab-case** (`plans/archive/KEBAB_CASE_NAMES.md`):
  `array-list.yo`, `import("markdown-yo/block-parser")`. A path is only a string; a whole-module binding is
  still an identifier (`array_list :: import("std/collections/array-list");`). `-` and `_` are different
  names (a wrong guess fails to resolve); a name must not start or end with `-`. `check`/`compile` warn on a
  project-local module name with `_` or an upper-case letter; `yo fix <path> --module-names` renames them and
  rewrites every `import(...)`, `[modules]` entry and `build.yo` `root :` path (`--dry-run` prints the map;
  comments, scripts and non-import strings are not rewritten).
- **Never import `std/prelude`**: it is loaded automatically and an explicit import is an error (a
  third-party `prelude.yo` is fine).
- **A bare `import("std/fmt");` binds no names**: it registers the module's impls, but
  `eprintln` still needs `{ eprintln } :: import("std/fmt");` (E0401).
- `assert`/`panic` come from `std/assert` (`{ assert, panic } :: import("std/assert");`). Messages take any
  `Display` (template strings included); `assert(cond)` has a default message. The diverging builtin for
  value-position arms is `__yo_panic("str only")`. Its message is a literal, a `&str` parameter or a local:
  a method call in the argument (`__yo_panic(m.unwrap_or("x"))`) is E0601 against the arm's type, so bind
  it first (`issues/2026-11-24-yo-panic-with-a-method-call-message-reports-a-unify-error-against-the-arm-type.md`).

### Definition order

`::` definitions, `impl(...)` registrations and `derive(T, ...)` at module level are **order-independent**
(`docs/en-US/MODULES.md`): a body may use a later function, type, constant, method or trait
default; self- and mutual recursion work; `export(...)` may name a later definition. A pending definition is
forced on the first lookup that would miss.

- **Ordered:** imports, `pragma(...)`, module-level runtime globals (`x := v`, `(g : T) = v`), the
  `comptime(x) : T; x = v` spelling, `comptime_assert`, a statement evaluated at compile time, and bindings inside an
  `impl({ ... })` block. Any other module-level statement (`f();`, `if`, `while`, `p.a = v`, `{ a, b } := f()`)
  is E0410: nothing would run it. Using one before it is bound is `forward reference to "X" (bound at line N) —
  imports, pragmas and runtime bindings are evaluated in order …`. Keep imports at the top.
- A forced definition sees only the statements before the reference that forced it: if `f` reads a global
  `(g : T) = v` and an earlier definition calls `f`, `g` is unbound (E0906, or E0610). Define ordered globals
  above the first definition that transitively reaches them.
- Cycles between constants or types are `cyclic definition: a (line N) → b (line M) → a`; a failure while
  forced adds `note: … was evaluated here because it is referenced before its definition`.
- Inside one `impl(...)` block, siblings call each other through `self.method()` / `Self.method()` (bare
  names are not forward-bound). A method in a LATER `impl(T, …)` block is not reachable from an earlier
  `impl(T, …)` block: keep mutually calling methods in one block.
- **Seed rule:** `yo build` compiles `src/` and `std/` with the seed, so a newer compiler feature is usable
  there only once `SEED_VERSION` carries it (`plans/backlog/SEED_VERSION_AUTOMATION.md`); `tests/` are
  compiled by the tree's stage-1.

## Strings

- `"hello"` is `&(str, static)` (a view of static bytes) at run time and `comptime_str` at compile time; a
  `comptime_str` returned from a `-> &(str, static)` function becomes that view.
- **A `"..."` literal is never a `String`**: it widens to `&str`, `*(u8)` and `*(char)` only, so passing one
  to a `String` parameter is E0601 (likewise `1.5` to an integer). Write `` `hello` `` (preferred) or
  `String.from("hello")`.
- `(*u8)("literal")` is valid; only pointer-to-pointer and `comptime_str`-to-pointer casts exist
  (`(*void)(usize(0))` is not supported).
- **An interpolation body is code**: inside `${...}` a string literal keeps its own escapes and braces or
  backticks in it are not delimiters (`` `${s.concat("\n")}` ``, `` `${f("}")}` ``, nested
  `` `${`in${x}`}` ``).
- **Line ends:** a source file's text is its bytes with each CR LF read as LF (`source_text`, `src/lexer.yo`), so a
  template that spans lines holds LF on every checkout; any other CR is E0013, and `\r` is how to write one. New
  code that reads a `.yo` file calls `source_text` (`plans/reference/SOURCE_TEXT.md`).
- **Escapes:** `\n \t \r \\ \" \' \0 \b \f \v` in both forms; `` \` `` and `\$` only in templates; `\uXXXX`
  (exactly four hex digits) and `\u{...}` (one to six, max 10FFFF, no surrogates) in both, a high+low
  `\uXXXX` pair combines (shared `scan_unicode_escape`, `src/utils.yo`; a malformed `\u` is a lex error).
  An unknown escape is silently literal; `\xNN` does not exist. Write a control byte with `push_byte`.
- **Indexing is BYTE-based**: `len()` is the byte count (O(1)); `at`, `substring`, `s(a..b)`, `find` and
  every positional argument are byte offsets, at compile time and run time. `substring` panics inside a rune
  (`try_substring` does not); rune work goes through `chars()` / `char_indices()`, the rune count is
  `s.chars().count()` (`docs/en-US/STRINGS.md`).
- Range indexing COPIES on collections: `arr(a..b)` is a new `ArrayList(T)`. A `str` range is a place:
  `&s(a..b)` is a `&str` with the origin of `s` (a range of a literal is `&(str, static)`). A `String` lends
  its bytes as a `&str` that borrows it: `s.as_str()`, `&s.*` (`Deref(Target : str)`) and the range
  `&s(a..b)`; the owned copy is `s.substring(a, b)`. `str` has no value spelling: a by-value `str` is E0619;
  write `&str` or `&(str, static)`.
- The read API is `str`'s (`trim`, `split`, `find`, `contains`, `chars`, `lines`, `parse`, `to_owned`,
  `as_bytes`, …); `String`'s methods of those names forward to `s.as_str()`, so a literal or a `&str`
  parameter takes them too. Text-building methods still return `String`; `parse(T)` needs `T <: FromStr`
  (`from_str(s : &str)`); `s.as_bytes()(i)` reads a byte; `i64.from_str_radix(s, radix)`.

## Integers

- `+`, `-`, `*` overflow, `-MIN`, `/`/`%` by zero or `MIN / -1`, and a shift count outside `[0, width)`
  abort at run time with `file:line:col` (`docs/en-US/SYNTAX.md`, "Arithmetic and Failure Semantics").
  Arithmetic that wraps by design calls `wrapping_add` / `wrapping_sub` / `wrapping_mul`.
- On compile-time constants the same expressions are E1102; a left shift wraps the bits it shifts out as
  at run time. A test asserting wrap-around therefore needs `wrapping_*` on run-time values.

```yo
y := (i32(2147483647) + i32(1)); // ERROR E1102: Integer overflow in compile-time evaluation
z :: (i32(1) << 31); // OK: i32(-2147483648), like the run time
w :: (i32(1) << 40); // ERROR E1102: shift count 40 is out of range for i32 (0..32)
v :: -i8(-128); // ERROR E1102: -(-128) does not fit in i8
x := i32(2147483647);
q := (x + i32(1)); // runtime add: ABORTS (use x.wrapping_add(i32(1)) to wrap)
```

- **A `comptime_int` must fit the slot it enters** (E1102): a literal, `::` constant or folded expression
  takes a fixed-width type only in a slot of that type (binding, assignment, argument, field, return, joined
  arm, `T(x)`): `(y : u8) = 300`, `f(200 + 100)` for `a : u8`, `u8(300)` are errors; `(y : i8) = -128` and
  `k :: 3; (y : u8) = k` are fine. A conversion between two TYPED integers (`u8(some_i32)`) truncates
  unchecked. A `comptime_int` is exact at any size (true value and sign, folded on `BigNat`, VERDICTS-126),
  its `<<`, `>>`, `&`, `|`, `^` and `~` included (two's complement with no width: `1 << 40` is 1099511627776,
  `~x` is `-x - 1`), so `(x : i32) = (1 << 31)` and `(x : u8) = ~0` are E1102: write `i32(1) << 31`, `~u8(0)`;
  `u64(0 - 1)`, `i64(10000000000000000000)` and a 25-digit value into any integer type are E1102, and one above
  a float's largest finite value into that float is E1102. A magnitude of `2^65536` or more is E0952. `src/`
  and `std/` spell no literal above `u64.MAX` and shift no untyped constant past bit 63 until `SEED_VERSION`
  carries v0.2.92 (the seed refuses both).

## `unsafe`, raw pointers and FFI

### `unsafe(...)` (VERDICTS-112)

- Any file may hold, store, return and compare a raw pointer; naming `*(T)` needs nothing. Every raw
  operation goes inside `unsafe(...)`, else E1001 (`raw_operation_error`, `src/evaluator/memory-safety.yo`):
  - `addr_of(x)`; pointer dereference `p.*` / `p.* = v` / `consume(p.* = v)` (`.*` on a reference binding,
    an `Rc`/`Arc` cell handle or a `Box` payload is safe); a union member read; `asm(...)`;
  - every `extern "c"` call, and a runtime extern (`__yo_*`) outside the std tree (inside it rule P judges
    the call by its declared signature);
  - **rule P**: a call whose callee's declared signature takes a type that exposes `*(T)` (`p.add(n)`,
    `drop_in_place(p)`, `read_one(p)`); a type parameter and a `_`-private field expose nothing, nor do `Io` and
    `Allocator`, whose two words are private to std (`_rule_p_takes_raw_pointer`, `src/evaluator/calls/function.yo`);
  - the destroying and ownership builtins (`__yo_drop_in_place`, the RC release/incr forms,
    `__yo_capture_field`), the cell primitives, and a manual `Send`/`Sync` claim, written
    `unsafe(impl(T, Send()))`.
- **The region is lexical**: the operation's token lies between the parentheses of an `unsafe(` in the same
  module (`unsafe_region_admits`). A caller's wrap never admits anything in a callee or a generic body.
- An `unsafe(...)` that admits no raw operation is **E1002**; text evaluated once per instance (a generic
  specialization, a trait default body) is not judged by one instance. A trait impl for a type that exposes
  a pointer holds no `unsafe(...)` (**E1003**, rule T): make the field `_`-private.
- The compiler follows no raw pointer: a value with a private one is stored, pushed and returned freely, and
  the author who wrote `unsafe(...)` answers for it (VERDICTS-133). `Io` and `Allocator` are such values. An
  `Allocator` comes from `Allocator.from(&STATE)` or `unsafe(Allocator.from_raw(p))`, a hand-made `Io` from
  `unsafe(Io.from_raw(ctx, vtable))`; `raw_ctx()` and `raw_vtable()` read the two words. A type that hands one
  out over its own storage does it in a function on `state : *Self`, so the caller writes the `unsafe(...)`.
- A borrow through a pointer wraps the borrow: `r := unsafe(&p.*)`, `(r : &T) = unsafe(&p.*)`, a
  projection's `unsafe(&p.*)` result (the desugar peels the wrap, `peeled_unsafe_wrap_of`, `src/expr.yo`).
- No file-level flag decides anything here: a leftover `pragma(Pragma.AllowUnsafe);` is E0402, and `yo fix`
  deletes it. `yo fix <path> --unsafe-wraps` adds the missing
  wraps and removes the empty ones; `yo unsafe-report <dir>` lists the functions holding a wrap, and
  `unsafe-baseline.tsv` (`yo unsafe-report <dir> --write-baseline`) caps each module's count in `yo build`.
- **`addr_of` of a `&T` parameter** (`self : &Self` included), or of a place inside it, is E0921: the
  parameter is passed as a copy (`fn_param_is_ptr_borrow`), so the pointer would dangle. Take `x : *T` (the
  caller passes `addr_of(place)`) or `x : &mut T`. A capture of the parameter
  (`x`, `{ y : x }`, `{ y : &x.f }`) refers to the same copy and is E0921 too. A `&T` parameter of a function
  whose result may hold it (`&T`, `Option(&T)`, any `Impl(...)`), and one whose slot spells its origin
  (`x : &(T, q)`), is a pointer and keeps `addr_of`; so do places behind a raw pointer or a `Box` (`addr_of(self.*)`; `addr_of(self._slot.*)` on std's `Atomic*` types, `addr_of(self._state.*…)` on its locks). `&x` anywhere that is
  not a lending argument, scrutinee, local borrow or capture entry (a field store, `(&x).m()`, a variadic C
  argument) is an error naming `addr_of(x)`.
- **`addr_of(K)` of a compile-time constant** (`K :: P(...)`, `addr_of(A(i))`, `addr_of(K.f)`) points at
  static storage and may be returned and stored. Each `::` that defines a constant is one object, whichever
  import names it, and two constants with equal values are two; a `::` in a generic function is one object for
  each instance. A write through the address is seen through every other address of that constant, not by a read
  of its name, which is the compile-time value. In a body
  that runs, `addr_of(K).*` is a run-time read or store, never folded. A constant holding reference-counted
  values cannot be addressed (bind it with `:=`).
- Raw slices: `*[T]` (decision 49), read with `__yo_slice_ptr` / `__yo_slice_len`, built with
  `__yo_slice_from_raw_parts`. A safe buffer parameter is a borrowed slice `buf : &mut [u8]`, passed as
  `unsize(&mut arr)`. The `&`/`&mut` rules (freeze, liveness, re-pointing, origins)
  are in `docs/en-US/OWNERSHIP_AND_BORROWING.md`; `tests/flowability-comprehensive.test.yo` pins them.

```yo
main :: (fn() -> unit)({
  x := i32(42);
  p := unsafe(addr_of(x));
  v := unsafe(p.*); // single expression
  unsafe(p.* = i32(12)); // assignment
  n := unsafe({
    p.* = i32(1);
    p.* + i32(2)
  }); // multi-statement block
});
```

- **`// SAFETY:` comments:** every non-obvious `unsafe(...)` site in std explains its contract (why the
  access is in bounds and the pointer live); `yo unsafe-report` shows the comment from the ~8 lines above
  each site.

```yo
match(
  self._ptr,
  // SAFETY: idx bounds-checked above (idx < self._length);
  // _ptr points at the Rc-managed heap buffer.
  .Some(_ptr) => unsafe(_ptr.add(idx)),
  .None => __yo_panic("ArrayList: empty")
)
```

### `extern` / `c_include`

- Every `extern "c"` call site needs `unsafe(...)`; declaring the symbol needs nothing.

```yo
{ memcpy, strlen } :: import("std/libc/string");

copy :: (fn(dst : *u8, src : *u8, n : usize) -> unit)({
  _ := unsafe(memcpy((*void)(dst), (*void)(src), n)); // wrap required
});

len :: (fn(s : *char) -> usize)(unsafe(strlen(s))); // wrap required
```

- `c_include(...)` and `extern(...)` evaluate to a module value: bind it (`c :: c_include(...)` then
  `c.fputs(...)`), select and rename (`{ strlen : c_strlen } :: c_include(...)`), or glob
  (`{ ... } :: c_include(...)`). A bare statement `c_include(...);` / `extern("Yo", …);` is sugar for the
  glob. Destructuring applies the no-shadowing rule (`docs/en-US/FFI.md`,
  `plans/reference/C_INCLUDE_EXTERN_MODULE_VALUE.md`).
- **Cast a `c_include`-typed integer (`ssize_t`, `off_t`, …) to a Yo integer at the binding**: comparing it
  directly passes `yo check` and fails in `yo compile`
  (`issues/cinclude-int-comparison-fails-to-transpile.md`):

```yo ignore
n := i64(unsafe(write(int(fd), (*void)(p), count))); // not: n := unsafe(write(...)); n <= isize(0)
if(n <= i64(0), { ... });
```

### Public std boundary: no raw pointer leaks

Every public top-level `fn(...)` in `std/` takes and returns values or `&`/`&mut` parameters. Raw `*(T)` in a
public signature is allowed only (a) in an FFI directory (`libc/`, `linux/`, `darwin/`, `cuda/`, `sys/`,
`sync/`) or (b) when the name says so (`*_cstr`, `*_ptr`, `from_raw_parts`, `as_ptr`, `raw_*`). Otherwise
use `ArrayList(u8)`/`String`, `name : &mut T`, or a borrowed slice. A parameter named `witness`, `written`
or `spare` is exempt (a safe-mode privilege token). Check with `yo public-safe-report ./std` (or `./src`;
`src/public-safe-report.yo`); keep the finding count from growing.

## Design-by-contract: `requires` / `ensures` / `invariant` / `ghost`

Contracts lower to run-time `assert(...)` (`comptime_assert(...)` in comptime fns), and a proved one runs
all the same (`yo check --report`; `docs/en-US/FORMAL_VERIFICATION.md`).

- **Clauses go in the parameter list in this enforced order**: `generic(...)`, parameters, `where(...)`,
  `requires(...)`, `ensures(...)`, `decreases(...)`, `assumed()`. Out of order is a syntax error ("X appears
  after Y in the function signature").
- **A clause states one thing and is repeated for the next**: `requires(a), requires(b)`, `ensures(a), ensures(b)`,
  and so an `invariant`, a `where` and a `duck`; the repeats are a conjunction, checked in written order. A second
  item is E0957 (`yo fix <path> --one-clause` splits a list). `decreases(m1, m2)` is one lexicographic measure,
  written once. Zero-argument `requires()` / `ensures()` is an error — omit the clause.
- `requires(cond, msg)`: the second argument is the `&str` a failed check prints, by position; only a `requires`
  takes one (E0956). A condition or a message of another type is E0601, a `bool` message E0957.
- A clause changes nothing: one that assigns a place bound outside it, or lends it `&mut` (`invariant(bump(&mut k))`), is E0959.
  It may write its own locals and call a function that writes its own. An `assert` is a statement and may write.
- In `ensures`, the return value is the name a LABELED return binds (`-> (result : i32)`); there is no magic
  `result` (E0401 with a "label the return" hint). `old(expr)` is `expr` at entry.
- `where(...)` holds only trait bounds (`T <: Tr`); a `bool` predicate is the form error at definition, and
  `where(T : Tr)` is E0624. A value predicate goes in `requires(...)`.

```yo
divide :: (fn(x : i32, y : i32, requires(y != i32(0)), ensures(result == (x / y))) -> (result : i32))(
  x / y
);

increment :: (fn(n : &mut i32, requires(n.* < i32(100)), ensures(n.* == (old(n.*) + i32(1)))) -> unit)({
  n.* = (n.* + i32(1));
});
```

- **A loop's clauses are arguments in its head, never statements**:
  `while(cond, [step,] [invariant(p),]... [decreases(m),] body)` and `for(source, [invariant(p),]... x => body)`.
  Every `invariant` comes before `decreases`, the body last; a wrong order, a second `decreases`, a
  `decreases` in a `for` head, and `invariant(...)` or a loop's `decreases(...)` as a statement are errors that
  show the head form (`yo fix <path> --loop-clauses` moves the clauses that lead a loop's body). A `for` clause may
  name what the binder binds; a name in it that the binder and the enclosing scope both bind is E0949 (rename
  one). `yo fmt` keeps a head written on one line and writes a head broken across lines one argument per line.
  There are no type invariants.
- **An `invariant` that can run is checked at the head of its loop**: on entry before the condition is tested, and
  after every turn, once the step has run (a `continue` too). A `break`, a `return` or a `try` that leaves does not
  owe it. It fails with `invariant failed: <clause>`. `old(e)` there is `e` at the entry of the innermost function,
  closure, `gen` or `coro` body; like an `ensures`' `old`, it copies `e`, so an `old` of a move-only value is E0901.
  A `for` clause is checked before each element is taken and once at the end; one that names the binder is checked
  at the start of each turn only.

```yo
while(i < n, invariant((i >= i32(0)) && (i <= n)), invariant(acc >= i32(0)), decreases(n - i), {
  i = (i + i32(1));
  acc = (acc + i);
});
for(usize(0) .. n, invariant(sum <= (i * n)), i => {
  sum = (sum + i);
});
```

- `ghost(name := expr)` is a spec-only binding and `ghost(lemma(args));` a proof step — nothing else goes in
  `ghost(...)` (E0929), and never inside a clause, a `logic` or `lemma` body or a law's proof block, which are
  ghost already. A ghost binding is never assigned: `ghost(mut(g) := e)` and `ghost(g = e)` are E0929.
- Two erased forms (`plans/reference/SPEC_AND_PROOF.md`), each wrapping a function literal written out in place;
  their form errors are E0930. `logic(fn-literal)` is a total function used in specifications: it returns a
  value, takes no `requires`/`ensures`/`assumed()`, and its body is one expression with a value on every path
  (`permutation :: logic((fn(a : ArrayList(i32), b : ArrayList(i32)) -> bool)( /* ... */));`).
  `lemma(fn-literal)` is a claim with its proof: it returns `unit` or a labelled ghost value (`-> (k : T)`,
  bound at a use with `ghost(k := lemma(args));`; a proof resting on an unproven lemma is capped at
  `unproven`, and the unproven lemma itself fails the run), carries an `ensures` (and usually a `requires`), and its body ends normally on every path (no `panic`, no early `return`; a `while` needs
  `decreases`); `assumed()` with the body `()` makes it an axiom. Reports name them `logic@<file>:<row>` (a
  recursive one only) and `lemma@<file>:<row>`. `ghost_fn` is no builtin: it is an ordinary unbound name.
- Code that never runs (a clause that cannot run, a `decreases`, ghost bindings, `logic` and `lemma`
  bodies, proof steps) never calls a function with a contract; a `requires`, `ensures` or `invariant` that is asserted at run time may,
  except its own function, directly or through another contract; and a clause never calls a lemma (E0928); a law's clauses may call contracted functions, and a law cites a
  lemma in its proof block: `law(fn(..., ensures(q)) -> unit, { lemma(args); })`.
- No verification pragma exists: `pragma(Pragma.Verify);` and `pragma(Pragma.VerifyOrAssert);` are E0402
  (`yo fix` deletes the line). Every clause that can run is asserted at run time in every build. One that
  cannot run (a quantifier, `==>`, a std/spec ghost collection, `distinct`, a `logic` call; every `law`,
  `lemma` and `decreases`) is type-checked and counted in the run's one
  `contracts: N clause(s) unchecked` report, which names the first five (an `accepts` that cannot run is E0948).
- Refinement aliases live in `std/spec/` (`NonZero`, `Bounded`, `Positive`, …); run-time gates
  (`check_non_zero`, `check_bounded`) construct them from unrefined values.

## Source files

- A leading UTF-8 BOM (U+FEFF at byte 0 only) is skipped by the lexer; positions are as if absent, but
  `Token.byte_offset` counts its 3 bytes. Windows PowerShell 5.1's `Set-Content -Encoding UTF8` writes one;
  write `.yo` files BOM-less with `[System.IO.File]::WriteAllText`.
