export YO_STD="$REPO_ROOT/std"
for p in hello threads terminal task own; do
  "$YO_SELF_BIN" compile $p.yo --emit-c-to $p.c -o $p.out > log.txt 2>&1 || cat log.txt
  echo "helpers in $p: $(grep -c 'include <termios.h>' $p.c)"
  ./$p.out
done
rm -f *.c *.out log.txt
