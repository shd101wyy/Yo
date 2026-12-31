/* Uses stdio, malloc, threads, a thread-local, libm and a 128-bit division (compiler-rt's __udivti3), so a link that
 * misses any part of the C library or of compiler-rt fails. `add` comes from add.ll. */
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int add(int a, int b);

static _Thread_local int mine = 1;

static void *worker(void *arg) {
  mine += *(int *)arg;
  *(int *)arg = mine;
  return NULL;
}

int main(int argc, char **argv) {
  (void)argv;
  int n = 41;
  pthread_t t;
  if (pthread_create(&t, NULL, worker, &n) != 0 || pthread_join(t, NULL) != 0) return 1;
  char *s = malloc(16);
  if (s == NULL) return 1;
  strcpy(s, "yo-cc");
  unsigned __int128 big = ((unsigned __int128)1 << 100) / (unsigned)(argc + 2);
  printf("%s %d %d %.3f %llu\n", s, n, add(argc, 2), sqrt((double)(argc + 1)), (unsigned long long)(big >> 64));
  free(s);
  return 0;
}
