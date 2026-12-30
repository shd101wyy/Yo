/* CVE-2026-107891, its second part: the number of transitions of `[aaa…a]+++…+` grows as n*n*k, and musl counted it in an int
 * with no check. A regcomp with the fix refuses the pattern (REG_ESPACE). The program harms nothing but itself. */
#include <regex.h>
#include <stdio.h>
#include <string.h>

int main(void) {
  static char pattern[2 + 4096 + 256 + 1];
  char *p = pattern;
  *p++ = '[';
  memset(p, 'a', 4096);
  p += 4096;
  *p++ = ']';
  memset(p, '+', 256);
  regex_t r;
  int e = regcomp(&r, pattern, REG_EXTENDED);
  printf("regcomp: %s\n", e == REG_ESPACE ? "refused" : e == 0 ? "accepted" : "another error");
  return e != REG_ESPACE;
}
