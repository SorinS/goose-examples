/* Listening TCP sockets for the 09-projects servers: the few POSIX calls
   (macOS, Linux) that gslib's client-side `net` module leaves out. Goose
   passes a slice as { data, len }; every function returns -1 on failure.
   Adapted, much shortened, from gslib's net/http/tools/net.c. */

#include <errno.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdint.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

typedef struct { uint8_t *data; int64_t len; } web_buf;
typedef struct { const uint8_t *data; int64_t len; } web_slice;

/* A socket listening on 127.0.0.1:port, or -1. Loopback only: these are
   examples, not servers for the open internet. */
int32_t web_listen(int32_t port) {
    signal(SIGPIPE, SIG_IGN);
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET;
    a.sin_port = htons((uint16_t)port);
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(fd, (struct sockaddr *)&a, sizeof a) < 0 || listen(fd, 64) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

int32_t web_accept(int32_t fd) {
    int c;
    do { c = accept(fd, NULL, NULL); } while (c < 0 && errno == EINTR);
    return c;
}

/* Up to buf.len bytes: how many, 0 at the end of the stream, -1 on error. */
int64_t web_read(int32_t fd, web_buf buf) {
    ssize_t n;
    do { n = read(fd, buf.data, (size_t)buf.len); } while (n < 0 && errno == EINTR);
    return n;
}

/* All of data, or -1. */
int64_t web_write(int32_t fd, web_slice data) {
    int64_t off = 0;
    while (off < data.len) {
        ssize_t n = write(fd, data.data + off, (size_t)(data.len - off));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        off += n;
    }
    return off;
}

void web_close(int32_t fd) { if (fd >= 0) close(fd); }
