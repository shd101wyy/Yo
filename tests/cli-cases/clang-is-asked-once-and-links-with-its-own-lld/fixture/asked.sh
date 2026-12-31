real="$(command -v clang || command -v cc)"
mkdir -p tools
cat > tools/clang <<X
#!/bin/sh
case "\$*" in
  "-###"*) echo "one question" >> "$PWD/tools/asked"
    cat >&2 <<T
clang version 21.1.7
Target: x86_64-unknown-linux-gnu
InstalledDir: $PWD/tools
 "$PWD/tools/clang-21" "-cc1" "-x" "c" "-"
 "$(command -v ld)" "-L/usr/lib" "-lc"
T
    exit ;;
  --version|-print*) echo "\$1" >> "$PWD/tools/asked"; exec "$real" "\$@" ;;
esac
for a in "\$@"; do
  shift
  if [ "\$a" = -fuse-ld=lld ]; then echo "linked with lld" >> "$PWD/tools/asked"; else set -- "\$@" "\$a"; fi
done
exec "$real" "\$@"
X
printf '#!/bin/sh\n' > tools/ld.lld
chmod +x tools/clang tools/ld.lld
export YO_STD="$REPO_ROOT/std" PATH="$PWD/tools:$PATH" YO_BUILD_NO_CACHE=1
"$YO_SELF_BIN" build --cc clang > log.txt 2>&1 || cat log.txt
# Elsewhere clang chooses the linker.
[ "$(uname)" = Linux ] || echo "linked with lld" >> tools/asked
echo "a build of two programs, one with a word for the linker:"
cat tools/asked
yo-out/*/bin/one
yo-out/*/bin/two
rm log.txt
