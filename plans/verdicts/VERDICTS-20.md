# VERDICTS-20 — V5 part B: receiver shapes for std's L types

**Binding, 2026-11-05.** Read against develop `5aa0e1800`, `origin/vbd/v5-part-b:plans/handover/V5_PART_B_CLASSIFICATION.md`, `plans/backlog/REFERENCES_AND_ORIGINS.md` O2/O3, and the std files named below.

## A. The one rule behind every group

A `&mut Self -> &mut Self` chaining form is not available to Yo and must not be offered beside the consuming one:

- A temporary cannot be lent `&mut`: "a temporary cannot go to a `&mut T` parameter, which needs a place" (`plans/VALUES_BY_DEFAULT.md` ~L2491; decision 47 adds that the root must be `mut`-marked). `Command.new(p).arg(a)` has no place to lend.
- Even on a named `mut(cmd)`, `cmd.arg(a).arg(b)` would be a projection whose result carries `cmd`'s place (O3 return rule), so `c := cmd.arg(a)` yields a reference, never a `Command`. The projection form exists in std only for `index_mut`/`walk_elem` (`std/collections/array_list.yo:924,1216`), where a reference IS the answer.

So: a chain consumes and returns (`self : Self -> Self`); an in-place edit lends (`self : &mut Self -> unit`); a finaliser consumes. One shape per method, as `src/lsp/protocol.yo`'s `JsonObjBuilder.put` already does on the branch.

## 1. Digest — confirmed, with four details

- `update : fn(self : &mut Self, data : &ArrayList(u8)) -> unit`; `finish : fn(self : Self) -> Array(u8, N)`; `finish_bytes : fn(self : Self) -> ArrayList(u8)`; the `finish_hex` default becomes `(self -> hex.encode(Self.finish_bytes(self)))` by value. Same in `Sha512`, `Sha1`, `Md5`.
- **Do not `derive(Sha256, Copy, Clone)`.** The state is four plain arrays (`std/crypto/sha256.yo:175-182`) and would qualify; a `Copy` hasher makes `finish(self)` meaningless. Move-only is the whole point: a second `finish` is E0901. Derive `Clone` only if a test needs to fork a prefix state (none does today).
- The Stability notes close: delete the "finish_bytes does not CONSUME" paragraph (`std/crypto/digest.yo:11-24`) and `sha256.yo:17-20`'s "which is canonical is not settled" (inherent `finish` is canonical; `finish_bytes` is the trait's allocating form). Still no `reset`.
- `std/crypto/hmac.yo:43,53-55` rewrite as `mut(h) := (D <: Digest).new(); (D <: Digest).update(&mut h, &ikey); … (D <: Digest).finish_bytes(h)`. `tests/crypto/digest.test.yo:62-73,80` lose their `.update(…).update(…)` chains: statement form or the one-shots (`sha256`, `sha256_hex`). No chaining `update` survives anywhere; `sha256.yo:204`'s doc line goes.

## 2. Builders — confirmed, one amendment

`fn(self : Self, …) -> Self` for `Command.arg/args/env/env_clear/current_dir/stdin/stdout/stderr` (`std/process/command.yo:202-272`), `FetchOptions.with_*` (`client.yo:107-132`), `HttpRequest.header/with_body` (`http.yo:229-234`), `HttpResponse.header/with_body` (`http.yo:500-505`), `HttpServer.with_max_request_bytes` (`server.yo:83`). Statement position is `cmd = cmd.arg(x)` on a `mut(cmd)` binding; `Command.spawn/status/output` keep `self : &Self`. No renames: `header` beside `set_header` is `http::request::Builder` beside `headers_mut()`, and both spellings stay on `HttpRequest`/`HttpResponse`.

**Amend `ArgParser.add_subcommand`** (`std/cli/arg_parser.yo:229-235`). It returns the sub it also stores; as a value that forks. The return-a-`&mut`-element projection would work but makes a config API lending. Take clap's shape instead: `add_subcommand : fn(self : &mut Self, sub : ArgParser) -> unit`, the sub built first with `ArgParser.new(name, desc)` and its own `add_flag/…`. It joins group 3, so `ArgParser` is uniformly a mutator type (its `add_flag/add_option/add_positional` already return `unit`). `tests/cli/arg_parser.test.yo:85,104,124,138-139` invert to build-then-add.

## 3. Mutators — confirmed

`self : &mut Self` for `Url.set_*` (`url/index.yo:619-739`), `HttpRequest.set_*` (`http.yo:241-250`), `HttpResponse.set_header`, `ArgParser.add_*`, `Rng.next_*/range/range_inclusive` (`rand.yo:121-160`; `with_stream` needs `mut(r)`), `Interval.tick` (`sleep.yo:112`; the write precedes `io.async`, so the future borrows nothing), `ErrorChain.next`, `RegexMatchIter.next`. Callers write `mut(u) := Url.parse(…)`.

One structural fix: `ParsedArgs._subcommand_args : Option(Self)` (`arg_parser.yo:87`) is infinite by value; it becomes `Option(Box(ParsedArgs))`, and `get_subcommand_args` (`:132`) returns `Option(&ParsedArgs)` instead of a handle copy.

## 4. What stays S: `HttpServer` (the table's one misclassification)

`tests/http/server.test.yo:233-238` and `http_limits.test.yo:80-235` call `server.stop()` INSIDE the handler while `io.spawn(server.serve(…))` runs on the same server. With values, `serve(self : &Self)` in a spawn is E0909 (O4), and `stop(self : &mut Self)` under a live `serve` borrow is E0911. That is §C's "two owners that outlive each other's calls": S. Shape: `HttpServer :: struct(listener : Rc(TcpListener), max_request_bytes : usize, stopped : Rc(RefCell(bool)))` with `derive(HttpServer, Clone)`; `serve`/`serve_once` take `self : Self` (the task owns it), `stop(self : &Self)` writes the cell, `with_max_request_bytes` consumes before `serve`, and callers keep a `server.clone()` for `stop`/`local_addr`/`close`. Correct the `std/` table row and record the reason. Everything else in the three groups is L; nothing becomes `Rc(RefCell(S))`.

## 5. Release and tooling

- **Land in v0.2.76**, not later: the ref-declaration migration is that release's only must-have (schedule §5f decision 29), and README stage 2 must run against the final std shapes. Stacked after the src PR as proposed.
- **No `--migrate` mode.** `--migrate mut-bindings` (`src/main.yo:4647`) already marks a local written after definition; confirm it counts a `&mut Self` receiver call as a write and, if not, extend it in this PR — that is the whole group-3 burden on users (44 `Url.parse` sites in tests).
- **One per-diagnostic repair: E0917** (`E_IMMUTABLE_BINDING_WRITE`): wrap the named binding in `mut(…)`. Lexical, unambiguous, and survives the v0.2.77 retirement.
- **No repair for E0901 on a consumed builder.** `cmd.arg(x);` then `cmd` is a use after move; rewriting it to `cmd = cmd.arg(x)` guesses intent. Add a help line to E0901's registry entry instead: "the receiver was consumed by a builder; write `x = x.m(…)`".
