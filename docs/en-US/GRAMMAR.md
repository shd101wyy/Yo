# Yo Language Grammar

This document describes the grammar of the Yo programming language as
implemented in the lexer and parser (`src/lexer.yo`, `src/token.yo`,
`src/parser.yo`).

## Source Text

A source file is UTF-8, and a line ends at LF or at CR LF. Each CR LF is read as
one LF before anything else, so a file means the same whichever line ends it was
saved or checked out with; `yo fmt` writes LF. A carriage return that no line
feed follows is an error (E0013), wherever it stands. A leading byte order mark
is skipped.

## Core Syntax

```abnf
;; Top-Level Program Structure
;; The parser scans the token stream, skipping whitespace, comments and
;; semicolons, and parses one Expression after another. A `;` stands between two
;; expressions: a line break or a comment never ends one (E0008). A `;` after the
;; last expression appends a final unit `()` expression to the program.
Program ::= (WsOrComment | ';')* [Expression (WsOrComment* ';' (WsOrComment | ';')* Expression)*] (WsOrComment | ';')*

;; Expression - The primary construct
;; Everything in Yo is an expression
Expression ::=
  | PrefixExpression                 ;; -x, !flag, &v, *T, ?T
  | PrimaryExpression PrimaryEnd*

;; Prefix Expression - a bare prefix operator binds exactly ONE postfix
;; expression: the primary plus its tight (no-whitespace) calls and
;; dot-chains. Nested prefixes recurse: `**T` = `*(*(T))`, `?*T` = `?(*(T))`.
PrefixExpression ::= PrefixOperator Operand
PrefixOperator   ::= '-' | '!' | '~' | '&' | '&mut' | '*' | '?'

;; Primary Expression - Starting point of any expression
PrimaryExpression ::=
  | Atom
  | ParenExpression
  | ArrayExpression
  | CurlyBracketExpression
  | DotExpression
  | TemplateString

;; Primary End - Suffix operations that can follow a primary expression
PrimaryEnd ::=
  | FieldAccess           ;; obj.field or .variant
  | InfixOperator         ;; expr + expr
  | FunctionCall          ;; func(args), with no whitespace before '('
```

## Atoms

