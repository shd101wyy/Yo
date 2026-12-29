export YO_STD="$REPO_ROOT/std" NO_COLOR=1
trap 'kill $watch 2>/dev/null; wait $watch 2>/dev/null; cd "$top"; rm -rf work' EXIT
codes() { grep -oE '^error\[E[0-9]+\]|^error:' | sort -u | paste -sd, -; }
rounds() { grep -c "^watch: rechecked" log.txt; }
# start: a watch over the files that are there, and its first pass.
start() {
  "$YO_SELF_BIN" check . --watch --poll-ms 50 > log.txt 2>&1 & watch=$!
  for i in $(seq 1 1200); do grep -q "^watch: watching" log.txt && break; sleep 0.1; done
  sleep 0.5; echo "$1: $(codes < log.txt)"
}
# edit <name> <file>: its new text is on stdin. Prints what the round says (not how many files it
# checked: that depends on what the processes of the watch hold by then), and what a new
# check says when that is something else.
edit() {
  n=$(rounds); from=$(wc -l < log.txt); cat > ../new.txt; mv ../new.txt "$2"
  for i in $(seq 1 600); do [ "$(rounds)" -gt "$n" ] && break; sleep 0.1; done
  [ "$(rounds)" -gt "$n" ] || { echo "$1: no round"; return; }
  sleep 0.3; said=$(tail -n +$((from + 1)) log.txt | codes); new=$("$YO_SELF_BIN" check . 2>&1 | codes)
  echo "$1: ${said:-ok}, $(tail -n +$((from + 1)) log.txt | sed -n 's/^watch: rechecked .*, \(.*\) (.*/\1/p')"
  [ "$said" = "$new" ] || echo "  a new check says: ${new:-ok}"
}
project() { [ -n "$watch" ] && { kill $watch; wait $watch 2>/dev/null; }; cd "$top"; rm -rf work; mkdir work; cd work; }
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

# `x` without mut stands where `mut(x)` stood, two blocks deeper; main.yo and data.yo are not edited.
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
echo 'TEXT :: comptime_read_file("./words.txt");
comptime_assert(TEXT == "hello");' > data.yo
printf hello > words.txt; start "two files and data"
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
printf other | edit "a data file" words.txt

# A process stays that holds what an edit cannot reach: top.yo needs mid.yo and side.yo, mid.yo
# needs low.yo. Every file is edited twice, so the process is there, and is of no use, in turn.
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
