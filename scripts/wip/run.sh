#!/usr/bin/env bash
# run.sh <driver>: the shapes of the watch fault
H=$PWD/scripts/wip; D=$1
r(){ n=$1; first=$2; shift 2; d=$(mktemp -d); cp $H/$first $d/lib.yo; cp $H/_SMC_D1_APP $d/app.yo; a=(); for t in "$@"; do a+=("$d/lib.yo" "$H/$t"); done; $D $PWD/std $d/app.yo "${a[@]}" > $d/out 2>&1; echo "== $n rc=$?"; grep -E "^load|^round|error\[|panic|must" $d/out; }
r trivial _SMC_D1_CLEAN C2
r reach _SMC_D1_CLEAN _SMC_D1_REACH _SMC_D1_CLEAN
r twice _SMC_D1_CLEAN C2 _SMC_D1_CLEAN
