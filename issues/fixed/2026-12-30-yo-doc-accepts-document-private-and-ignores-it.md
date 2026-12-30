# `yo doc --document-private` is parsed, threaded, and never read

**Severity:** S3 — a documented option is accepted and changes nothing, so a user believes private items are in the output.

**Status:** fixed 2026-12-30 (v0.2.98): the option and `build.doc`'s field `include_private` are removed. Found 2026-09-14 and kept as a
design question until 2026-12-30, when it was ruled a bug: it works, or it goes. Making it work is not small: a definition that is not
exported never reaches the documentation builder, and what "private" covers (methods, trait members) is not decided. `yo doc
--document-private` is now `doc: unknown option '--document-private'`, and `tests/cli-cases/doc-document-private-is-unknown` holds that.

The rest of this record is as it was written; the paths in it are of 2026-09.

## The flag does nothing

`--document-private` is advertised in `yo doc --help`, in both languages:

```
--document-private        Include underscore-private items
--document-private        包含下划线私有的条目
```

It is parsed (`src/main.yo:5167`), stored (`src/main.yo:5168`), placed in the
config (`src/main.yo:5233`), declared on the type (`src/doc_command.yo:42`) and
forwarded by the build runner (`src/build_runner.yo:2259`) — and then **nothing
reads it**. `grep -rn 'include_private' src` returns only the assignment sites;
there is not one use in `src/doc/`. So the flag is inert in both directions:
passing it changes nothing, and omitting it hides nothing.

This is the "exported but never called" shape — a complete-looking mechanism
whose last link is missing, with every gate green because nothing tests the
behaviour the flag names.

## What actually happens today

Underscore-private items are absent from generated docs, but not because they
are filtered. The doc model is built from a module's evaluated fields, and a
helper like `std/string`'s `_is_whitespace_byte` is never exported, so it does
not reach the builder at all. The observable behaviour therefore *resembles*
`--document-private=false` by accident, which is why the dead flag went
unnoticed: the default looks implemented.

An exported-but-underscore-named item — `_helper` in a module that exports it —
is documented today regardless of the flag. That is the case where the
difference is visible.

## Why it was not fixed alongside the temps leak

They are unrelated defects that happen to meet in `build_doc_module`. The temps
fix answers "is this name compiler-generated", which has one correct answer.
This flag asks "should underscore-private API be documented", which is a policy
question needing a decision first:

- does underscore-privacy mean one leading underscore, and what about `__`?
- does the flag apply to methods and trait members, not only module fields?
- when it is off, should the items vanish or render marked-private?

`is_compiler_internal_field_name` deliberately does NOT swallow `_helper`
(tested), so it leaves this decision open rather than quietly taking it.

## Fixing it

Either implement the filter in `build_doc_module` gated on the config, or
remove the flag and its help text. Whichever is chosen, the gate must be a test
that passes the flag BOTH ways and asserts the output differs — the absence of
such a test is the whole reason a dead flag survived being threaded through
five files.

---

## Recommendation (agent triage, 2026-09-28; adopted 2026-12-30)

Remove the flag — delete `--document-private` and its bilingual help text —
rather than implement it. Today's output already omits underscore-private items
for an unrelated reason (unexported names never reach the builder), the policy
questions the doc lists (one underscore or two? methods and trait members?
vanish vs render-marked-private?) have no consumer, and a dead advertised flag
is strictly worse than none — the doc's own "exported but never called"
hazard. If private-item documentation is ever wanted, reintroduce it WITH the
both-ways test the doc prescribes (pass the flag both ways, assert the output
differs) so a dead flag cannot survive threading through five files again.
