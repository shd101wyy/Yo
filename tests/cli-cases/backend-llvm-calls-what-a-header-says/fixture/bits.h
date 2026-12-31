typedef struct Flags { unsigned int low : 3; int plain; } Flags;
static inline Flags make_flags(void) { Flags f = { 5, 42 }; return f; }
