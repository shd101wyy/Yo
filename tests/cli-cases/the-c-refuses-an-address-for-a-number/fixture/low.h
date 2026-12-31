static inline int low_bits(void *address) {
  return address != 0 && (int)address == 0;
}
