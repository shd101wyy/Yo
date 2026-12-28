# Three names of one C compiler, equal to the byte and to the time of the last change: two toolchains and a `clang` of
# the system.
for t in one two; do
  mkdir -p $t/bin
  cp -p tools/cc $t/bin/yo-cc
  for triple in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu; do
    mkdir -p $t/sysroot/$triple
    touch $t/sysroot/$triple/stub
  done
done
mkdir system
cp -p tools/cc system/clang
