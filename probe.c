#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <unistd.h>
#include <time.h>
static uint64_t calls;
#if defined(__APPLE__)
#include <libproc.h>
typedef void(malloc_logger_t)(uint32_t,uintptr_t,uintptr_t,uintptr_t,uintptr_t,uint32_t);
extern malloc_logger_t *malloc_logger;
static malloc_logger_t *before;
static void count(uint32_t t,uintptr_t a,uintptr_t b,uintptr_t c,uintptr_t r,uint32_t s){ if(t&2)__atomic_fetch_add(&calls,1,__ATOMIC_RELAXED); if(before)before(t,a,b,c,r,s+1);}
static int64_t instructions(void){struct rusage_info_v4 i; if(proc_pid_rusage(getpid(),RUSAGE_INFO_V4,(rusage_info_t*)&i))return -1; return (int64_t)i.ri_instructions;}
static void begin(void){before=malloc_logger;malloc_logger=count;}
#else
#include <linux/perf_event.h>
#include <sys/syscall.h>
#include <sys/ioctl.h>
#include <errno.h>
extern void*__libc_malloc(size_t);extern void*__libc_calloc(size_t,size_t);extern void*__libc_realloc(void*,size_t);extern void*__libc_memalign(size_t,size_t);
#define C __atomic_fetch_add(&calls,1,__ATOMIC_RELAXED)
void*malloc(size_t n){C;return __libc_malloc(n);}
void*calloc(size_t a,size_t b){C;return __libc_calloc(a,b);}
void*realloc(void*p,size_t n){C;return __libc_realloc(p,n);}
int posix_memalign(void**o,size_t a,size_t n){C;*o=__libc_memalign(a,n);return *o?0:ENOMEM;}
void*aligned_alloc(size_t a,size_t n){C;return __libc_memalign(a,n);}
static int fd=-1,err;
static void begin(void){struct perf_event_attr a;memset(&a,0,sizeof a);a.size=sizeof a;a.type=PERF_TYPE_HARDWARE;a.config=PERF_COUNT_HW_INSTRUCTIONS;a.inherit=1;a.exclude_kernel=1;a.exclude_hv=1;fd=syscall(SYS_perf_event_open,&a,0,-1,-1,0);err=errno;}
static int64_t instructions(void){uint64_t v;if(fd<0)return -err;if(read(fd,&v,8)!=8)return -1;return v;}
#endif
__attribute__((constructor)) static void start(void){begin();}
__attribute__((destructor)) static void end(void){const char*p=getenv("SPEED_PROBE");if(!p)return;struct rusage u;getrusage(RUSAGE_SELF,&u);uint64_t n=calls;int64_t i=instructions();FILE*f=fopen(p,"a");if(!f)return;fprintf(f,"{\"pid\":%d,\"allocations\":%llu,\"instructions\":%lld,\"cpu\":%lld}\n",getpid(),(unsigned long long)n,(long long)i,(long long)((u.ru_utime.tv_sec+u.ru_stime.tv_sec)*1000000000LL+(u.ru_utime.tv_usec+u.ru_stime.tv_usec)*1000LL));fclose(f);}
