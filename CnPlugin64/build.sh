#!/usr/bin/env bash
#
# build.sh - Build CnPlugin64.dll for PL/SQL Developer x64.
#
# Cross-compiles from macOS to win64 using a portable toolchain kept in
# $FPC_TOOLCHAIN (default: ~/fpc-toolchain). That directory holds:
#
#   fpc/fpc/3.2.2_1/bin   native Free Pascal 3.2.2 (bootstrap + fpcres)
#   fpc-cross/bin         ppcrossx64 (win64 cross compiler)
#   fpc-cross/fpc.cfg     unit search paths for x86_64-win64
#   lazarus-extract/...   Lazarus 3.6 (lazbuild + LCL sources)
#
# A 64-bit sqlite3.dll must ship next to CnPlugin64.dll at runtime
# (download from https://www.sqlite.org/ - "64-bit DLL (x64) for SQLite").
# No compile-time SQLite package is needed: SqliteDyn.pas loads sqlite3.dll
# dynamically via LoadLibrary.
#
# Usage:
#   ./build.sh              # debug build
#   ./build.sh release      # release build
#   ./build.sh clean        # nuke all artifacts (no compile)
#   ./build.sh clean release# clean + release build
#
# Output: ./CnPlugin64.dll (PE32+ x86-64 GUI DLL)
set -euo pipefail

MODE="${1:-debug}"
CLEAN=0

if [ "$MODE" = "clean" ]; then
  CLEAN=1
  shift || true
  MODE="${1:-debug}"
fi

TOOLCHAIN="${FPC_TOOLCHAIN:-$HOME/fpc-toolchain}"

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"

if [ "$CLEAN" = "1" ]; then
  echo "=== Cleaning all build artifacts ==="
  find . -maxdepth 1 \( -name "*.ppu" -o -name "*.o" -o -name "*.lrs" \
    -o -name "*.exe" -o -name "*.dll" -o -name "*.compiled" \
    -o -name "*.obj" -o -name "*.rsj" -o -name "*.rst" \) -delete
  echo "Clean done."
  [ "$MODE" = "clean" ] && exit 0
fi

# If a native lazbuild/fpc is already on PATH, use it as-is.
if [ -z "${LAZBUILD:-}" ] && command -v lazbuild >/dev/null 2>&1; then
  LAZBUILD="$(command -v lazbuild)"
  LAZARUS_DIR="${LAZARUSDIR:-}"
  export PPC_CONFIG_PATH="${PPC_CONFIG_PATH:-}"
else
  NATIVE_FPC="$TOOLCHAIN/fpc/fpc/3.2.2_1/bin"
  CROSS="$TOOLCHAIN/fpc-cross"
  LAZ_DIR="$TOOLCHAIN/lazarus-extract/LazarusIDE.pkg/x/Applications/Lazarus"

  LAZBUILD="$LAZ_DIR/lazbuild"
  LAZARUS_DIR="$LAZ_DIR"
  FPC_COMPILER="$CROSS/bin/ppcrossx64"

  if [ ! -x "$LAZBUILD" ] || [ ! -x "$FPC_COMPILER" ]; then
    echo "ERROR: portable toolchain not found under $TOOLCHAIN" >&2
    echo "       expected: $LAZBUILD" >&2
    echo "                 $FPC_COMPILER" >&2
    exit 1
  fi

  export PATH="$NATIVE_FPC:$PATH"          # native fpcres is needed for {$R}
  export PPC_CONFIG_PATH="$CROSS"          # win64 unit search paths
  export LAZARUS_PRIMARY_CONFIG_DIR="$TOOLCHAIN/lazarus-cfg"
fi

LAZBUILD_ARGS=(--cpu=x86_64 --os=win64 --lazarusdir="$LAZARUS_DIR")
[ -n "${FPC_COMPILER:-}" ] && LAZBUILD_ARGS+=(--compiler="$FPC_COMPILER")

# Nuke stale output artifacts so lazbuild does a full relink.
rm -f CnPlugin64.exe CnPlugin64.dll CnPlugin64.compiled

case "$MODE" in
  release|Release)
    "$LAZBUILD" "${LAZBUILD_ARGS[@]}" --build-mode=Release CnPlugin64.lpi
    ;;
  *)
    "$LAZBUILD" "${LAZBUILD_ARGS[@]}" --build-mode=Debug CnPlugin64.lpi
    ;;
esac

# FPC appends ".exe" for the win64 target even when the project asks for a
# .dll, so normalise the name here. Always overwrite any stale .dll.
if [ -f CnPlugin64.exe ]; then
  rm -f CnPlugin64.dll
  mv -f CnPlugin64.exe CnPlugin64.dll
fi

if [ ! -f CnPlugin64.dll ]; then
  echo "ERROR: build did not produce CnPlugin64.dll" >&2
  exit 2
fi

# Keep the deployable package in sync with the freshly built plugin DLL.
if [ -d output ]; then
  cp -f CnPlugin64.dll output/CnPlugin64.dll
fi

# Quick sanity checks on the produced DLL.
echo "--- DLL info ---"
file CnPlugin64.dll
ls -la CnPlugin64.dll

echo "--- Exports (must include IdentifyPlugIn / RegisterCallback) ---"
objdump -p CnPlugin64.dll 2>/dev/null | grep -E 'IdentifyPlugIn|RegisterCallback|CreateMenuItem|OnMenuClick' || true

echo ""
echo "Build OK. Deploy steps:"
echo "  1. Copy CnPlugin64.dll to <PLSQLDev>\\PlugIns\\CnPlugin64.dll"
echo "  2. Copy the whole output/CnPlugin64/ folder to <PLSQLDev>\\PlugIns\\CnPlugin64\\"
echo "     (CnPlugin.ini, 64-bit sqlite3.dll, *.bmp)"
echo "  3. Restart PL/SQL Developer x64, then Configure Plug-Ins -> enable CnPlugin64"
