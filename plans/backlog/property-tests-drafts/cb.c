#include <stdint.h>
#include <unistd.h>
#include <stdlib.h>
uint64_t n; 
__attribute__((no_sanitize("coverage"))) void __sanitizer_cov_trace_pc(void){ if(++n==0xffffffffffffffull){abort();} }
__attribute__((destructor)) void e(void){ char b[40]; int i=40; uint64_t m=n; b[--i]='\n'; while(m){b[--i]='0'+m%10;m/=10;} write(2,b+i,40-i);}
