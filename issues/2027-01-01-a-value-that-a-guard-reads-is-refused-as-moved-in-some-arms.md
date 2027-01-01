# A value that a guard reads is refused as moved in some arms

**Severity:** S2: a valid program is refused (E0907).

**Found:** 2027-01-01, by `scripts/program-fuzz.py` (seed 2036). v0.2.97 has it too.

```yo
Tok :: struct(v : i32);
impl(Tok, Drop(drop : (fn(self : &mut Self) -> unit)(())));
Sh :: enum(Line(n : i32), Dot);
lend :: (fn(t : &Tok) -> i32)(t.v);
take :: (fn(t : Tok) -> i32)(t.v);
f :: (fn(a : i32) -> i32)({
  t := Tok(v : a);
  if(match(Sh.Line(a), (.Line(_) && (lend(&t) > i32(1))) => true, _ => false), {
    _ := take(t);
  });
  a
});
```

```
error[E0907]: Variable "t" is moved in some arms but not in others, so where they meet it would be dropped on some paths only:
```

## Workaround

Read the value in front of the `match` (`long := (lend(&t) > i32(1));`) and name the result in the guard.

## Cause

Where one arm moves a value and another keeps it, the drop goes to the end of the arm that keeps it. That is left out, with E0907, when a `match` pattern in the branch binds the same name, because the drop would then name the binding. `_pattern_binds_name` (`src/evaluator/utils.yo`) looked for the name in the whole of `(pattern && (guard))`, so a guard that read the value counted as a pattern that binds it.
