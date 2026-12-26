#!/usr/bin/env bash
# batches.sh <out name> <list> <batch size> <procs>   ($S = the binary; run in the worktree; env knobs pass through)
O=$(dirname "$S")/$1; [ -d "$O" ] || mkdir -p "$O/b"; mkdir -p "$O/b"; rm -f "$O"/b/*
python3 - "$2" "$3" "$O/b" <<'P'
import sys
l=[x for x in open(sys.argv[1]).read().split("\n") if x]; n=int(sys.argv[2])
for i in range(0,len(l),n): open(f"{sys.argv[3]}/{i//n:03d}.list","w").write("\n".join(l[i:i+n])+"\n")
P
one() { b=${1%.list}; "$S" check $CHECK_ARGS $(tr '\n' ' ' <"$1") --std-path ./std 2>"$b.err.full" >"$b.out"; echo "rc=$?" >>"$b.out"; grep -av '^\[yir\] noted\|^\[yir\] V8' "$b.err.full" >"$b.err"; rm "$b.err.full"; }
export -f one; export S
ls "$O"/b/*.list | xargs -P "$4" -n 1 bash -c 'one "$0"'
( cd "$O/.." && tar czf "$1.tgz" "$1" ); ls -la "$O.tgz"
