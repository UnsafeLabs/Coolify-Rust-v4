#include "../include/cwp.h"
#include "syscall.h"

#if defined(__linux__) && defined(__x86_64__)
void _start(void)
{
    static const char banner[] = "coolify-agent cwp skeleton\n";

    (void)cwp_syscall3(CWP_SYS_WRITE, 1, (long)banner, sizeof(banner) - 1u);
    (void)cwp_syscall1(CWP_SYS_EXIT, 0);

    for (;;) {
    }
}
#else
int main(void)
{
    return CWP_OK;
}
#endif
