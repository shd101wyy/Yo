#ifndef OBJECTS_H
#define OBJECTS_H
/* Not the types and spellings that objects.yo gives them. */
#define SUM 200 - 1
#define TWO 2
static unsigned seven = 7;
typedef struct { int b; int n; } Flag;
static inline Flag flag(void) { Flag f = {2, 2}; return f; }
#endif
