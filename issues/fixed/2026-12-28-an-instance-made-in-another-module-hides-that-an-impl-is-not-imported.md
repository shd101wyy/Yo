# An instance made in another module hides that an impl is not imported

**Severity:** S2: a module that does not import the `impl` it needs is accepted or rejected depending on which file was evaluated first

**Status:** fixed for v0.2.97: an impl may no longer stand in a third module (E0642, `plans/reference/TRAIT_COHERENCE.md`, "Where an impl
stands"), so the program below is refused at `impl-c.yo`. Test: `tests/cli-cases/check-impl-in-a-third-module`. Found 2026-12-28 with the compiler of #2862, while the ownership rule of `plans/backlog/PROJECT_IMAGE.md` §4 was checked.

## Reproducer

`trait-a.yo` has the trait and a generic function, `type-b.yo` the type, `impl-c.yo` the impl:

```yo ignore
// trait-a.yo
Shown :: trait(shown : (fn(self : &Self) -> i32));
show_twice :: (fn(generic(T : Type), x : &T, where(T <: Shown)) -> i32)(x.shown() + x.shown());
export(Shown, show_twice);
// type-b.yo
Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);
export(Point);
// impl-c.yo
{ Shown } :: import("./trait-a.yo");
{ Point } :: import("./type-b.yo");
impl(Point, Shown(shown : (fn(self : &Self) -> i32)(self.x + self.y)));
c_loaded :: i32(1);
export(c_loaded);
```

`l.yo` imports the impl and calls the function. `k.yo` calls it for the same type and does **not** import the impl:

```yo ignore
// l.yo
{ show_twice } :: import("./trait-a.yo");
{ Point } :: import("./type-b.yo");
{ c_loaded } :: import("./impl-c.yo");
use_l :: (fn() -> i32)(show_twice(&Point(x : i32(1), y : i32(1))) + c_loaded);
export(use_l);
// k.yo
{ show_twice } :: import("./trait-a.yo");
{ Point } :: import("./type-b.yo");
use_it :: (fn() -> i32)(show_twice(&Point(x : i32(4), y : i32(5))));
export(use_it);
```

| Checked | Verdict on `k.yo` |
| --- | --- |
| `k.yo` alone | E0602, "Type Point does not implement required trait Shown" |
| a program that imports `k.yo`, then `l.yo` | rejected |
| a program that imports `impl-c.yo`, then `k.yo` | E0610, "No method "shown" on Point", in the body of `show_twice` |
| a program that imports `l.yo`, then `k.yo` | **accepted** |

`docs/en-US/MODULES.md` ("Trait impls are visible through your imports") says that a file's verdict is the same alone and beside its
siblings (registry: `YO_DESIGN.impl-visibility`).

## Cause

Not traced in the code. From the table: once `l.yo` has made the instance `show_twice(Point)`, the call in `k.yo` seems to be answered by it
without asking whether the impl is visible from `k.yo`. The third row says that the bound itself is not held to the imports either:
only the method search inside the body is.

## Why it matters beyond the verdict

A build after an edit drops the changed module and what imports it. Here `k.yo` depends on `impl-c.yo` with no import between them, so an
edit of the impl leaves `k.yo` standing (`build --watch` today, the project image later).
