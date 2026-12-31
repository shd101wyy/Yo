/* Its second argument is the width of a bit-field: C takes a constant there. */
#define shift_left(x, n) ((int)(((x) << (n)) + 0 * (int)sizeof(struct { int bits : (n) + 1; })))
