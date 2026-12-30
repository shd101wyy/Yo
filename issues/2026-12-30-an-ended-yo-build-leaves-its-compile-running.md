# A `yo build` that is ended by `kill` leaves its compile running

**Severity:** S3

`kill <pid>` of `yo build --watch` while a round compiles ends the watch and the round, and the
compile goes on to its end:

```
2842581 2842569 yo build --watch          (the watch)
2848415 2842581 yo build                  (the round)
2849155 2848415 yo compile --emit-deps …
== TERM to the watch, one second later
2849155       1 yo compile --emit-deps …
```

It writes its artifact into `yo-out/` after the command has ended, and uses memory and a core until then. It
is the same where a round is a copy of the watch (`src/build-copies.yo`). Ctrl-C is not affected:
the terminal sends its signal to every process of the group.

## Cause

The watch passes a signal on to its round (`_end_watch_round`, `src/cli.yo`). The round is a
`yo build`, which has no handler: it dies and tells its compiles nothing.

## Fix

`yo build` catches SIGHUP, SIGINT and SIGTERM as the watch does, and passes them on to each
compile that runs.
