#!/usr/bin/env bash
# Six one-commit repositories whose trees the lock v2 hash folded into three
# values (plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md, stage 1 item 1), and
# two that differ only in one file's executable bit, which the yo1 hash and
# the store both ignore. Fixed
# identities and dates keep the commits, and so the golden yo.lock, stable.
set -e
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.com
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.com
export GIT_AUTHOR_DATE='2026-12-04T00:00:00Z' GIT_COMMITTER_DATE='2026-12-04T00:00:00Z'
mk() {
  local name=$1
  shift
  mkdir -p "remotes/$name"
  (
    cd "remotes/$name"
    git -c init.defaultBranch=main init -q
    while [ $# -gt 0 ]; do
      mkdir -p "$(dirname "$1")"
      printf "$2" > "$1"
      shift 2
    done
    if [ -n "${MK_EXEC:-}" ]; then chmod +x "$MK_EXEC"; fi
    git -c core.autocrlf=false add -A
    git -c core.autocrlf=false commit -q -m one
    git tag v1
  )
}
mk forge-two a 'X' b 'Y'
mk forge-one a 'Xfile:b\nY'
mk crlf blob.bin 'A\r\nB'
mk lf blob.bin 'A\nB'
mk dot-one .h/x 'one'
mk dot-two .h/x 'two'
mk exec-off run.sh 'echo hi\n'
MK_EXEC=run.sh mk exec-on run.sh 'echo hi\n'
