# The warnings of a path dependency are shown to its user

**Severity:** S3

An unused variable in a path dependency is reported by a build of the package
that depends on it. The unused-import warning is not: it covers only the modules
whose nearest manifest is the target's.

## Cause

`take_user_warnings` (`src/diagnostics.yo`) drops the warnings under std and
under the store, and keeps all others. It does not know which package a module
belongs to.

## Open

Whether the other warnings should follow the rule of the unused-import warning.
The two filters need the package of a warning's file, which `diagnostics.yo`
does not have.
