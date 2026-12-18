// cpu_sample.c — a whole-stack CPU sampling profiler as an LD_PRELOAD, for boxes
// without `perf`. Linux/glibc only. The profiler of
// plans/backlog/EVALUATOR_PERFORMANCE.md; read its output with prof.py and cats.py.
//
//   cc -O2 -shared -fPIC -o /tmp/cpu_sample.so scripts/bootstrap/cpu_sample.c
//   export YO_CPU_SAMPLE_OUT=/tmp/run.samples YO_CPU_SAMPLE_US=10000   # the period; default 20000
//   LD_PRELOAD=/tmp/cpu_sample.so <yo binary> check src/main.yo --std-path ./std
//   python3 scripts/bootstrap/prof.py /tmp/run.samples <yo binary> fidmap.tsv . > run.prof.txt
//   python3 scripts/bootstrap/cats.py /tmp/run.samples > run.cats.txt
//
// Writes <out> (the samples), <out>.maps (/proc/self/maps at exit, to symbolize)
// and <out>.total (`samples=N period_us=P truncated=T`). Profile a clean -O2
// build with frame symbols: the stage-2 C recompiled by clang -O2 (the work
// ratchet's recipe) keeps `yo_id_…` names; emit that C with
// YO_DEBUG_FN_ORIGIN=1 and run scripts/bootstrap/fid_name_map.py on it for the
// fidmap that names them. An instrumented hot leaf (entry counters) is not a
// clean binary: it stops inlining and inflates that leaf's share.
//
// Only the first process samples: the variable is removed from the environment
// once the file is open, so children (sh, z3) that inherit LD_PRELOAD do not
// truncate it. The process must leave through exit(), not _exit(), for the
// destructor to flush. 6,000 frames deep is enough for the evaluator (its
// median stack is ~130 frames, the deepest seen ~500); `truncated` counts the rest.
//
// Mechanism: a per-thread CLOCK_THREAD_CPUTIME_ID timer delivers SIGPROF to the thread that burned the
// time; the handler records backtrace() as u64 n followed by n return addresses.
#define _GNU_SOURCE
#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
#include <dlfcn.h>

#define DEPTH 6000
static int out_fd = -1;
static long period_us = 20000;
static uint64_t buf[1 << 20];
static size_t buf_n;
static uint64_t n_samples, n_trunc;
static volatile int busy;
static const char *out_path;

static void flush_buf(void) {
  if (out_fd >= 0 && buf_n) { ssize_t w = write(out_fd, buf, buf_n * 8); (void)w; }
  buf_n = 0;
}

static void on_prof(int sig, siginfo_t *si, void *uc) {
  (void)sig; (void)si; (void)uc;
  if (__sync_lock_test_and_set(&busy, 1)) return;
  static void *frames[DEPTH];
  int n = backtrace(frames, DEPTH);
  if (n == DEPTH) n_trunc++;
  if (buf_n + n + 1 > sizeof buf / 8) flush_buf();
  buf[buf_n++] = (uint64_t)n;
  for (int i = 0; i < n; i++) buf[buf_n++] = (uint64_t)(uintptr_t)frames[i];
  n_samples++;
  __sync_lock_release(&busy);
}

static void arm_thread_timer(void) {
  struct sigevent sev; memset(&sev, 0, sizeof sev);
  sev.sigev_notify = SIGEV_THREAD_ID; sev.sigev_signo = SIGPROF;
  sev._sigev_un._tid = (pid_t)syscall(SYS_gettid);
  timer_t t;
  if (timer_create(CLOCK_THREAD_CPUTIME_ID, &sev, &t) != 0) return;
  struct itimerspec its; its.it_interval.tv_sec = period_us / 1000000; its.it_interval.tv_nsec = (period_us % 1000000) * 1000;
  its.it_value = its.it_interval;
  timer_settime(t, 0, &its, NULL);
}

struct tramp { void *(*fn)(void *); void *arg; };
static void *tramp_fn(void *p) {
  struct tramp t = *(struct tramp *)p; free(p);
  if (out_fd >= 0) arm_thread_timer();
  return t.fn(t.arg);
}

int pthread_create(pthread_t *th, const pthread_attr_t *attr, void *(*fn)(void *), void *arg) {
  static int (*real)(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *);
  if (!real) real = dlsym(RTLD_NEXT, "pthread_create");
  struct tramp *t = malloc(sizeof *t); t->fn = fn; t->arg = arg;
  return real(th, attr, tramp_fn, t);
}

__attribute__((constructor)) static void init(void) {
  void *f[4]; backtrace(f, 4);
  const char *p = getenv("YO_CPU_SAMPLE_OUT");
  const char *u = getenv("YO_CPU_SAMPLE_US");
  if (u && *u) period_us = atol(u);
  if (!(p && *p)) return;
  out_fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0644);
  // Child processes (system(), spawned solvers) inherit LD_PRELOAD and would truncate the file: only the
  // first process samples.
  static char path_copy[4096]; strncpy(path_copy, p, sizeof path_copy - 1); out_path = path_copy;
  unsetenv("YO_CPU_SAMPLE_OUT");
  struct sigaction sa; memset(&sa, 0, sizeof sa);
  sa.sa_sigaction = on_prof; sa.sa_flags = SA_SIGINFO | SA_RESTART; sigemptyset(&sa.sa_mask);
  sigaction(SIGPROF, &sa, NULL);
  arm_thread_timer();
}

__attribute__((destructor)) static void fini(void) {
  const char *p = out_path;
  if (!p || out_fd < 0) return;
  signal(SIGPROF, SIG_IGN);
  flush_buf();
  char path[4096]; snprintf(path, sizeof path, "%s.maps", p);
  int in = open("/proc/self/maps", O_RDONLY), o = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
  char b[65536]; ssize_t r;
  while ((r = read(in, b, sizeof b)) > 0) { ssize_t w = write(o, b, r); (void)w; }
  close(in); close(o);
  char tot[128]; int l = snprintf(tot, sizeof tot, "samples=%llu period_us=%ld truncated=%llu\n", (unsigned long long)n_samples, period_us, (unsigned long long)n_trunc);
  snprintf(path, sizeof path, "%s.total", p);
  o = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644); ssize_t w = write(o, tot, l); (void)w; close(o);
}
