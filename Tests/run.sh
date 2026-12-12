#!/bin/sh
set -eu
cd -- "$(dirname -- "$0")/.."
mkdir -p build/module-cache
xcrun --sdk macosx swiftc -module-cache-path build/module-cache Tests/main.swift Sources/ClashProxy.swift \
    Sources/CampusNetwork.swift Sources/PortalDiscovery.swift Sources/SystemOutput.swift -o build/proxy-tests
build/proxy-tests "$@"

if [ "$#" -eq 0 ] && command -v node >/dev/null 2>&1; then
    node Tests/portal.test.js
fi
