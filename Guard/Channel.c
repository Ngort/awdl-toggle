#include "Channel.h"
#include <net/if.h>
#include <ifaddrs.h>
#include <string.h>

int awdlState(void) {
    struct ifaddrs *list;
    if (getifaddrs(&list)) return -1;
    int status = -1;
    for (struct ifaddrs *p = list; p; p = p->ifa_next) {
        if (!strcmp(p->ifa_name, "awdl0")) {
            status = !!(p->ifa_flags & IFF_UP);
            break;
        }
    }
    freeifaddrs(list);
    return status;
}
