export YO_STD="$REPO_ROOT/std"
"$YO_SELF_BIN" build --watch --poll-ms 50 --profile > yo-out-log.txt 2>&1 &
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
says() { echo "$1"; yo-out/*/bin/$2 || { cat yo-out-log.txt; exit 1; }; }

after 0
says "round 1" one
n=$(rounds); echo 'words :: (fn() -> &(str, static))("the new text of round 2"); export(words);' > src/words.yo
after $n src/words.yo
says "round 2" one
n=$(rounds); echo 'program_name :: "three"; export(program_name);' > settings.yo
after $n settings.yo
# The round may be one more of the edit before, which `after` can make twice.
until ls yo-out/*/bin/three > /dev/null 2>&1; do after "$(rounds)" settings.yo; done
says "round 3" three
