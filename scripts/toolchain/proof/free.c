/* No C library and no `main` (a MinGW `main` calls into the CRT): the object and link steps of the targets whose
 * sysroots come at a later stage. */
int entry(void);
int entry(void) { return 42; }
