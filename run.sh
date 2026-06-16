#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
RUN_DIR="$ROOT/.build/run"
BIN="$RUN_DIR/CloudLocalManager"

mkdir -p "$RUN_DIR"

/usr/bin/swiftc \
  -parse-as-library \
  -target arm64-apple-macosx13.0 \
  "$ROOT/Sources/CloudLocalManager.swift" \
  -o "$BIN" \
  -framework SwiftUI \
  -framework AppKit

exec "$BIN"
