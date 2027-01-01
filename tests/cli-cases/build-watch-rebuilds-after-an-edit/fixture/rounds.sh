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
# One edit can make two rounds: under load the watch sees the `touch` too. So the
# program of a round is waited for, by its name.
says() {
  echo "$1"
  for i in $(seq 1 2400); do
    ls yo-out/*/bin/$2 > /dev/null 2>&1 && break
    kill -0 $watch 2>/dev/null || break
    sleep 0.1
  done
  yo-out/*/bin/$2 || { cat yo-out-log.txt; exit 1; }
}
# The new text comes in one step: a poll between the emptying of the file and the
# writing would be a round of its own, for an empty module.
edit() { mkdir -p yo-out; echo "$2" > yo-out/edit; mv yo-out/edit "$1"; }

after 0
says "round 1" one
n=$(rounds); edit src/words.yo 'words :: (fn() -> &(str, static))("the new text of round 2"); export(words);'
after $n src/words.yo
says "round 2" one
n=$(rounds); edit settings.yo 'program_name :: "three"; export(program_name);'
after $n settings.yo
says "round 3" three