```abnf
;; Atoms - The smallest unit of expression
Atom ::= Literal | Identifier | Operator

;; Literals
Literal ::=
  | BooleanLiteral
  | NumberLiteral
  | StringLiteral
  | TemplateString
  | CharLiteral

BooleanLiteral ::= "true" | "false"

;; Number Literals — one number is ONE token.
;; Underscore separators are allowed in DECIMAL digits only; the
;; hex/binary/octal forms take bare digits.
NumberLiteral ::= IntegerLiteral | FloatLiteral

IntegerLiteral ::=
  | DecimalInteger
  | HexInteger
  | BinaryInteger
  | OctalInteger

DecimalInteger ::= Digit (Digit | '_')*
HexInteger     ::= '0' ('x' | 'X') HexDigit+
BinaryInteger  ::= '0' ('b' | 'B') ('0' | '1')+
OctalInteger   ::= '0' ('o' | 'O') OctalDigit+

;; A Float token needs a fractional part OR an exponent — the C/Rust/Go
;; rule: `1e5` is a Float (f64 100000.0). The '.' starts a fractional part
;; only when the next char is a digit: `1.foo` lexes as `1` `.` `foo`;
;; `1..2` as `1` `..` `2`.
FloatLiteral ::= Digit (Digit | '_')* '.' Digit (Digit | '_')* Exponent?
               | Digit (Digit | '_')* Exponent

Exponent     ::= ('e' | 'E') ('+' | '-')? Digit (Digit | '_')*
;; A sign with no digit (`1e+`) is NOT an exponent: the token stays the
;; Integer `1` and the `+` lexes as an operator.

Digit          ::= '0'..'9'
HexDigit       ::= '0'..'9' | 'a'..'f' | 'A'..'F'
OctalDigit     ::= '0'..'7'

;; String and Character Literals
;; A double-quoted string is ONE line only: a raw line break before the
;; closing quote is an "unterminated string literal" error (use a template).
;; Escapes are decoded at EVALUATION time; an unknown escape passes through
;; literally (backslash and all).
StringLiteral  ::= '"' StringChar* '"'
StringChar     ::= [^"\n\r\\] | EscapeSequence

EscapeSequence ::= '\\' AnyChar
;; Recognized escapes in a "" string:
;;   \n \t \r \\ \" \' \0 \b \f \v
;;   \uXXXX        — exactly four hex digits
;;   \u{X..XXXXXX} — one to six hex digits; the largest code point is 10FFFF,
;;                   surrogates rejected
;;   a \uXXXX high surrogate directly followed by a \uXXXX low surrogate
;;   combines into one astral code point (JSON's rule)

;; Template string (backtick) — the multiline literal. It may span lines,
;; and `${expr}` interpolates a Yo expression (nested braces are tracked;
;; the interpolation text is parsed by a sub-parse). A template is decoded
;; by the LEXER — that is the difference from the "" string, whose escapes
;; are decoded at evaluation.
TemplateString ::= '`' TemplateChar* '`'
;; TemplateChar ::= any char except an unescaped '`'
;; Recognized escapes: the "" list above, plus
;;   \` (literal backtick)   \$ (literal dollar — suppresses interpolation)
;; Interpolation ::= '${' Expression '}'
;;                | '${' Expression ':' FormatSpec '}'
;; FormatSpec    ::= one or more of [0-9A-Za-z] or . < > ^ + - # * _ = ~ ?
;; (no spaces, brackets or quotes — the spec walk can then never leave the
;; interpolation). `${expr:spec}` writes `expr` with `fmt` between the
;; template formatter's `spec_begin("<spec>")` and `spec_end`; a spec ending
;; in `?` writes it with `debug_fmt` under the spec before the `?`.
;; The peeled spec must then be exactly one instance of the format grammar
;; [[fill]align][+][#][0][width][.precision][kind] (align < > ^, kind x X b o):
;; it is checked at compile time, and a spec that does not fit is E0931.

CharLiteral ::= "'" (CharChar | EscapeSequence) "'"
;; The content must be exactly ONE character (or a backslash plus one
;; character): 'ab' is a lex error. The value is the character's code point, a
;; comptime_int: 'a' is 97. Recognized escapes: \n \t \r \\ \' \" \0 \a \b \f
;; \v; any other one is an error, \u included. A literal opened but hit by EOF
;; keeps its single character ('a at end of file is a valid char token).
CharChar ::= AnyCharExcept ("'" | '\\')
```

## Identifiers and Operators

```abnf
;; Identifier
;; Any code point U+00A0 and above may appear in an identifier (letter or
;; not), plus ASCII letters and `_`. There is NO trailing `!` or `?` —
;; `foo?` is the identifier `foo` followed by the operator `?`. The names `∀`
;; and `∃` are lex errors: the quantifiers are `forall(...)` and `exists(...)`.
Identifier ::= IdentifierStart IdentifierContinue*

IdentifierStart    ::= '_' | 'a'..'z' | 'A'..'Z' | Rune(≥ U+00A0)
IdentifierContinue ::= IdentifierStart | Digit
Digit              ::= '0'..'9'

;; Operators — Yo has a CLOSED operator set.
;; A run of operator characters is split greedily against the table below,
;; longest match first; a character where no table operator starts is a lex error.
;; So `**x` lexes as '*' '*' 'x' — there is no `**` token. New operators are
;; added to the compiler deliberately, like keywords.
;; `@`, `$` and `\` ARE operator characters (they begin a run) but appear in
;; no table, so any use is an "unknown operator" lex error.
Operator      ::= DotOperator | TableOperator

;; `.` gets its own TokenKind; the rest are Operator tokens. `#` and `...#`
;; are not tokens: a `#` is a lex error.
DotOperator   ::= '.' | '..' | '..=' | '...'

