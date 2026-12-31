# A source file in `--cflags` fails a compile of more than one unit

**Severity:** S3 (the compile is refused by the C compiler; the one-unit compile is the way round it)

**Status:** OPEN. Seen with v0.2.97 and the LLVM backend, which compiles a program as more than one unit.

## Reproducer

```bash
printf 'main :: (fn() -> unit)(());\nexport(main);\n' > h.yo
echo 'int yo_extra_symbol = 1;' > extra.c
YO_BACKEND=auto yo compile h.yo --cflags extra.c -o h
```

```text
chunks: 2 unit(s), 0 cached, 2 to compile (jobs=8)
clang: error: cannot specify -o when generating multiple output files
yo: error: compile: C compiler failed (exit 1) on h_chunk000.c
```

## Root cause

Every word of `--cflags` is added to the flags of the compile (`flags.extend(_cflag_words(&cflags))`, `src/cli.yo`), and `_compile_chunks_parallel`
runs `<cc> <flags> -c <unit> -o <object>` for each unit. A word that names an input (a `.c` or `.o` file) is then a second input of a `-c -o`.

## Direction

An input named in `--cflags` belongs to the link, not to the units: compile it as a unit of its own, or pass it only when linking.
