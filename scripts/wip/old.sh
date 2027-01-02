#!/usr/bin/env bash
# old.sh <yo> <sha>: the driver over the compiler sources of another commit
O=$PWD; d=$O/old-$2; rm -rf $d; mkdir -p $d; git archive $2 src std vendor build.yo yo.toml yo.lock | tar x -C $d; git -C vendor/mimalloc archive HEAD | tar x -C $d/vendor/mimalloc; cp -r scripts/wip $d/; mkdir -p $d/scripts; mv $d/wip $d/scripts/wip
cd $d && $1 compile scripts/wip/cwdrv.yo --std-path ./std --optimize 1 -o ./cwdrv 2>&1 | tail -30 | cut -c1-300; YO_MAIN_STACK_MB=4096 bash scripts/wip/run.sh ./cwdrv; rm -rf $d/cwdrv*