TableOperator ::= ;; three-character (matched first)
                  '==>'
                  ;; two-character (matched next)
                  '!=' | '&&' | '->' | '::' | ':=' | '<:' | '<<' | '<='
                | '==' | '=>' | '>=' | '>>' | '?=' | '||'
                  ;; one-character
                | '!' | '%' | '&' | '*' | '+' | '-' | '/'
                | ':' | '<' | '=' | '>' | '?' | '^' | '|' | '~'
                  ;; an '&' that ends its run and is directly followed by the
                  ;; word `mut` is one token with it
                | '&mut'

;; RESERVED operators — lexable but can never be bound or overloaded:
;; '=' ':=' '::' ':' '=>' '->' '<:' '?=' '&&' '||' '..' '..=' '...' '==>'
;; ('==>' is ghost-only implication: contract clauses / ghost bindings only)

;; There is NO backtick-infix form: a backtick always opens a template
;; string, so `a `add` b` is a syntax error.
```

### Reserved names

A binding cannot take a name the compiler resolves before it looks at any binding. Every binder is checked: `::`, `:=`, a typed `(x : T) = v`, a parameter (a closure's included), a closure capture entry, a labeled return, a pattern binding, a destructuring binding and an import rename. Such a binding is error E0407, whose help names the word and suggests a rename (`law_`); `yo fix` renames the binder and its uses when every use can be found in the file. The reserved names are:

- every builtin called by name: `consume`, `try`, `the`, `size_of`, `type_of`, `requires`, `ensures`, `old`, `law`, `ghost`, `forall`, `begin`, `tuple`, `array`, `struct`, `enum`, `trait`, `impl`, `import`, `match`, `cond`, `while`, `derive`, … (`yo explain E0407`), and the heads `if`, `for`, `return`, `break`, `continue` and `clone`;
- the builtin type names: `i8` `i16` `i32` `i64` `u8` `u16` `u32` `u64` `f32` `f64` `usize` `isize` `bool` `str` `unit` `never` `Type` `Trait` `Origin` `comptime_int` `comptime_str` `comptime_float`;
- `mut`, and the words reserved for verification builtins, `logic` and `lemma`;
- every name that starts with `__yo_`, the compiler's namespace.

The C interop type names (`int`, `char`, `short`, `long`, `void`, …) are not reserved: a binding of one shadows the type. Words that are keywords only in one position (`fn`, `generic`, `where`, `comptime`, `using`, `thread_local`, `export`, …), `assert`, `exists` and `panic` are ordinary names. A struct field, a method or a named argument may use any name: `p.law` and `P(law : 1)` are not bindings.

## Composite Expressions

```abnf
;; Parenthesized Expressions
;; Can be: grouping, unit value, tuple value, or tuple type.
;; Mixing `,` and `;` inside one (...) is a parse error.
ParenExpression ::=
  | '(' ')'                                           ;; Unit value ()
  | '(' Expression ')'                                ;; Grouping
  | '(' Expression (',' Expression)+ ','? ')'         ;; Tuple value (comma-separated)
  | '(' Expression (';' Expression)+ ';'? ')'         ;; Tuple type (semicolon-separated)

;; Array Expressions
;; Mixing `,` and `;` inside one [...] is a parse error.
ArrayExpression ::=
  | '[' ']'                                           ;; Empty array value
  | '[' Expression (',' Expression)* ','? ']'         ;; Array value (comma-separated)
  | '[' Expression ';' Expression ']'                 ;; Array type [T; N]
  | '[' Expression ']'                                ;; Slice type [T]

;; `[T]` is the unsized slice type `Slice(T)`, used behind a pointer: `&[T]`,
;; `&mut [T]`, `*[T]`. `[T;]` names no length and is a parse error. A one-element array value is
;; written with a trailing comma: `[expr,]`.

