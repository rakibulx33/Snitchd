/* zombie_maker.c - M2 demo: child exits while parent sleeps without calling wait(). */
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
        printf("child %d exiting now\n", (int)getpid());
        fflush(stdout);
        exit(0);
    }

    printf("parent %d sleeping %ds without wait() (child %d is zombie)\n",
           (int)getpid(), seconds, (int)pid);
    fflush(stdout);
    sleep((unsigned int)seconds);
    return 0;
}
