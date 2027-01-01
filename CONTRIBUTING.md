# Contributing to Yo

This page takes you from a clone to a built compiler and a passing test. The Yo compiler is written in Yo and lives in
[`src/`](./src/), so building it needs an installed `yo`.

## What you need

- The latest `yo` release, from the [install script](./README.md#installation). It brings its own C toolchain;
  [INSTALL.md](docs/en-US/INSTALL.md#the-c-toolchain) says which other C compilers work.
- [nix](https://nixos.org/download.html) with flakes, and [direnv](https://direnv.net/): they give you the tools listed
  in [shell.nix](./shell.nix). You can also install those tools by hand. The build itself needs only pkg-config and
  OpenSSL's development files.

## Set up

```bash
git clone https://github.com/shd101wyy/Yo.git && cd Yo
direnv allow .                           # once: the nix shell, in this directory
git submodule update --init --recursive  # vendor/mimalloc, the compiler's heap on Linux
yo install                               # the packages that yo.toml names
```

## Check, build, test

`--std-path ./std` uses the standard library of this checkout; without it `yo` takes the one it was installed with.

```bash
yo check ./src --std-path ./std   # type-check; run it first (--watch checks again after each edit)
yo build --std-path ./std         # the compiler, in yo-out/<target>/bin/yo
```

The compiler you built finds `./std` by itself. Try it on a program of your own (git ignores `tmp/`), then run a test:

```bash
yo-out/<target>/bin/yo compile tmp/fixme.yo -o tmp/fixme && tmp/fixme
yo-out/<target>/bin/yo test ./tests/try.test.yo
```

The larger suites, with the same compiler:

```bash
yo-out/<target>/bin/yo test ./tests --exclude tests/internal --exclude tests/cli-cases --bail   # the language; both excludes are needed
yo-out/<target>/bin/yo test ./std --bail                                                        # the standard library
yo-out/<target>/bin/yo test ./tests/internal/parser.test.yo                                     # the compiler
```

Each file of `tests/internal` compiles the compiler: run the files you need, one at a time, never the whole directory.

`yo check` does not see every rule of async code. After a change to some, run
`yo compile src/main.yo --skip-c-compiler --std-path ./std` too.

[AGENTS.md](./AGENTS.md) and the [testing instructions](./.github/instructions/testing.instructions.md) say more about
each step.

## Before you open a pull request

- Run `yo-out/<target>/bin/yo fmt` on every `.yo` file you changed.
- Run the tests that cover your change.
- A bug fix comes with an entry in [`issues/`](./issues/README.md) and a test in `tests/` that fails without the fix.
- Write user docs in both [`docs/en-US/`](./docs/en-US/) and [`docs/zh-CN/`](./docs/zh-CN/).
- Say in the description what you ran, with what failed and what you skipped.

## LLM and AI-agent contributions

Yo is designed to be written by language models, and contributions made with one are welcome. The rule is the same for
everybody: understand the change you propose, and verify it. The pull request template asks which model helped. An agent reads
[AGENTS.md](./AGENTS.md) first.

## Licence and sign-off

Yo is licensed under the [Apache License 2.0 with LLVM Exceptions](./LICENSE.md), and your contribution is accepted under
the same licence. There is no CLA, and the copyright stays yours. Sign off each commit with `git commit -s`, which adds
this line:

```
Signed-off-by: Your Name <your.email@example.com>
```

It says that you have the right to submit the work (the [Developer Certificate of Origin](https://developercertificate.org/)).
If an agent wrote the change, sign off in your own name.
