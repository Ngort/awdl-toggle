// Run the real policy against mock interface flags.
#define TESTING
#include "../Guard/Guard.c"
#include <assert.h>

int main(void) {
    flags = (short)IFF_MULTICAST;
    assert(!apply(-1, true) && !changed);
    assert(!apply(-1, false) && !(flags & IFF_UP));
    flags |= IFF_UP;
    assert(!apply(-1, true) && changed && !(flags & IFF_UP));
    flags |= IFF_UP; // macOS raised the interface during a session
    assert(!apply(-1, true) && changed && !(flags & IFF_UP));
    assert(!apply(-1, false) && !changed && (flags & IFF_UP));
    assert(flags & IFF_MULTICAST);
    puts("Initially down, reactivation, restore and unrelated flag checks passed.");
    return 0;
}
