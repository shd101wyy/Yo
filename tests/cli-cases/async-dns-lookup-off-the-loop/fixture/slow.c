// A resolver that takes SLOW_DNS_SECONDS to fail, in place of the C library's:
// the program's own definition is the one its runtime calls.
#include <netdb.h>
#include <stdlib.h>
#include <unistd.h>
int getaddrinfo(const char* node, const char* service, const struct addrinfo* hints, struct addrinfo** result) {
  (void)node;
  (void)service;
  (void)result;
  if (hints && (hints->ai_flags & AI_NUMERICHOST)) return EAI_NONAME;
  const char* seconds = getenv("SLOW_DNS_SECONDS");
  sleep(seconds ? (unsigned)atoi(seconds) : 600);
  return EAI_AGAIN;
}
