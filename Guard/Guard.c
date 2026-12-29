// The daemon can change only the UP flag of awdl0.
#include "Guard.h"
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <net/if.h>
#include <stdlib.h>
#include <errno.h>
#include <stdio.h>

static bool changed;

#ifdef TESTING
// Exercise the same flag handling and restore logic without writing to a device.
static short flags = (short)(IFF_UP | IFF_MULTICAST);
static int mockIoctl(int fd, unsigned long request, struct ifreq *req) {
    (void)fd;
    if (request == SIOCGIFFLAGS) {
        req->ifr_flags = flags;
    } else {
        if (request != SIOCSIFFLAGS || !(req->ifr_flags & IFF_MULTICAST)) abort();
        flags = req->ifr_flags;
        puts((flags & IFF_UP) ? "up" : "down");
        fflush(stdout);
    }
    return 0;
}
#define ioctl mockIoctl
#endif

static int apply(int fd, bool hold) {
    if (!hold && !changed) return 0;
    struct ifreq req = {.ifr_name = "awdl0"};
    if (ioctl(fd, SIOCGIFFLAGS, &req) < 0) {
        // The interface may briefly disappear on wake.
        if (hold && (errno == ENXIO || errno == ENODEV)) return 0;
        return -1;
    }
    if (!!(req.ifr_flags & IFF_UP) == hold) {
        if (hold) req.ifr_flags &= ~IFF_UP;
        else req.ifr_flags |= IFF_UP;
        if (ioctl(fd, SIOCSIFFLAGS, &req) < 0) return -1;
    } else if (hold) {
        return 0; // Don't claim an interface that was down before this session.
    }
    changed = hold;
    return 0;
}

int setSuppression(bool hold) {
    static int fd = -1;
    if (!hold && !changed) return 0;
    if (fd < 0) fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0 || apply(fd, hold)) return errno ? errno : EIO;
    return 0;
}
#ifdef TESTING
bool simulatedUp(void) { return (flags & IFF_UP) != 0; }
#endif
