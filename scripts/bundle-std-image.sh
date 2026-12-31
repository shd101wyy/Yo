#!/usr/bin/env bash
# bundle-std-image.sh write|smoke <bundle directory> : the image of std (src/std-image.yo) of a release bundle.
#
# write: made by the binary that ships, for that binary, and used from beside
# std. smoke: does a run outside the checkout use it? A bundle without one
# works, only slower, and the tag is pushed by the time this runs: a failure is
# a warning named in the job's summary, not the end of the release.
set -uo pipefail
B=$(cd "$2" && pwd) || exit 1
command -v cygpath > /dev/null && B=$(cygpath -m "$B")
NAME=$(basename "$B")
SUMMARY=${GITHUB_STEP_SUMMARY:-/dev/null}
W=$(mktemp -d) && trap 'rm -rf "$W"' EXIT && cd "$W" || exit 1
printf 'main :: (fn() -> unit)(());\nexport(main);\n' > image.yo
case $1 in
  write)
    "$B/bin/yo" __std-image "$B/std.img" compile image.yo --std-path "$B/std" --skip-c-compiler --backend c --emit-c-to image.c || {
      rm -f "$B/std.img"
      echo "::warning::no image of std in $NAME: std is evaluated in every run"
      echo "**$NAME has no image of std** (std.img): it works, and evaluates std in every run. The step \"Assemble the bundle\" says why." >> "$SUMMARY"
    }
    ;;
  smoke)
    YO_IMAGE_VERBOSE=1 "$B/bin/yo" check image.yo > image.log 2>&1 || { cat image.log; exit 1; }
    if grep -q "^image: used" image.log; then
      echo "std image smoke: used"
    else
      grep "^image: " image.log || true
      echo "std image smoke: NO IMAGE OF STD in use, every run evaluates std"
      echo "::warning::$NAME does not use an image of std: every run evaluates std"
      echo "**$NAME does not use an image of std** (smoke test)." >> "$SUMMARY"
    fi
    ;;
  *) echo "usage: $0 write|smoke <bundle directory>" >&2; exit 2 ;;
esac
