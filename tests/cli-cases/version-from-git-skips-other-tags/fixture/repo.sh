# repo.sh <dir> <tag> [<tag on a later commit> ...]: a project in a git repository of its own.
set -e
g() { git -C "$dir" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
dir=$1
shift
mkdir -p "$dir/src"
printf 'build :: import("std/build");\nexe :: build.executable(.{ name : "%s", root : "./src/main.yo" });\ninstall :: build.step("install", "Build");\ninstall.depend_on(exe);\n' "$dir" > "$dir/build.yo"
printf '//! A program.\nmain :: (fn() -> unit)({ });\nexport(main);\n' > "$dir/src/main.yo"
g init -q
g add -A
g commit -q -m one
g tag "$1"
shift
for tag in "$@"; do
  g commit -q --allow-empty -m "$tag"
  g tag "$tag"
done
