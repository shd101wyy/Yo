export YO_STD="$REPO_ROOT/std" NO_COLOR=1
trap 'kill $watch 2>/dev/null; wait $watch 2>/dev/null; rm -f m.yo new.txt log.txt' EXIT
text() { printf '%bmain :: (fn() -> unit)({\n  n := i32(1);\n  %s := n;\n  x = i32(2);\n  _ := x;\n});\nother :: (fn() -> i32)(i32(%s));\nexport(main, other);\n' "$1" "$2" "$3"; }
rounds() { grep -c "^watch: revalidated" log.txt; }
# edit <name>: the new text is on stdin. The watch knows a file by its size and its time in seconds.
edit() {
  n=$(rounds); from=$(wc -l < log.txt); cat > new.txt; sleep 1.1; mv new.txt m.yo
  for i in $(seq 1 1200); do [ "$(rounds)" -gt "$n" ] && break; sleep 0.1; done
  sleep 0.3
  echo "$1: $(tail -n +$((from + 1)) log.txt | grep -oE '^error\[E[0-9]+\]' | sort -u | paste -sd, -) $(tail -n +$((from + 1)) log.txt | sed -n 's/^watch: \(revalidated .*\) (.*/\1/p')"
}
text '' 'mut(x)' 1 > m.yo
"$YO_SELF_BIN" check m.yo --watch --poll-ms 50 > log.txt 2>&1 & watch=$!
for i in $(seq 1 1200); do grep -q "^watch: watching" log.txt && break; sleep 0.1; done
text '' x 1 | edit "mut goes"
text '' 'mut(x)' 1 | edit "mut comes back"
text '' 'mut(x)' 2 | edit "another function changes"
text '// a comment\n\n' 'mut(x)' 2 | edit "a comment comes"
text '' x 3 | edit "mut goes, and another function changes"
