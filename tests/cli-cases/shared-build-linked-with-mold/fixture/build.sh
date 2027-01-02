# build.sh <number>: make an archive that answers the number, compile the program with it, say whether the build came
# from the shared cache, run it
# Each archive is made once: the `ar` of macOS writes the time into it.
if [ ! -f "own-$1.a" ]; then
  printf 'int answer(void);\nint answer(void) { return %s; }\n' "$1" > own.c
  clang -c own.c -o own.o && ar rcs "own-$1.a" own.o
fi
cp "own-$1.a" own.a
linker=; [ "$(uname)" != Linux ] || linker="--cflags -fuse-ld=mold"
# The C of an LLVM build has another name; where clang is not one for this machine, both fail alike.
# A small program is not shared once std comes from its image.
PATH=$PWD/bin:$PATH YO_IMAGE=off YO_STD="$REPO_ROOT/std" "$YO_SELF_BIN" compile main.yo --cc clang --extern own.a $linker -o app > log.txt 2>&1 || sed 's/_chunk000\.c/.c/' log.txt
if grep -q 'Copied the same build' log.txt; then echo cached; else echo made; fi
./app
