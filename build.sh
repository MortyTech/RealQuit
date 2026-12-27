#!/bin/zsh
# Builds, tests and signs build/RealQuit.app.
# ARCHS picks the architectures, e.g. ARCHS="arm64 x86_64" for a universal app. Default: this Mac's.
set -euo pipefail
cd "${0:A:h}"
APP=build/RealQuit.app/Contents
mkdir -p $APP/MacOS $APP/Resources build/AppIcon.iconset

swiftc -swift-version 5 Sources/Decision.swift Tests/main.swift -o build/tests
build/tests

swiftc -swift-version 5 Icon/main.swift -o build/icon
build/icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o $APP/Resources/AppIcon.icns

binaries=()
for arch in ${=ARCHS:-$(uname -m)}; do
  swiftc -swift-version 5 -O -target $arch-apple-macosx14.0 Sources/*.swift -o build/RealQuit-$arch
  binaries+=build/RealQuit-$arch
done
lipo -create $binaries -output $APP/MacOS/RealQuit

cp Info.plist $APP/
codesign --force --sign - build/RealQuit.app
codesign --verify --strict build/RealQuit.app
