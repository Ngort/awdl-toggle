#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/local.nicolas.AWDLToggle-$UID/ModuleCache"
mkdir -p build/tests
clang -Wall -Wextra -Werror Tests/Flags.c -o build/tests/flags
build/tests/flags
clang -Wall -Wextra -Werror -DTESTING -c Guard/Guard.c -o build/tests/MockGuard.o
echo 'let signingTeam = "TESTONLY00"' > build/tests/Team.swift
swiftc -D TESTING -Xcc -DTESTING -import-objc-header Guard/Guard.h Sources/Games.swift \
    Guard/Protocol.swift Guard/Daemon.swift Tests/Tests.swift build/tests/Team.swift \
    build/tests/MockGuard.o -o build/tests/check
build/tests/check "$@"
swiftc Sources/ControllerIcon.swift Tests/Icons.swift -o build/tests/icons
build/tests/icons "$@"
