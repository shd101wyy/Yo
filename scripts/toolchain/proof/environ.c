// `environ` and `__environ` are one object of glibc. A program that takes a copy of the one must see what `setenv` does
// through the other: the stubs keep their one address (scripts/toolchain/glibc-stubs.py).
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
extern char **environ;
static const char *in_environ(void) {
  for (char **e = environ; *e; e++)
    if (!strncmp(*e, "YO=", 3)) return *e + 3;
  return "none";
}
int main(void) {
  printf("%s ", in_environ());
  setenv("YO", "2", 1);
  for (int i = 0; i < 100; i++) {
    char name[16];
    snprintf(name, sizeof name, "V%d", i);
    setenv(name, "x", 1);
  }
  printf("%s %s\n", in_environ(), getenv("YO"));
  return 0;
}
