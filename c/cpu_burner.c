/* cpu_burner.c - M3 busy-loop demo to drive one CPU core to ~100%. */
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char *argv[]) {
    volatile unsigned long long x = 0;

    if (argc > 1) {
        int seconds = atoi(argv[1]);
        if (seconds > 0) {
            alarm((unsigned int)seconds);
        }
    }

    printf("cpu_burner %d running\n", getpid());
    fflush(stdout);

    for (;;) {
        x++;
    }

    return 0;
}
