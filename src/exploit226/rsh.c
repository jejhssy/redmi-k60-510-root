// rsh: root client for rootd
//   rsh cmd args...   -> run as root, print output
//   rsh               -> interactive root shell (pipe stdin/stdout)
#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#define SOCK_PATH "/data/local/tmp/.root.sock"

static int connect_root(void)
{
    int s;
    struct sockaddr_un a;

    s = socket(AF_UNIX, SOCK_STREAM, 0);
    if (s < 0) { perror("socket"); return -1; }

    memset(&a, 0, sizeof a);
    a.sun_family = AF_UNIX;
    snprintf(a.sun_path, sizeof a.sun_path, "%s", SOCK_PATH);

    if (connect(s, (struct sockaddr *)&a, sizeof a) != 0) {
        perror("connect");
        close(s);
        return -1;
    }
    return s;
}

int main(int argc, char **argv)
{
    int s = connect_root();
    char buf[4096];
    ssize_t n;

    if (s < 0)
        return 2;

    if (argc > 1) {
        for (int i = 1; i < argc; i++)
            dprintf(s, "%s%s", argv[i], i + 1 < argc ? " " : "\n");
        shutdown(s, SHUT_WR);
        while ((n = read(s, buf, sizeof buf)) > 0)
            if (write(1, buf, (size_t)n) != n) break;
        return 0;
    }

    /* interactive: ask daemon for a shell, then pipe both ways */
    if (write(s, "sh -i\n", 6) != 6) { perror("write"); return 3; }

    int stdin_open = 1;
    for (;;) {
        struct pollfd pf[2];
        pf[0].fd = stdin_open ? 0 : -1; pf[0].events = POLLIN; pf[0].revents = 0;
        pf[1].fd = s; pf[1].events = POLLIN; pf[1].revents = 0;

        int r = poll(pf, 2, -1);
        if (r < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (stdin_open && (pf[0].revents & POLLIN)) {
            n = read(0, buf, sizeof buf);
            if (n <= 0) { stdin_open = 0; shutdown(s, SHUT_WR); }
            else if (write(s, buf, (size_t)n) != n) break;
        }
        if (pf[1].revents & (POLLIN | POLLHUP)) {
            n = read(s, buf, sizeof buf);
            if (n <= 0) break;
            if (write(1, buf, (size_t)n) != n) break;
        }
    }
    return 0;
}
