/* afa9-mallocs.so — counts the heap calls of the program it is preloaded into
 * (VERDICTS-119). A Yo program built with the default allocator on Linux
 * calls libc malloc/calloc/realloc/free directly (`#define __yo_malloc
 * malloc` in the emitted C), so this sees every heap operation. The counts
 * are printed at exit, to stderr, as one line:
 *   afa9-mallocs malloc=N calloc=N realloc=N free=N memalign=N aligned=N
 * The real work goes to glibc's own __libc_* entry points, so nothing here
 * recurses. Plain counters: the measured programs run one thread of Yo code.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <malloc.h>

extern void* __libc_malloc(size_t);
extern void __libc_free(void*);
extern void* __libc_calloc(size_t, size_t);
extern void* __libc_realloc(void*, size_t);
extern void* __libc_memalign(size_t, size_t);

static unsigned long long n_malloc, n_calloc, n_realloc, n_free, n_memalign, n_aligned;
static __thread int busy;

__attribute__((destructor)) static void afa9_report(void) {
  fprintf(stderr,
          "afa9-mallocs malloc=%llu calloc=%llu realloc=%llu free=%llu memalign=%llu aligned=%llu\n",
          n_malloc, n_calloc, n_realloc, n_free, n_memalign, n_aligned);
  fflush(stderr);
}

void* malloc(size_t n) {
  if (!busy) { busy = 1; n_malloc++; busy = 0; }
  return __libc_malloc(n);
}
void free(void* p) {
  if (p && !busy) { busy = 1; n_free++; busy = 0; }
  __libc_free(p);
}
void* calloc(size_t a, size_t b) {
  if (!busy) { busy = 1; n_calloc++; busy = 0; }
  return __libc_calloc(a, b);
}
void* realloc(void* p, size_t n) {
  if (!busy) { busy = 1; n_realloc++; busy = 0; }
  return __libc_realloc(p, n);
}
void* memalign(size_t a, size_t n) {
  if (!busy) { busy = 1; n_memalign++; busy = 0; }
  return __libc_memalign(a, n);
}
void* aligned_alloc(size_t a, size_t n) {
  if (!busy) { busy = 1; n_aligned++; busy = 0; }
  return __libc_memalign(a, n);
}
