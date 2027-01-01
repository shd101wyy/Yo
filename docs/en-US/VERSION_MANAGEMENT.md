# Version Management

Yo supports per-project version pinning through a `.yo-version` file, similar to `.nvmrc` (Node.js) or `.python-version` (Python). This keeps builds reproducible across machines.

## Quick Start

```bash
# Pin your project to the current Yo version
yo version pin

# Pin to a specific version
yo version pin 0.2.4

# Show current version and pinned version
yo version

# Install a specific version (without pinning)
yo version install 0.2.9

# List locally cached versions
yo version list

# List all published releases
yo version list --remote

# Compare this yo with the newest release
yo version check

# Install the newest release as the default yo
yo upgrade
```

## `.yo-version` File

The `.yo-version` file contains a single line with a semver version number:

```
0.2.9
```

The `v` prefix is optional and automatically stripped:

```
v0.1.14
```

### File Discovery

When you run any `yo` command, the CLI searches for `.yo-version` starting from the current working directory and walking up the directory tree — the same behavior as `.nvmrc` or `.python-version`. The first file found is used.

```
my-project/
├── .yo-version      ← found here
├── build.yo
├── src/
│   └── main.yo      ← running `yo compile src/main.yo` from here
└── tests/
    └── test.test.yo
```

### Automatic Version Dispatch

When a `.yo-version` file specifies a version different from the currently installed one, the `yo` CLI automatically:

1. Downloads and caches the specified version (if not already cached)
2. Re-dispatches the command to the cached version

This happens transparently — you don't need to manually switch versions.

## Commands

### `yo version`

Display the current Yo version and any pinned version:

```
$ yo version
Yo 0.2.9
.yo-version: 0.2.4 (current: 0.2.9)
```

### `yo version pin [version]`

Create or update the `.yo-version` file. Without a version argument, pins to the currently installed version:

```bash
yo version pin           # pins to current version (e.g., 0.2.9)
yo version pin 0.2.4    # pins to specific version
```

The specified version is validated against the published GitHub releases before writing.

### `yo version install <version>`

Download and cache a specific version without pinning:

```bash
yo version install 0.2.9
```

This is useful for pre-fetching versions before switching projects.

### `yo version list [--remote]`

List cached versions:

```
$ yo version list
Cached versions:
  0.2.4
  0.2.9
```

With `--remote`, list every published release. The list is the repository's
`vX.Y.Z` tags, read with `git ls-remote --tags` (so it needs `git`); the GitHub
REST API is not used, because its 60 anonymous requests an hour per address
run out on shared networks and CI:

```
$ yo version list --remote
Available releases:
  0.0.2
  0.0.3
  ...
  0.2.9
```

### `yo version clean [version]`

Remove cached versions:

```bash
yo version clean 0.2.4   # remove specific version
yo version clean           # remove ALL cached versions
```

### `yo version check [--offline]`

Ask GitHub now for the newest release and compare it with the running `yo` and
the project's pin:

```
$ yo version check
yo 0.2.83 (this binary)
Latest release: v0.2.85 (checked 2026-12-02T09:14:03Z) https://github.com/shd101wyy/Yo/releases/tag/v0.2.85
An update is available: run `yo upgrade`.
This project pins 0.2.83 in .yo-version, and the pin wins here: run `yo version pin 0.2.85` to move it.
Update notice: on
```

It exits 0 whatever the answer, and 1 only when the release cannot be reached.
`--offline` prints the last recorded answer (`<cache>/latest.json`) without
asking. The last line says whether the update notice is on, and if not, why.

## `yo upgrade`

`yo upgrade` installs the newest release and makes it the default `yo`, the
same way the install script does: the bundle goes to
`<prefix>/lib/yo/v<version>/` and `<prefix>/bin/yo` (the `yo.cmd` shim on
Windows) is pointed at it. The previous version stays installed beside it.

- Only a `yo` that the install script installed is replaced. A `yo` from a
  package manager, a source build or the version cache is left alone, and
  `yo upgrade` says how to install the release instead (the install script, or
  `yo version install <version>` plus `yo version pin <version>`).
- A `<prefix>/bin/yo` that is a regular file rather than the script's symlink
  is not overwritten.
- A project's `.yo-version` pin still wins inside that project; `yo upgrade`
  prints the `yo version pin <version>` that moves it.

## Update notice

When a newer release exists, other commands print one line on stderr:

```
yo: v0.2.85 is available (you have v0.2.83). Run `yo upgrade`, or see https://github.com/shd101wyy/Yo/releases/tag/v0.2.85.
```

Inside a project that pins an older version, the line names the pin instead:
`yo: v0.2.85 is available; this project pins v0.2.83 (yo version pin 0.2.85).`

The notice never slows a command. A command only reads `<cache>/latest.json`
(the newest version, when it was checked and its release-notes URL). When that
answer is missing or more than a day old, the command starts a detached
background `yo` that asks GitHub with a 10-second timeout and rewrites the file
atomically; a later command shows what it found. The question is a request for
`https://github.com/<repo>/releases/latest`, whose redirect names the newest tag:
it is not the REST API, it sends a generic user agent and no identifiers, and
nothing else is reported.

