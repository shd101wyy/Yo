# yo.sh <arguments>: run yo, and say how it ended
YO_STD="$REPO_ROOT/std" YO_OFFLINE=1 "$YO_SELF_BIN" "$@" 2>&1
echo "exit $?"
