export YO_STD="$REPO_ROOT/std" NO_COLOR=1
trap 'rm -f m.yo new.txt log.txt' EXIT
text() { printf '%bmain :: (fn() -> unit)({\n  n := i32(1);\n  %s := n;\n  x = i32(2);\n  _ := x;\n});\nother :: (fn() -> i32)(i32(%s));\nexport(main, other);\n' "$1" "$2" "$3"; }
# round <name>: one round, after an edit that puts the text on stdin in the place of the first one.
round() {
  text '' 'mut(x)' 1 > m.yo; cat > new.txt; : > log.txt
  {
    for i in $(seq 1 1200); do grep -q "file(s) passed" log.txt && break; sleep 0.1; done
    cat new.txt > m.yo; echo m.yo
  } | "$YO_SELF_BIN" check m.yo --watch-once >> log.txt 2>&1
  echo "$1: $(grep -oE '^error\[E[0-9]+\]' log.txt | sort -u | paste -sd, -) $(sed -n 's/^watch: \(revalidated .*\) (.*/\1/p' log.txt)"
}
text '' x 1 | round "mut goes"
text '' x 2 | round "mut goes, and another function changes"
text '' 'mut(x)' 2 | round "another function changes"
text '// a comment\n\n' 'mut(x)' 1 | round "a comment comes"
