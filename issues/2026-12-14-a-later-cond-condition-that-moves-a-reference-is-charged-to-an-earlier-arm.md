# A later `cond` condition that moves a `&mut` is charged to an earlier arm that yields it

**Severity:** S3. A false E0901 on a valid program; nothing unsound is accepted. Reproduces on the v0.2.88 seed and on `v0289/armref` (`fb6b20454`).

Found 2026-12-14 by the second reader of `v0289/armref`'s F-A fix (probe `q04`).

## Reproducer

`issues/repros/2026-12-14-cond-later-head-moves-first-arm-leaf/fixme.yo`:

```yo
S :: struct(n : i32);
take :: (fn(generic(T : Type), v : T) -> unit)(());
take_bool :: (fn(generic(T : Type), v : T) -> bool)(true);
f :: (fn(h : &mut S, h2 : &mut S, h3 : &mut S, c : bool) -> unit)({
  t := cond(c => h, take_bool(h) => h2, true => h3);
  t.n = i32(1);
});
export(f);
```

```text
error[E0901]: use of moved value: `h`
  --> fixme.yo:5:18
  |
5 |   t := cond(c => h, take_bool(h) => h2, true => h3);
  |                  ^
note: value moved here
  --> fixme.yo:5:31
```

Rust accepts the same shape (`if c { h } else if take_bool(h) { h2 } else { h3 }`): `h` moves once on each path, into `t` on the first and into `take_bool` on the others.

## Root cause

Not established. The second arm's condition is evaluated only on the paths where the first condition is false, so its move is not on the first arm's path; the checker charges it to the first arm's leaf as if the condition ran before every arm (the condition's move is recorded in the state the earlier arm's leaf is judged against, rather than joined per path as an arm body's move is).

## Tests

None yet: the fix adds the reproducer as a positive case to `tests/origins/reference-read-rule.test.yo`, with a negative twin that uses `h` after the `cond`.
