/* orphan_maker.c - M2 demo: parent exits immediately so child is adopted by PID 1 / subreaper. */
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char *argv[]) {
    int seconds = argc > 1 ? atoi(argv[1]) : 120;
    if (seconds <= 0) {
        seconds = 120;
    }

    pid_t pid = fork();
    if (pid < 0) {
        perror("fork");
        return 1;
    }
    if (pid == 0) {
        printf("child %d initial ppid=%d\n", (int)getpid(), (int)getppid());
        fflush(stdout);
        sleep(3);
        printf("child %d new ppid=%d (adopted)\n", (int)getpid(), (int)getppid());
        fflush(stdout);
        sleep((unsigned int)seconds);
        return 0;
    }

    printf("parent %d exiting immediately (orphan child %d)\n", (int)getpid(), (int)pid);
    fflush(stdout);
    return 0;
}
