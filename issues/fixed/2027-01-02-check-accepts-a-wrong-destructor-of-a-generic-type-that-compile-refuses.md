# `yo check` accepts a wrong destructor of a generic type that `yo compile` refuses

**Severity:** S2: `yo check` passes a program with a use after free in it. `yo compile` refuses it, so no wrong code runs.

**Fixed:** v0.2.100. Programs: `tests/origins/unsound/generic-drop-*.yo` and `type-constructor-*.yo`, each with its right twin.

**Found:** 2027-01-02, by a reading of the borrow pass. The second part is a regression of v0.2.100: v0.2.99 refuses the program.

```yo ignore
Holder :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(generic(T : Type), Holder(T), Drop(drop : (fn(self : &mut Self) -> unit)({
  mut(text) := String.from("a text that is long enough to be on the heap");
  seen := text.as_str();
  text = String.from("x");
  println(seen);
})));
main :: (fn() -> unit)({
  _h := Holder(i32)(value : i32(1));
});
```

The second part is the same body in a method of `impl(Made, …)`, where `Made` is declared in the body of a type constructor with a `comptime(T) : Type` parameter.

## Root cause

1. A generic body is judged in its instances, and a call asks for one. Nothing writes the call of a `drop`: codegen asks for the instance (`collect_dispose_methods`), and `yo check` has no codegen.
2. The hook that judges a body (`yir_body_evaluated`) skipped, under `check` alone, each body that is evaluated during a compile-time execution. The methods in a type constructor's body are evaluated there, and they are bodies of the program. The tree checker, which is gone, refused them.

## Fix

1. `src/evaluator/values/drop-glue.yo`: the lowering notes the types of the values in each judged body, and the end of the program's evaluation evaluates the destructor of each, until no body adds one. Codegen asks the same predicate for its glue.
2. The skip is for a body that a compile-time call executes, and no longer for all that is evaluated meanwhile.
