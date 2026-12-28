// Written by tests/internal/yir-printer.test.yo (YO_YIR_RECORD=1).
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
typedef struct { void (*resume)(void*); } vtable;
#define __YO_FUTURE_PREFIX int state; const vtable* vt; int32_t ctx;
typedef struct { int32_t n; } work;
typedef struct { int32_t ctx; } io;
typedef struct { __YO_FUTURE_PREFIX int32_t result; int32_t n; } task;
typedef struct { int32_t* __future; } handle;
enum { TAG_None, TAG_Some };
typedef struct { int tag; union { struct { int32_t value; } Some; } data; } option;
int ended = 0;
void resume(void* t) { ((task*)t)->result = ((task*)t)->n + ((task*)t)->ctx; ((task*)t)->state = -1; }
const vtable steps = { resume };
void task_init(task* t, work w) { *t = (task){ .state = 0, .vt = &steps, .n = w.n }; }
task* task_new(work w) { task* t = malloc(sizeof(task)); task_init(t, w); return t; }
void task_dispose_in_place(void* t) { ended++; }
void __yo_sm_stack_release(void* t, void (*dispose)(void*), size_t size) { dispose(t); }
void __yo_decr_rc(void* t) { task_dispose_in_place(t); free(t); }
void __yo_join_handle_release_raw(void* t) { __yo_decr_rc(t); }
void __yo_future_set_io(void* t, const void* from, size_t size) { ((task*)t)->ctx = ((const io*)from)->ctx; }
void finish(void* t) { ((task*)t)->vt->resume(t); }
void run_until(io from, void* t) { if (((task*)t)->state == 0) finish(t); }
void spawn(io from, void* t) { ((task*)t)->state = 1; }
task* started(work p0) {
  task* __yo_l0;
  work __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((task*)task_new(__yo_l1)); // 2
  return __yo_l0; // 3
}
task* boxed(task* p0) {
  task* __yo_l0;
  task* __yo_l1;
  __yo_l1 = p0;
  __yo_l0 = ((task*)__yo_l1); // 2
  return __yo_l0; // 3
}
int32_t awaited(work p0, io p1) {
  int32_t __yo_l0;
  work __yo_l1;
  io __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  task __yo_t0; // 2
  task_init(&__yo_t0, __yo_l1); // 2
  io __yo_t1; // 2
  __yo_t1 = __yo_l2; // 2
  if ((&__yo_t0)->state == 0 && (&__yo_t0)->vt && (&__yo_t0)->vt->resume) __yo_future_set_io((void*)(&__yo_t0), (const void*)&__yo_t1, sizeof(__yo_t1)); // 2
  run_until(__yo_t1, (&__yo_t0)); // 2
  int32_t __yo_t2; // 2
  __yo_t2 = (&__yo_t0)->result; // 2
  __yo_sm_stack_release((void*)&__yo_t0, task_dispose_in_place, sizeof(__yo_t0)); // 2
  __yo_l0 = __yo_t2; // 2
  return __yo_l0; // 3
}
int32_t awaited_cell(task* p0, io p1) {
  int32_t __yo_l0;
  task* __yo_l1;
  io __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  task* __yo_t0; // 2
  __yo_t0 = __yo_l1; // 2
  io __yo_t1; // 2
  __yo_t1 = __yo_l2; // 2
  if (__yo_t0->state == 0 && __yo_t0->vt && __yo_t0->vt->resume) __yo_future_set_io((void*)__yo_t0, (const void*)&__yo_t1, sizeof(__yo_t1)); // 2
  run_until(__yo_t1, __yo_t0); // 2
  int32_t __yo_t2; // 2
  __yo_t2 = __yo_t0->result; // 2
  __yo_decr_rc((void*)__yo_t0); // 2
  __yo_l0 = __yo_t2; // 2
  return __yo_l0; // 3
}
void awaited_unit(work p0, io p1) {
  work __yo_l1;
  io __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  task __yo_t0; // 2
  task_init(&__yo_t0, __yo_l1); // 2
  io __yo_t1; // 2
  __yo_t1 = __yo_l2; // 2
  if ((&__yo_t0)->state == 0 && (&__yo_t0)->vt && (&__yo_t0)->vt->resume) __yo_future_set_io((void*)(&__yo_t0), (const void*)&__yo_t1, sizeof(__yo_t1)); // 2
  run_until(__yo_t1, (&__yo_t0)); // 2
  __yo_sm_stack_release((void*)&__yo_t0, task_dispose_in_place, sizeof(__yo_t0)); // 2
  return; // 3
}
handle spawned(work p0, io p1) {
  handle __yo_l0;
  work __yo_l1;
  io __yo_l2;
  __yo_l1 = p0;
  __yo_l2 = p1;
  task* __yo_t0; // 2
  __yo_t0 = task_new(__yo_l1); // 2
  io __yo_t1; // 2
  __yo_t1 = __yo_l2; // 2
  __yo_future_set_io((void*)__yo_t0, (const void*)&__yo_t1, sizeof(__yo_t1)); // 2
  spawn(__yo_t1, __yo_t0); // 2
  __yo_l0 = ((handle){ .__future = (int32_t*)__yo_t0 }); // 2
  return __yo_l0; // 3
}
option joined(handle p0) {
  option __yo_l0;
  handle __yo_l1;
  __yo_l1 = p0;
  void* __yo_t0; // 2
  __yo_t0 = (void*)__yo_l1.__future; // 2
  struct __yo_t0_cell { __YO_FUTURE_PREFIX int32_t result; }; // 2
  struct __yo_t0_cell* __yo_t1; // 2
  __yo_t1 = (struct __yo_t0_cell*)__yo_t0; // 2
  if (__yo_t1->state != -1 && __yo_t1->state != -2) finish(__yo_t0); // 2
  option __yo_t2; // 2
  if (__yo_t1->state == -1) { // 2
    __yo_t2 = ((option){ .tag = TAG_Some, .data = { .Some = { .value = __yo_t1->result } } }); // 2
  } else __yo_t2 = ((option){ .tag = TAG_None }); // 2
  __yo_join_handle_release_raw(__yo_t0); // 2
  __yo_l0 = __yo_t2; // 2
  return __yo_l0; // 3
}
int main(void) {
  io from = { 100 };
  awaited_unit((work){ 1 }, from);
  printf("%d %d", awaited((work){ 2 }, from), awaited_cell(boxed(started((work){ 3 })), from));
  handle left = spawned((work){ 4 }, from);
  handle aborted = spawned((work){ 5 }, from);
  ((task*)aborted.__future)->state = -2;
  option some = joined(left), none = joined(aborted);
  printf(" %d %d %d ended %d\n", some.tag == TAG_Some, some.data.Some.value, none.tag == TAG_None, ended);
  return 0;
}
