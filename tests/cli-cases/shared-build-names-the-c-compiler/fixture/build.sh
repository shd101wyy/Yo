# build.sh <options>: compile the program, say whether the build came from the shared cache, pass on what the C compiler
# said, run it
# A small program is not shared once std comes from its image.
YO_IMAGE=off YO_STD="$REPO_ROOT/std" "$YO_SELF_BIN" compile main.yo -o app "$@" > log.txt 2>&1 || cat log.txt
if grep -q 'Copied the same build' log.txt; then echo cached; else echo made; fi
grep '^ran ' log.txt
./app
