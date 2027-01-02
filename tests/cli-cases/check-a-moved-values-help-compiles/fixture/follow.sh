# For each program: the copy that the help of E0901 names, and the verdict on the program that writes it.
for f in string box rc; do
  copy=$("$YO_SELF_BIN" check $f.yo 2>&1 | grep '^help: `snack`' | grep -oE '[A-Z][A-Za-z]*\.clone\([^.)]*\)' | tail -n 1)
  awk -v copy="$copy" '/eat\(snack\)/ && !done { sub(/eat\(snack\)/, "eat(@)"); i = index($0, "@"); $0 = substr($0, 1, i - 1) copy substr($0, i + 1); done = 1 } 1' $f.yo > followed.yo
  if "$YO_SELF_BIN" check followed.yo > log.txt 2>&1; then echo "$f: $copy compiles"; else echo "$f: $copy does not compile"; grep '^error' log.txt; fi
done
rm -f followed.yo log.txt
