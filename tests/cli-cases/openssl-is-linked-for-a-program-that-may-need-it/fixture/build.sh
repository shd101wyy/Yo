# build.sh <file> <options>: what the C compiler is told of OpenSSL when it compiles the program
export PATH=$PWD/bin:$PATH LOG=$PWD/told.txt; rm -f told.txt
YO_STD="$REPO_ROOT/std" "$YO_SELF_BIN" compile "$1" --cc clang --no-cache -o app "${@:2}" > log.txt 2>&1 || cat log.txt
echo "$*: $(cat told.txt)"
