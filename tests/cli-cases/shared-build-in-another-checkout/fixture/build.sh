# build.sh <checkout> <options>: compile it there, say whether the build came from the shared cache, run it
cd "$1" && shift
YO_STD="$REPO_ROOT/std" "$YO_SELF_BIN" compile main.yo --cc clang -I include -o app "$@" > log.txt 2>&1 || cat log.txt
if grep -q 'Copied the same build' log.txt; then echo cached; else echo made; fi
./app
