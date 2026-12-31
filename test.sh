#!/bin/zsh
# Runs the tests. Optional argument: folder for PNG snapshots of the windows.
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
ARCH=${ARCH:-$(uname -m)}
xcrun swiftc -swift-version 5 -target $ARCH-apple-macos12.0 Sources/{AppSettings,ClipStore,HistoryView,SettingsView,OnboardingView,Updater,AboutView}.swift Tests/main.swift -o build/tests-$ARCH
build/tests-$ARCH "$@"
