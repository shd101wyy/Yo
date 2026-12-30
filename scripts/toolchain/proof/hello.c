/* Uses stdio, malloc, threads, a thread-local, libm and a 128-bit division (compiler-rt's __udivti3), so a link that
 * misses any part of the C library or of compiler-rt fails. `add` comes from add.ll. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#else
#include <pthread.h>
#endif

int add(int a, int b);

static _Thread_local int mine = 1;

static void work(int *n) {
  mine += *n;
  *n = mine;
}

#ifdef _WIN32
static DWORD WINAPI worker(void *arg) {
  work(arg);
  return 0;
}

static int in_a_thread(int *n) {
  HANDLE t = CreateThread(NULL, 0, worker, n, 0, NULL);
  return t != NULL && WaitForSingleObject(t, INFINITE) == WAIT_OBJECT_0;
}
#else
static void *worker(void *arg) {
  work(arg);
  return NULL;
}

static int in_a_thread(int *n) {
  pthread_t t;
  return pthread_create(&t, NULL, worker, n) == 0 && pthread_join(t, NULL) == 0;
}
#endif

int main(int argc, char **argv) {
  (void)argv;
  int n = 41;
  if (!in_a_thread(&n)) return 1;
  char *s = malloc(16);
  if (s == NULL) return 1;
  strcpy(s, "yo-cc");
  unsigned __int128 big = ((unsigned __int128)1 << 100) / (unsigned)(argc + 2);
  printf("%s %d %d %.3f %llu\n", s, n, add(argc, 2), sqrt((double)(argc + 1)), (unsigned long long)(big >> 64));
  free(s);
  return 0;
}