;; Curly Bracket Expressions
;; `.{ … }` builds a record, `{ names }` on a binding side picks fields, and
;; every other `{ … }` is a block. In expression position a bare brace group is
;; a block: `{ e }` yields `e`, `{ s; e }` yields `e`, `{ s; }` and `{}` yield
;; unit. A `,` or a `label : value` pair directly inside a bare expression
;; brace is E0007 (its repair inserts the dot). Binder positions (the left side
;; of `:=`, `::` and a destructuring `=`; a `match` arm's pattern and every
;; sub-pattern; a `for` element pattern; a closure's parameters and its
;; capture list) take a bare field list; a dot there is E0007.
RecordLiteral ::=                                     ;; expression position only
  | '.{' (Field (',' Field)* ','?)? '}'               ;; '.' and '{' adjacent
Block ::=
  | '{' '}'                                           ;; unit
  | '{' Expression '}'                                ;; yields Expression
  | '{' (Expression ';')+ Expression? '}'             ;; yields the last Expression, or unit after a trailing ';'
FieldList ::=                                         ;; binder position only
  | '{' (Binder (',' Binder)* ','?)? '}'

;; A record Field is a bare identifier (rewritten to `name : name`), a
;; `key : value` pair, or a borrow pun `&y` / `&mut y`. `.{ 1, 2 }` is an
;; error naming the tuple `(1, 2)`; a `...` in a record value is E0012.
Field ::= Identifier | Identifier ':' Expression | '&' Identifier | '&mut' Identifier
Binder ::= Identifier | 'mut' '(' Identifier ')' | Identifier ':' Pattern | '&' Identifier | '&mut' Identifier | '...'

;; `.{}` is the empty record, a zero-field struct VALUE; `{}` and `()` are
;; unit.

;; Dot Expression
;; Leading dot for enum variants or tagged unions
;; Example: .Some(value) or .Ok
DotExpression ::= '.' PrimaryExpression
```

## Function Calls and Operators

```abnf
;; Field Access
;; The dot must be tight on BOTH sides, with ONE exception: a dot that
;; starts a new line continues the expression (method chaining across
;; lines). A line ENDING in a dot is an error.
FieldAccess ::= Expression '.' PrimaryExpression

;; Infix Operator
;; Yo has no operator precedence. A chain of the SAME operator is
;; left-associative at ANY operand count; adjacent DIFFERENT operators
;; require explicit parentheses. A parenthesized RIGHT operand keeps its
;; grouping: 20 - (5 - 4) - 3 is (20 - (5 - 4)) - 3, never re-associated.
InfixOperator ::=
  | Whitespace* Operator Whitespace* Expression       ;; Regular infix: a + b

;; Function Call
;; Calls must use parentheses, and there must be no whitespace before '('.
;; A trailing comma before ')' is NOT allowed in an argument list.
FunctionCall ::=
  | Expression '(' ArgumentList ')'                   ;; func(arg1, arg2)

ArgumentList ::= [Expression (',' Expression)*]
```

## Function Signatures and Parameter Modifiers

A parameter is `label : Type`. The label is optionally wrapped by the
modifier call `comptime`, and the type is optionally
prefixed by a borrow sigil, `&` or `&mut`:

```abnf
Parameter ::= ParameterLabel ':' ParameterType
ParameterLabel ::=
  | Identifier                  ;; by value, or borrowed when the type carries a sigil
  | 'comptime' '(' Identifier ')' ;; compile-time-only parameter
ParameterType ::=
  | Type                        ;; by value: copied (Copy) or moved
  | '&' Type                    ;; read-only borrow of the caller's value
  | '&mut' Type                 ;; exclusive borrow of a caller place (writes land there)
```

`&mut` is one token. The same `ParameterType` is used by a receiver
(`self : &Self`, `self : &mut Self`), a compile-time parameter
(`comptime(x) : &T`), an annotated closure parameter (`(v : &T) => ...`) and a
labeled `Fn(...)` / `fn(...)` slot, including inside `Impl(...)` and `Dyn(...)`
(`Fn(v : &T) -> R`). A function-type slot always needs its label: `Fn(&T)` is
not accepted.

```yo
swap :: (fn(a : &mut i32, b : &mut i32) -> unit)({ ... });
take :: (fn(victim : Holder) -> unit)({ ... });
```

A local borrow binds a name to a place, and a re-point moves an existing
borrow to another place:

```abnf
BorrowPlace ::=
  | '&' Place                   ;; read-only
  | '&mut' Place                ;; exclusive
