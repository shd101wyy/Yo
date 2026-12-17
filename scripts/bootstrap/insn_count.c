// insn_count.c — user-space instruction count of a command and every thread and
// child it starts: a minimal `perf stat -x, -e instructions:u` over
// perf_event_open(2), for boxes without a `perf` binary. Linux only. The
// evaluator work ratchet's instruction leg (scripts/bootstrap/eval_work_ratchet.sh)
// builds and runs it; it is also the measuring tool of
// plans/backlog/EVALUATOR_PERFORMANCE.md (that study's tools/pe).
//
//   cc -O2 -o /tmp/insn_count scripts/bootstrap/insn_count.c
//   /tmp/insn_count <outfile|-> <command> [args...]
//
// Writes `<count>,,instructions:u,,` (the line `perf stat -x,` prints) to
// <outfile>, or `instructions:u <count>` to stderr for `-`, and exits with the
// command's status (128 + the signal number if a signal ended it).
//
// Exits 125 without running the command when the counter cannot be opened: no
// PMU (a hypervisor that hides it, e.g. GitHub's runners: "PMU not available due
// to virtualization"), or kernel.perf_event_paranoid above 2. Callers probe
// with `insn_count - true` and skip on 125. A count that the kernel had to
// multiplex with other events (time_running < time_enabled) is scaled by the
// kernel's ratio and reported on stderr as such: it is an estimate, not a count.
#define _GNU_SOURCE
#include <errno.h>
#include <linux/perf_event.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char **argv) {
  if (argc < 3) {
    fprintf(stderr, "usage: insn_count <outfile|-> <command> [args...]\n");
    return 2;
  }
  struct perf_event_attr a;
  memset(&a, 0, sizeof a);
  a.type = PERF_TYPE_HARDWARE;
  a.size = sizeof a;
  a.config = PERF_COUNT_HW_INSTRUCTIONS;
  a.read_format = PERF_FORMAT_TOTAL_TIME_ENABLED | PERF_FORMAT_TOTAL_TIME_RUNNING;
  a.disabled = 1;       // armed by the exec below, not by our own fork/wait
  a.enable_on_exec = 1;
  a.inherit = 1;        // threads and children are counted into this fd
  a.exclude_kernel = 1; // :u
  a.exclude_hv = 1;
  // pid 0 = this process; the child below inherits the (disabled) counter
  // across fork and enables it at exec.
  int fd = (int)syscall(SYS_perf_event_open, &a, 0, -1, -1, 0);
  if (fd < 0) {
    fprintf(stderr, "insn_count: perf_event_open(instructions:u): %s\n", strerror(errno));
    return 125;
  }
  pid_t p = fork();
  if (p < 0) {
    perror("insn_count: fork");
    return 125;
  }
  if (p == 0) {
    execvp(argv[2], argv + 2);
    fprintf(stderr, "insn_count: exec %s: %s\n", argv[2], strerror(errno));
    _exit(127);
  }
  int st = 0;
  while (waitpid(p, &st, 0) < 0 && errno == EINTR) {
  }
  uint64_t v[3] = {0, 0, 0}; // value, time_enabled, time_running
  if (read(fd, v, sizeof v) != (ssize_t)sizeof v) {
    fprintf(stderr, "insn_count: reading the counter failed\n");
    return 125;
  }
  uint64_t n = v[0];
  if (v[2] != 0 && v[2] < v[1]) {
    n = (uint64_t)((double)v[0] * ((double)v[1] / (double)v[2]));
    fprintf(stderr, "insn_count: multiplexed (ran %.1f%% of the time); the count is scaled\n",
            100.0 * (double)v[2] / (double)v[1]);
  }
  if (strcmp(argv[1], "-") == 0) {
    fprintf(stderr, "instructions:u %llu\n", (unsigned long long)n);
  } else {
    FILE *f = fopen(argv[1], "w");
    if (!f) {
      fprintf(stderr, "insn_count: %s: %s\n", argv[1], strerror(errno));
      return 125;
    }
    fprintf(f, "%llu,,instructions:u,,\n", (unsigned long long)n);
    fclose(f);
  }
  if (WIFSIGNALED(st)) return 128 + WTERMSIG(st);
  return WEXITSTATUS(st);
}
