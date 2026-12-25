/* No C library: the object and link steps of the targets whose sysroots come at a later stage. */
int entry(void);
int entry(void) { return 42; }
int main(void) { return entry(); }