LocalBorrow ::=
  | Identifier ':=' BorrowPlace                            ;; y := &mut place;
  | '(' Identifier ':' ('&' | '&mut') Type ')' '=' BorrowPlace ;; (y : &T) = &place;
RePoint ::= Identifier '=' BorrowPlace                     ;; cur = &mut n.next;
```

`cur = &mut place` re-points `cur`, and `cur.* = v` writes `v` through the
borrow into the lent place. A `cur = v` with a value on the right is E0926.

A closure's capture list and the borrowed `for` use the same sigils:

```abnf
CaptureEntry ::=
  | Identifier                  ;; by value: { x }
  | Identifier ':' Expression   ;; by value: { n : s.len() }
  | Identifier ':' BorrowPlace  ;; borrow: { name : &s, z : &mut w }
  | '&' Identifier              ;; pun of y : &y
  | '&mut' Identifier           ;; pun of z : &mut z
BorrowedFor ::= 'for' '(' BorrowPlace ',' ClosureLiteral ')' ;; for(&mut xs, x => ...)
```

Placement rules for `&` and `&mut`:

- In a slot they are a **mode**: they prefix a parameter's type and a local
  borrow's place. Where a type stands on its own (`T :: &i32`, `Option(&T)`, a
  struct field `f : &T`) they make a **reference type**; `&(&T)` is a
  reference to a reference, written `& &T` in a slot, and `&r` on a reference
  binding `r` is one. A struct, an enum, a tuple, an array or an `ArrayList`
  holds references; another collection or a counted handle over a reference
  (`HashMap(K, &T)`, `Rc(&T)`) is an error.
- The two-argument form `&(T, p)` / `&mut(T, p)` is an **origin-qualified
  reference**: as a parameter's type, `x : &(T, p)` is
  `x : &T` whose origin is `p`, an origin parameter declared with
  `generic(p : Origin)`, or a union `(p, q)` of them. The second argument is
  read by its kind: a type there is an error (a reference to a tuple
  is `&Tuple(A, B)`). As a projection's result type, `-> &(T, o)` names the
  origin the result borrows from: an origin parameter, a reference
  parameter's place (`-> &(T, xs)`), or a union of them; a by-value
  parameter there is E0912. In value position `&(a, b)` stays the
  operator-call form of `a & b`.
- In **return-type position** (`-> &T`, `-> &mut T`, `-> (name : &mut T)`)
  they declare a **projection**: the body yields a place written
  with the result's sigil (`&self.a`, `&mut self.rows(i)`), or a reference
  binding (`x` for `x : &T`, the result is a reference slot), rooted at one of
  the function's borrow parameters. A projection is reached through the
  subscript (`x(i)`) or called directly (`t.index(i)`), whose result is the
  place: an operand, a receiver, a borrow argument, a local borrow
  (`r := t.index(i)`) and, for `&mut`, the left of `=`
  ([TRAITS.md](./TRAITS.md#projections)).
- `mut` is a reserved word: a binding or parameter named `mut` is an error.
- See [OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md) for the semantics.

At a call, a borrowed argument carries a marker that matches the parameter:

```abnf
BorrowArgument ::=
  | '&' Expression              ;; lends to a '&T' parameter: show(&s)
  | '&mut' Expression           ;; lends to a '&mut T' parameter: swap(&mut x, &mut y)
```

`&x` is only a borrow: this marker, a local borrow, a capture entry, the source
of a borrowed `for`, the scrutinee of a `match`, or an element of a tuple or a
field whose type holds a reference. A raw pointer is `addr_of(x)` (unsafe code);
a `&x` anywhere else, or passed to a raw-pointer parameter or to a by-value one
whose type is no reference, is an error naming `addr_of(x)` (and `x` /
`x.clone()` for a by-value parameter).

## Comments and Whitespace

```abnf
;; Whitespace — exactly these three; '\n' stands for each LF or CR LF of the
;; file ("Source Text")
Whitespace ::= ' ' | '\t' | '\n'

