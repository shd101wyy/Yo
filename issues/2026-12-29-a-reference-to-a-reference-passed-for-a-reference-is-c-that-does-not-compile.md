# A reference to a reference passed for a reference is C that does not compile

**Severity:** S2

`yo check` accepts the program, and the C compiler refuses its C. Seen with v0.2.93 and with develop at v0.2.96.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
is_long :: (fn(p : &String) -> bool)(p.len() > usize(2));
main :: (fn() -> unit)({
  s := String.from("abc");
  a := &s;
  b := &a;
  println(is_long(b).to_string());
});
export(main);
```

```
error: passing 'const __yo_t_4885499487830624282 *' to parameter of incompatible type '__yo_t_4885499487830624282'
```

It is met in practice through `filter` over borrowed items, whose closure gets a `&&String`: `xs.iter().filter(k => is_long(k)).count()`. With `is_long(k.*)` the C compiles.

## Root cause

Not looked into. The argument's type `&&String` is accepted where the parameter is `&String`, and the call passes the outer reference without reading through it. Either the call has to emit the read (`*b`), or the evaluator has to refuse the argument.
