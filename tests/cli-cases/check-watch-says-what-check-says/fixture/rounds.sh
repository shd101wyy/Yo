export YO_STD="$REPO_ROOT/std" NO_COLOR=1
trap 'kill $watch 2>/dev/null; wait $watch 2>/dev/null; cd "$top"; rm -rf work' EXIT
codes() { grep -oE '^error\[E[0-9]+\]|^error:' | sort -u | paste -sd, -; }
rounds() { grep -c "^watch: revalidated" log.txt; }
# start: a watch over the files that are there, and its first pass.
start() {
  : > log.txt   # the first grep can come before the watch has opened it
  "$YO_SELF_BIN" check . --watch --poll-ms 50 > log.txt 2>&1 & watch=$!
  for i in $(seq 1 1200); do grep -q "^watch: watching" log.txt && break; sleep 0.1; done
  sleep 0.5; echo "$1: $(codes < log.txt)"
}
# edit <name> <file>: its new text is on stdin. Prints what the round says, and what a new check
# says when that is something else.
edit() {
  n=$(rounds); from=$(wc -l < log.txt); cat > ../new.txt; mv ../new.txt "$2"
  for i in $(seq 1 600); do [ "$(rounds)" -gt "$n" ] && break; sleep 0.1; done
  [ "$(rounds)" -gt "$n" ] || { echo "$1: no round"; return; }
  sleep 0.3; said=$(tail -n +$((from + 1)) log.txt | codes); new=$("$YO_SELF_BIN" check . 2>&1 | codes)
  echo "$1: ${said:-ok}, $(tail -n +$((from + 1)) log.txt | sed -n 's/^watch: revalidated .*, \(.*\) (.*/\1/p')"
  [ "$said" = "$new" ] || echo "  a new check says: ${new:-ok}"
}
project() { [ -n "$watch" ] && { kill $watch; wait $watch 2>/dev/null; watch=; }; cd "$top"; rm -rf work; mkdir work; cd work; }
top=$PWD

# `mut` is no part of the tree, so the two texts of m.yo have the same definitions.
text() { printf 'main :: (fn() -> unit)({\n  n := i32(1);\n  %s := n;\n  x = i32(2);\n  %s;\n});\nexport(main);\n' "$1" "$2"; }
project; text 'mut(x)' '_ := x' > m.yo; start "one file"
text x '_ := x' | edit "mut goes" m.yo
text 'mut(x)' '_ := x' | edit "and comes back" m.yo
text 'mut(x)' '(y : i32) = "s"' | edit "a type error" m.yo
text 'mut(x)' '_ := absent' | edit "an unknown name" m.yo
text 'mut(x)' '_ := x' | edit "repaired" m.yo
text 'mut(y)' '_ := x' | edit "as long as before" m.yo

# `x` without mut stands where `mut(x)` stood, two blocks deeper; main.yo is not edited.
project; echo '{ use } :: import("./use.yo");
main :: (fn() -> unit)({
  _ := use(i32(1));
});
export(main);' > main.yo
echo 'use :: (fn(n : i32) -> i32)({
  a := n;
  b := n;
  mut(x) := a;
  x = (x + b);
  x
});
export(use);' > use.yo
start "two files"
echo 'use :: (fn(n : i32) -> i32)({
  if(n > i32(0), {
    if(n > i32(1), {
      x := n;
      x = (x + i32(1));
      return(x);
    });
  });
  n
});
export(use);' | edit "other code in its place" use.yo
echo 'use :: (fn(n : i64) -> i64)(n);
export(use);' | edit "another signature" use.yo
echo 'use :: (fn(n : i32) -> i32)(n);
export(use);' | edit "the first one" use.yo

# top.yo needs mid.yo and side.yo, mid.yo needs low.yo.
low() { printf 'P :: struct(x : %s);\nmake :: (fn(n : i32) -> P)(P(x : %s));\nexport(P, make);\n' "$1" "$2"; }
mid() { printf '{ P, make } :: import("./low.yo");\nTwice :: trait(twice : (fn(self : &Self) -> i32));\nimpl(P, Twice(twice : (fn(self : &Self) -> i32)((self.x * i32(2)))));\ndoubled :: (fn(n : i32) -> %s)(make(n).twice());\nexport(doubled, Twice);\n' "$1"; }
side() { printf 'side :: (fn(n : i32) -> i32)(%s);\nexport(side);\n' "$1"; }
top() { printf '{ doubled } :: import("./mid.yo");\n{ side } :: import("./side.yo");\nmain :: (fn() -> unit)({\n  (n : i32) = (doubled(i32(1)) + side(%s));\n});\nexport(main);\n' "$1"; }
project; low i32 n > low.yo; mid i32 > mid.yo; side n > side.yo; top 'i32(2)' > top.yo; start "four files"
top 'true' | edit "top, wrong" top.yo
top 'i32(3)' | edit "top, right" top.yo
side 'true' | edit "side, wrong" side.yo
side '(n + i32(1))' | edit "side, right" side.yo
low i64 'i64(n)' | edit "low, wrong for mid" low.yo
top 'i32(4)' | edit "top while mid fails" top.yo
low i32 n | edit "low, right" low.yo
mid i64 | edit "mid, wrong" mid.yo
mid i32 | edit "mid, right" mid.yo
echo 'export(NOTHING);' | edit "side exports nothing" side.yo
side n | edit "side again" side.yo

# A definition with a template string is edited only when somebody edited it
# (issues/fixed/2026-12-30-a-watch-takes-every-template-string-for-an-edit.md).
lib() { printf '{ String } :: import("std/string");\ntext :: (fn(n : i32) -> String)(`<${n:>%s}>`);\nanswer :: (fn() -> i32)(i32(%s));\nexport(text, answer);\n' "$1" "$2"; }
work() { sed -n 's/^watch: \(revalidated .*\), .* (.*/  \1/p' log.txt | tail -1; }
project; lib 4 41 > lib.yo; echo '{ text, answer } :: import("./lib.yo");
reads_text :: (fn() -> usize)(text(i32(1)).len());
main :: (fn() -> unit)({
  _n := answer();
});
export(main, reads_text);' > app.yo; start "a template string"
lib 4 41 | edit "saved as it was" lib.yo; work
lib 4 42 | edit "answer" lib.yo; work
lib 5 42 | edit "the template" lib.yo; work

# The rows of a message are those of the text, whichever parse of the file it is from.
project; top 'true' > top.yo; mid i64 > mid.yo; low i32 n > low.yo; side '(n + absent)' > side.yo; text x '_ := x' > m.yo
"$YO_SELF_BIN" check . > first.txt 2>&1
YO_DEBUG_PARSES_BEFORE=5000 "$YO_SELF_BIN" check . > later.txt 2>&1
codes < first.txt; diff first.txt later.txt && echo "a first parse and parse 5000 print the same"

# A file can be parsed 16384 times; then the watch starts anew.
project; text 'mut(x)' '_ := x' > m.yo; export YO_DEBUG_PARSES_BEFORE=16378; start "near the last parse"
for i in 1 2 3 4; do text 'mut(x)' "_ := i32($i)" > ../new.txt; mv ../new.txt m.yo; sleep 2; done
for i in $(seq 1 600); do [ "$(grep -c "^watch: watching" log.txt)" -gt 1 ] && break; sleep 0.1; done
echo "started anew: $(grep -c "^watch: starting anew" log.txt)"
unset YO_DEBUG_PARSES_BEFORE
