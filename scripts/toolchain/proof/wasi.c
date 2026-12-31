#include <stdio.h>
int main(void) {
  printf("wasi %d\n", (int)sizeof(void *));
  return 0;
}
