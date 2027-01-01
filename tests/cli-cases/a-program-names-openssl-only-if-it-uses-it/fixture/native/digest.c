#include <stddef.h>
/* As <openssl/sha.h> has it, whose directory a C library names itself. */
unsigned char *SHA256(const unsigned char *data, size_t size, unsigned char *out);
int digest_answer(void);
int digest_answer(void) {
  unsigned char out[32];
  SHA256((const unsigned char *)"a", 1, out);
  return out[0];
}