The notice is off:

- when `YO_NO_UPDATE_CHECK=1` is set (also the way to turn it off for good);
- when `CI` is set;
- when stderr is not a terminal (a pipe, a file, an editor);
- for machine-readable output: `--format json`, `--json`, `--error-format json`
  and the like;
- in `yo lsp`, `yo version …` and `yo upgrade`, and in a `yo` started by another
  `yo` (each command prints it at most once).

## Behind a proxy

`yo upgrade`, `yo version check`, `yo version install`, the background update
check and the download of a pinned version go through the HTTP proxy the
environment names, by curl's rules:

| Variable                     | Meaning                                                     |
| ---------------------------- | ----------------------------------------------------------- |
| `https_proxy`, `HTTPS_PROXY` | The proxy for `https` URLs, which every download of `yo` is |
| `all_proxy`, `ALL_PROXY`     | The proxy when neither of the two above is set              |
| `no_proxy`, `NO_PROXY`       | A comma list of hosts to reach directly                     |

- The lower-case name wins. A variable that is set to nothing means no proxy.
- A proxy is `http://[user:password@]host[:port]`; the scheme may be left out,
  and the port is 1080 when none is written. A SOCKS or `https://` proxy is an
  error that names the variable.
- A `no_proxy` entry is a host, a domain (`example.com` and `.example.com` both
  cover `example.com` and every name under it), an IP address, or `*` for every
  host. Any of them but `*` may end in `:port`.
- The connection is a `CONNECT` tunnel: the proxy sees the host name, and TLS is
  between `yo` and the host.

`git` runs with the same environment and reads these variables itself, for
`yo version list --remote` and for dependencies.

A Yo program asks for the same with `FetchOptions.with_proxy`; `std/http` never
reads the environment on its own:

```yo
{ fetch_with, FetchOptions, ProxyConfig } :: import("std/http");
{ println } :: import("std/fmt");
{ AnyError } :: import("std/error");

show :: (fn(io : Io) -> Result(unit, AnyError))({
  opts := FetchOptions.new().with_proxy(ProxyConfig.from_env());
  resp := try(io.await(fetch_with("https://example.com/", &opts, io)));
  println(&resp.status);
  .Ok(())
});
```

`ProxyConfig.from_env()` also reads `http_proxy` (lower case only), for `http`
URLs. `ProxyConfig.new("http://127.0.0.1:8080")` names one proxy in the program,
and `.with_no_proxy("localhost,.internal")` lists the hosts it does not serve.

## `yo init` Integration

New projects created with `yo init` do **not** include a `.yo-version` file by default. To pin a version after initialization:

```bash
yo init my-project
cd my-project
yo version pin
```

## LSP Integration

`yo lsp` is not dispatched: the language server is the `yo` binary your editor starts (on `PATH`, or the extension's `yo.binPath`), with that binary's bundled `std/`. Point the editor at the pinned version's binary to get hover, go-to-definition and completions from it. See [LSP.md](./LSP.md).

## Version Cache

Downloaded versions are stored in the global Yo cache directory, each one a plain extraction of that release's native bundle — the same layout `scripts/install.sh` installs:

```
~/.cache/yo/versions/
├── 0.2.4/
│   ├── bin/yo
│   ├── std/
│   ├── vendor/
│   ├── docs/en-US/
│   ├── pack/
│   ├── LICENSE.md
│   └── THIRD-PARTY-NOTICES.txt
└── 0.2.9/
    ├── bin/yo
    ├── std/
    ├── vendor/
    ├── docs/en-US/
    ├── pack/
    ├── LICENSE.md
    └── THIRD-PARTY-NOTICES.txt
```

`vendor/` must stay a sibling of `std/` — the binary locates its standard library by walking up from the executable, and mimalloc as `<std>/../vendor`. Without it, a root that declares `Mimalloc` fails to build with an error that names the missing path.

The cache location can be customized with environment variables:

- `$YO_CACHE_DIR` — set custom cache root
- `$XDG_CACHE_HOME` — follows XDG conventions (default: `~/.cache`)

## Notes

- The `latest` keyword is **not** supported in `.yo-version`. Always use a concrete version number.
- Version dispatch is skipped for the `yo version`, `yo upgrade` and `yo lsp` subcommands and for `--help` / `--version`.
- Versions are downloaded from [GitHub Releases](https://github.com/shd101wyy/Yo/releases) as the native bundle for the host platform. Set `$YO_REPO` to point at a fork.
- Releases from `0.2.1` on can be installed; earlier ones have no native bundle.
- The download needs `tar` on the `PATH`. The HTTP itself is spoken by the compiler through `std/http` and the compiler-emitted TLS backend, so `curl` is not needed. **Windows speaks TLS through Schannel** (SSPI), which ships with the OS — nothing to install. On a unix machine without OpenSSL the remote subcommands report `TLS is unavailable in this build` with install guidance (`brew install openssl@3`, or your distribution's `libssl-dev`).
