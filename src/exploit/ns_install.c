// ns_install: enter adbd's mount namespace and install su into /product/bin
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <unistd.h>
#include <sys/wait.h>

static int copy_file(const char *src, const char *dst)
{
    int in = open(src, O_RDONLY | O_CLOEXEC);
    if (in < 0) { perror("open src"); return -1; }
    int out = open(dst, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0755);
    if (out < 0) { perror("open dst"); close(in); return -1; }
    char buf[4096];
    ssize_t n;
    while ((n = read(in, buf, sizeof buf)) > 0) {
        char *p = buf;
        ssize_t left = n;
        while (left > 0) {
            ssize_t w = write(out, p, (size_t)left);
            if (w <= 0) { perror("write"); close(in); close(out); return -1; }
            p += w; left -= w;
        }
    }
    close(in);
    if (fchmod(out, 0755) != 0) perror("fchmod");
    if (fchown(out, 0, 0) != 0) perror("fchown");
    close(out);
    return 0;
}

int main(int argc, char **argv)
{
    pid_t pid;
    char path[64];

    if (argc > 1) pid = (pid_t)atoi(argv[1]);
    else {
        // find adbd
        pid = -1;
        for (int p = 2; p < 100000; p++) {
            char comm[32];
            snprintf(path, sizeof path, "/proc/%d/comm", p);
            int fd = open(path, O_RDONLY | O_CLOEXEC);
            if (fd < 0) continue;
            ssize_t n = read(fd, comm, sizeof comm - 1);
            close(fd);
            if (n <= 0) continue;
            comm[n] = 0;
            if (strncmp(comm, "adbd", 4) == 0) { pid = p; break; }
        }
    }
    if (pid <= 1) { fprintf(stderr, "adbd not found\n"); return 1; }

    snprintf(path, sizeof path, "/proc/%d/ns/mnt", pid);
    int nsfd = open(path, O_RDONLY | O_CLOEXEC);
    if (nsfd < 0) { perror("open ns"); return 2; }
    if (setns(nsfd, CLONE_NEWNS) != 0) { perror("setns"); return 3; }
    close(nsfd);

    if (mount("tmpfs", "/product/bin", "tmpfs", 0, "mode=0755,size=1m") != 0 &&
        errno != EBUSY) {
        perror("mount tmpfs");
        return 4;
    }
    if (copy_file("/data/local/tmp/su", "/product/bin/su") != 0)
        return 5;

    if (fork() == 0) {
        execl("/system/bin/chcon", "chcon", "u:object_r:system_file:s0",
              "/product/bin/su", (char *)NULL);
        _exit(127);
    }
    wait(NULL);

    printf("installed /product/bin/su in adbd(%d) mnt ns\n", pid);
    return 0;
}
