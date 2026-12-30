export YO_STD="$REPO_ROOT/std"
"$YO_SELF_BIN" build --watch --poll-ms 50 --profile > yo-out-log.txt 2>&1 &
watch=$!
trap 'kill $watch 2>/dev/null; wait $watch 2>/dev/null; rm -f yo-out-log.txt new.yo' EXIT
rounds() { grep -c "^profile: watch round" yo-out-log.txt; }

# round <name> <rounds before it>: wait for it, then the program's line or its
# errors and where they are. Those are on stderr; a line of stdout may come later
# than the round it belongs to. Every good round prints something else, so an old
# program does not pass for a new one. The watch looks at the files a moment
# after the first round, so an edit that came too early is made again ($edited).
round() {
  for i in $(seq 1 2400); do
    [ "$(rounds)" -gt "$2" ] && break
    kill -0 $watch 2>/dev/null || { echo "the watch ended"; cat yo-out-log.txt; exit 1; }
    [ -n "$edited" ] && [ $((i % 100)) = 0 ] && touch "$edited"
    sleep 0.1
  done
  [ "$(rounds)" -gt "$2" ] || { echo "no round: $1"; cat yo-out-log.txt; exit 1; }
  said=$(tail -n +$((from + 1)) yo-out-log.txt)
  codes=$(echo "$said" | awk 'match($0, /error\[E[0-9]+\]/) { e = substr($0, RSTART + 6, RLENGTH - 7) }
    e && $1 == "-->" { n = split($2, at, "/"); print e " at " at[n]; e = "" }' | sort -u | paste -sd, -)
  if [ -n "$codes" ]; then echo "$1: fails${any-, $codes}"
  elif echo "$said" | grep "^error"; then echo "$1: fails"
  else echo "$1: $(yo-out/*/bin/app)"; fi
}
# edit <name> <file>: the file's new text is on stdin and is there at once.
edit() {
  cat > new.yo; n=$(rounds); from=$(wc -l < yo-out-log.txt); edited=$2
  mv new.yo "$2"; round "$1" "$n"
}
shape() { echo "$1"; echo "size :: (fn(s : &Shape) -> i32)(match(s, .Dot => i32(0), .Line(n) => $2));"; echo 'export(Shape, size);'; }
words() { echo "words :: (fn() -> &(str, static))($1);"; echo 'export(words);'; }
two='Shape :: enum(Dot, Line(n : i32));'
three='Shape :: enum(Dot, Line(n : i32), Box(n : i32));'

from=0; edited=; round "first build" 0
# A stamp that names only what this round read would hide the edit after it:
# main.yo imports area.yo, and that imports shape.yo.
words '"SIZE"' | edit "one module" src/words.yo
shape "$two" "(n.* + i32(2))" | edit "then one behind another" src/shape.yo
shape "$two" missing | edit "a name that does not exist" src/shape.yo
shape "$two" "(n.* * n.*)" | edit "repaired" src/shape.yo
shape "$three" "n.*" | edit "a match without its new case" src/shape.yo
shape "$three" "(n.* + i32(1)), .Box(n) => n.*" | edit "repaired" src/shape.yo
shape "$two" missing | edit "one module is broken" src/shape.yo
words absent | edit "and a second one" src/words.yo
shape "$two" "n.*" | edit "the first is repaired" src/shape.yo
words '"both"' | edit "and the second" src/words.yo
words absent | edit "a module is broken" src/words.yo
sed 's/^{ words }.*/words :: (fn() -> \&(str, static))("own");/' src/main.yo | edit "no longer imported" src/main.yo
sed 's/area()/gone()/' src/main.yo | edit "the root is broken" src/main.yo
{ echo "// one line further down"; sed 's/gone()/area()/; s/own/end/' src/main.yo; } | edit "repaired" src/main.yo

# An impl beside its type, called through a bound. Which error the missing impl
# gives is another matter (E0602 in a clean build), so it is not printed.
point() { echo '{ Shown } :: import("./shown.yo");'; echo 'Point :: struct(x : i32);'; [ -n "$1" ] && echo "impl(Point, Shown(shown : (fn(self : &Self) -> i32)($1)));"; echo 'export(Point);'; }
edit "through a bound" src/main.yo <<'YO'
{ printf } :: import("std/libc/stdio");
{ twice } :: import("./shown.yo");
{ Point } :: import("./point.yo");
main :: (fn() -> unit)({
  p := Point(x : i32(3));
  _n := unsafe(printf("twice %d\n", twice(&p)));
});
export(main);
YO
any=; point "" | edit "the impl is gone" src/point.yo; unset any
point "self.x" | edit "the impl is back" src/point.yo
point "self.x + i32(1)" | edit "with another body" src/point.yo

# The watch has ended: a build of its own takes over what the last round left.
kill $watch; wait $watch 2>/dev/null
after() { "$YO_SELF_BIN" build > yo-out-log.txt 2>&1; echo "$1: $(yo-out/*/bin/app)"; }
after "yo build, no edit"
point "self.x + i32(2)" > src/point.yo; after "yo build, one edit"