;; Comments — the `///` and `/**` (and `//!` / `/*!`) forms are doc
;; comments, extracted by `yo doc`.
SingleLineComment    ::= '//' [^\n]* '\n'?
DocLineComment       ::= '///' [^\n]* '\n'?     ;; but '////' is a PLAIN comment
InnerDocLineComment  ::= '//!' [^\n]* '\n'?
MultiLineComment     ::= '/*' (MultiLineComment | [^*] | '*' [^/])* '*/'
DocBlockComment      ::= '/**' MultiLineComment '*/'   ;; but '/**/' is PLAIN
InnerDocBlockComment ::= '/*!' MultiLineComment '*/'
;; Note: Multi-line comments support nesting

;; Token Separators
Separator ::= ',' | ';'
```

## Parsing Rules

### Whitespace Sensitivity

1. **Field access** (`.`): No whitespace allowed before or after the dot,
   EXCEPT a dot at the start of a line, which continues the expression
   (method chaining across lines):

   - Valid: `obj.field`, `person.name`
   - Invalid: `obj . field`, `obj .field`
   - Valid (chaining):

   ```yo ignore
   n := list
     .len()
     .to_string();
   ```

   - Invalid: a line ending in a dot (`list.` at end of line, `.len()` on
     the next)

2. **Function calls**: Calls require immediate parentheses

   - Valid: `func(arg1, arg2)`
   - Invalid: `func (arg1, arg2)` or `func arg1, arg2`
   - Control-flow keywords are calls: write `return(value)` or `return()`
   - Prefix operators (`-` `!` `~` `&` `*` `?`) bind exactly ONE postfix expression: `-1`, `!ready`, `&x`, `?*T`, and `3 - -3` are valid; an INFIX operand still needs parens (`-(1 + 2)`), and the parenthesized call form (`-(x)`) is unchanged

3. **Infix operators**: no precedence
   - A chain of the same operator is left-associative at ANY operand count: `a + b + c` ⇒ `(a + b) + c`, `20 - 5 - 4 - 3` ⇒ `(((20 - 5) - 4) - 3)`
   - A parenthesized right operand keeps its grouping: `20 - (5 - 4) - 3` is `(20 - (5 - 4)) - 3`
   - Adjacent different operators require explicit parentheses: `a + b * c` is an error; write `(a + b) * c` or `a + (b * c)`
   - The error (E0003) names the grouping when the mix has only one: `x := 1 + 2` adds "Wrap the right-hand side in parentheses: name := (1 + 2).", `x : i32 = 5` adds "Parenthesize the annotated binding: (name : Type) = value.", `x : i32 => x` adds "Parenthesize the annotated parameter: (name : Type) => body.", and `n <= i32(1) => v` adds "Parenthesize the whole condition: (condition) => value." A mix with two real groupings (`a + b * c`) gets no hint
   - Standard infix: `a + b`

4. **`if(...)` is sugar**: `if` calls are desugared to `cond(...)` at parse
   time (`desugar_program_if_calls` in `src/expr.yo`); a call the desugar
   leaves alone (odd arity, mismatched labels) is an error.

### Separator Semantics

1. **Comma (`,`)**: Creates array literals, tuple values, or record literals

   - In `[]`: array literal
   - In `()`: tuple value
   - In `.{}`: record literal (anonymous struct); in a binder's `{}`, a field list

2. **Semicolon (`;`)**: Creates type expressions or begin blocks
   - In `()`: tuple type
   - In `[]`: array type `[T; N]`
   - In `{}`: begin block (sequence of statements)

### Special Cases

1. **Empty constructs**:

   - `()` - unit value
   - `[]` - empty array
   - `.{}` - empty record
   - `{}` - empty block (unit)

2. **Shorthand record syntax**:

   - `.{ x, y }` desugars to `_( x: x, y: y )`
   - Identifiers without colons use their name as both key and value

3. **Leading dot**:
   - `.Something` is sugar for enum variants or tagged unions
   - Can be used with or without arguments: `.Ok(value)` or `.None`
