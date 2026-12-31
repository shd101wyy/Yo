export YO_STD="$REPO_ROOT/std"
export REAL_CC="$(command -v clang || command -v cc)" PATH="$PWD/bin:$PATH"
"$YO_SELF_BIN" build --watch --poll-ms 50 --profile --cc gcc > yo-out-log.txt 2>&1 &
watch=$!
trap 'kill $watch 2>/dev/null; wait $watch 2>/dev/null; rm -f yo-out-log.txt' EXIT
rounds() { grep -c "^profile: watch round" yo-out-log.txt; }

# after <number of rounds>: until one more is done. The watch looks at the files a
# moment after the first round, so an edit that came too early is made again.
after() {
  for i in $(seq 1 2400); do
    [ "$(rounds)" -gt "$1" ] && return
    kill -0 $watch 2>/dev/null || break
    [ -n "$2" ] && [ $((i % 100)) = 0 ] && touch "$2"
    sleep 0.1
  done
  echo "no round after $1"; cat yo-out-log.txt; exit 1
}
warned() { echo "$1: $(grep -c 'has a known fault' yo-out-log.txt) warnings so far"; }

after 0
warned "round 1"
yo-out/*/bin/program
echo 'words :: (fn() -> &(str, static))("the new text of round 2"); export(words);' > src/words.yo
after 1 src/words.yo
warned "round 2"
yo-out/*/bin/program
