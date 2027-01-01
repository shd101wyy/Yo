#!/usr/bin/env bash
# Every command that takes a path takes each spelling of it: relative with and
# without `./`, absolute and, on Windows, with a drive, with backslashes and
# with both separators. `yo fix --module-names` and `yo fix --spec-baseline`
# found no path at all on Windows, and nothing ran them there
# (issues/fixed/2027-01-01-on-windows-two-modes-of-yo-fix-find-no-path.md).
#
# Usage: scripts/path-spellings-test.sh <yo binary>
#   YO_STD     the std to use (default: the tree's)
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
export YO_STD="${YO_STD:-$here/std}" YO_OFFLINE=1
work=$(cd "$(mktemp -d)" && pwd -P) # on macOS the temporary directory is a link, and `yo fix` names the file by its real path
trap 'cd /; rm -rf "$work"' EXIT
mkdir -p "$work/app/src/sub_dir" "$work/lib/src"
cd "$work/app" || exit 2

printf '[package]\nname = "app"\nversion = "0.1.0"\n' > yo.toml
printf '[package]\nname = "lib"\nversion = "0.1.0"\n' > ../lib/yo.toml
printf 'one :: i32(1);\nexport(one);\n' > ../lib/src/lib.yo
cat > src/sub_dir/num_util.yo <<'YO'
twice :: (fn(x : i32) -> i32)(x * i32(2));
export(twice);
YO
cat > src/main_app.yo <<'YO'
{ assert } :: import("std/assert");
{ twice } :: import("./sub_dir/num_util.yo");
main :: (fn() -> unit)({
  assert(twice(i32(2)) == i32(4), "twice");
});
export(main);
YO
cat > src/one_case.test.yo <<'YO'
{ assert } :: import("std/assert");
{ twice } :: import("./sub_dir/num_util.yo");
test("twice", {
  assert(twice(i32(3)) == i32(6), "twice");
});
YO

failed=0
# want <text the output holds, or -> <yo arguments…>
want() {
  text=$1
  shift
  out=$("$bin" "$@" 2>&1)
  rc=$?
  if [ "$rc" -ne 0 ] || { [ "$text" != - ] && ! printf '%s' "$out" | grep -qF -- "$text"; }; then
    printf 'FAIL yo %s: rc=%s, wanted: %s\n%s\n' "$*" "$rc" "$text" "$out"
    failed=$((failed + 1))
  else
    printf 'ok   yo %s\n' "$*"
  fi
}

dirs=(. ./src src "$PWD" "$PWD/src")
files=(src/main_app.yo ./src/main_app.yo "$PWD/src/main_app.yo")
tests=(src/one_case.test.yo)
libs=(../lib)
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*)
    mixed=$(pwd -W)
    back=${mixed//\//\\}
    dirs=(. ./src src '.\src' '.\' "$mixed" "$mixed/src" "$back" "$back\\src" "$mixed\\src")
    files=(src/main_app.yo ./src/main_app.yo '.\src\main_app.yo' 'src\main_app.yo' '.\src/main_app.yo' "$mixed/src/main_app.yo" "$back\\src\\main_app.yo" "$back/src\\main_app.yo")
    tests=('src\one_case.test.yo' "$back\\src\\one_case.test.yo")
    libs=('..\lib' "${back%\\*}\\lib")
    ;;
esac

for d in "${dirs[@]}"; do
  want 'src/main_app.yo -> src/main-app.yo' fix "$d" --module-names --dry-run
  want 'spec-baseline.tsv lists' fix "$d" --spec-baseline --dry-run
  want - fix "$d" --dry-run
  want - fix "$d" --unused-imports --dry-run
  want 'is not kebab-case' check "$d"
  want - fmt --check "$d"
  want 'one_case.test.yo' test "$d" --list
done
for f in "${files[@]}"; do
  want 'src/main_app.yo -> src/main-app.yo' fix "$f" --module-names --dry-run
  want - fix "$f" --spec-baseline --dry-run
  want - fix "$f" --dry-run
  want 'is not kebab-case' check "$f"
  want - fmt --check "$f"
  want 'is not kebab-case' compile "$f" --cc clang --skip-c-compiler -o out
done
for t in "${tests[@]}"; do
  want '1 passed' test "$t" --parallel 1 --c-compiler clang --disable-sanitize
done
for l in "${libs[@]}"; do
  want - add "$l"
  want - check src
  if ! grep -qF 'lib = { path = "../lib" }' yo.toml; then
    printf 'FAIL yo add %s wrote:\n' "$l"
    cat yo.toml
    failed=$((failed + 1))
  fi
  want - remove lib
done
# For real, with what a Windows user types.
want 'renamed 3 file(s) and 1 directory(ies)' fix "${dirs[3]}" --module-names
if [ ! -f src/sub-dir/num-util.yo ]; then
  echo 'FAIL src/sub-dir/num-util.yo is not there after the rename'
  failed=$((failed + 1))
fi
want - check src
[ "$failed" -eq 0 ] || { echo "$failed failed"; exit 1; }
echo "every spelling passed"
