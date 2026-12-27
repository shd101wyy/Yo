// One fault for each sanitizer (scripts/toolchain/prove-yo-cc.sh); FAULT_<name> chooses it.
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef FAULT_address
__attribute__((noinline)) int fault_address(int *p) { return p[4]; }
int main(void) { return fault_address(calloc(4, sizeof(int))) == 1234567; }
#endif
#ifdef FAULT_undefined
__attribute__((noinline)) int fault_undefined(int n) { return 2147483647 + n; }
int main(int argc, char **argv) { return fault_undefined(argc) == 1234567; }
#endif
#ifdef FAULT_thread
static int shared;
static void *fault_thread(void *unused) {
  shared++;
  return unused;
}
int main(void) {
  pthread_t t;
  pthread_create(&t, 0, fault_thread, 0);
  shared++;
  pthread_join(t, 0);
  return 0;
}
#endif
#ifdef FAULT_memory
__attribute__((noinline)) int fault_memory(int *p) {
  if (*p) puts("set");
  return 0;
}
int main(void) { return fault_memory(malloc(sizeof(int))); }
#endif
#ifdef FAULT_leak
__attribute__((noinline)) void fault_leak(void) { *(volatile char *)malloc(7) = 1; }
int main(void) {
  fault_leak();
  return 0;
}
#endif
