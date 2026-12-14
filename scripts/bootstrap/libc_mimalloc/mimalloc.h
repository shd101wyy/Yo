/* A stand-in <mimalloc.h> that maps the mi_* entry points the emitted C uses
 * onto the C library's allocator. For ONE use: the evaluator work ratchet
 * (scripts/bootstrap/eval_work_ratchet.sh, the memory-ratchet job in
 * .github/workflows/test.yml) recompiles CI's mimalloc-flavored stage-2 C on
 * the C library's malloc, so an LD_PRELOAD counter sees every allocation:
 *
 *   clang ... -I scripts/bootstrap/libc_mimalloc /tmp/stage2/yo-stage2.c ...
 *
 * The emitted C has no silent fallback (a missing <mimalloc.h> fails at its #include,
 * issues/retired/explicit-allocator-mimalloc-falls-back-to-malloc-when-vendor-is-missing.md),
 * so asking for the C library's heap is this explicit include path. */
#ifndef YO_LIBC_MIMALLOC_SHIM_H
#define YO_LIBC_MIMALLOC_SHIM_H
#include <stdlib.h>
#define mi_malloc malloc
#define mi_calloc calloc
#define mi_realloc realloc
#define mi_free free
#define mi_aligned_alloc aligned_alloc
/* std/heap/mimalloc.yo, the compiler's declared heap on Linux, calls
 * mi_malloc and mi_realloc for an alignment of 16 or less and the aligned pair
 * above it. An alignment of 16 or less is malloc's own; a larger one is C11
 * aligned_alloc with the size rounded up to it. A block of either is released
 * by free, so mi_free stays free. */
static inline void* mi_malloc_aligned(size_t size, size_t alignment) {
  if (alignment <= 16) return malloc(size);
  if (size > (size_t)-1 - (alignment - 1)) return NULL;
  return aligned_alloc(alignment, (size + alignment - 1) / alignment * alignment);
}
static inline void* mi_realloc_aligned(void* p, size_t newsize, size_t alignment) {
  /* The compiler's heap reallocates only the plain family (alignment 16). */
  if (alignment <= 16) return realloc(p, newsize);
  return NULL;
}
#endif
