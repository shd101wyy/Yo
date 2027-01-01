# build.sh <number>: make an archive that answers the number, compile the program with it, say whether the build came
# from the shared cache, run it
printf 'int answer(void);\nint answer(void) { return %s; }\n' "$1" > own.c
clang -c own.c -o own.o && rm -f own.a && ar rcs own.a own.o
linker=; [ "$(uname)" != Linux ] || linker="--cflags -fuse-ld=mold"
# A small program is not shared once std comes from its image.
PATH=$PWD/bin:$PATH YO_IMAGE=off YO_STD="$REPO_ROOT/std" "$YO_SELF_BIN" compile main.yo --cc clang --extern own.a $linker -o app > log.txt 2>&1 || cat log.txt
if grep -q 'Copied the same build' log.txt; then echo cached; else echo made; fi
./app
