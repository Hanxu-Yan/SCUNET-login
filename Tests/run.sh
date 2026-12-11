#!/bin/sh
set -eu
cd -- "$(dirname -- "$0")/.."
mkdir -p build/module-cache
xcrun swiftc -module-cache-path build/module-cache Tests/main.swift Sources/ClashProxy.swift \
    Sources/PortalDiscovery.swift Sources/SystemOutput.swift -o build/proxy-tests
build/proxy-tests "$@"
