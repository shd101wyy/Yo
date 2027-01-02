# A log sink that holds an `Rc` runs on every thread

**Severity:** S1: a data race on a reference count in a program without `unsafe`.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
S :: struct(n : Rc(Cell(i32)));
impl(S, log.Sink(write_line : (fn(self : &mut Self, level : log.Level, target : &str, msg : &str) -> unit)({
  _k := Rc.clone(self.n);
})));
// main keeps its own handle on `n`, and clones it while another thread logs
log.set_sink(dyn(Box.new(S(n : Rc.clone(n)))));
```

```text
WARNING: ThreadSanitizer: data race
  Write of size 4 at ... by main thread
  Previous write of size 4 at ... by thread T1 (mutexes: write M0)
```

## Root cause

The sink is a global of `std/log`, and the log's own lock orders the calls of it. That lock says nothing about what the sink shares with its installer. `set_sink` took a `Box(Dyn(Sink))`, whose type does not ask for `Send`.

## Fix

`set_sink(sink : Box(Dyn(Sink, Send)))`. A sink shares its records through an `Arc`.

Test: `tests/log-sink-env.test.yo` (`_a_sink_with_an_rc`).
