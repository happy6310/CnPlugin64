#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.1}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/CnPlugin64" "$ROOT/releases"
cp "$ROOT/CnPlugin64/CnPlugin64.dll" "$STAGE/CnPlugin64.dll"
cp "$ROOT/assets/sqlite3.dll" "$ROOT/assets/CnPlugin.ini" "$STAGE/CnPlugin64/"
cp "$ROOT/assets/icons/"*.bmp "$STAGE/CnPlugin64/"
cd "$STAGE"
zip -qr "$ROOT/releases/CnPlugin64-$VERSION-win64.zip" CnPlugin64.dll CnPlugin64
echo "Created releases/CnPlugin64-$VERSION-win64.zip"
