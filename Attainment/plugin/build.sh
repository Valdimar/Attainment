#!/bin/sh
# Build libs/_attainment.dll: AttainmentModule.cpp plus the whole nui library, one static 32-bit DLL.
#
#   sh plugin/build.sh                      (from MSYS2 MINGW32, WSL or Linux)
#   NUI_GXX=<g++> sh plugin/build.sh        pick the compiler
#
# Unload the addon first (//lua unload attainment): the game locks a loaded DLL.
set -e
cd "$(dirname "$0")"
if [ -n "$NUI_GXX" ]; then GXX="$NUI_GXX"
elif command -v i686-w64-mingw32-g++ >/dev/null 2>&1; then GXX=i686-w64-mingw32-g++
elif [ "$MSYSTEM" = "MINGW32" ] && command -v g++ >/dev/null 2>&1; then GXX=g++
else
    echo "No 32-bit MinGW compiler found."
    echo "MSYS2: open 'MSYS2 MINGW32' and run: pacman -S mingw-w64-i686-gcc"
    echo "Linux/WSL: sudo apt install g++-mingw-w64-i686"
    exit 1
fi
OUT="${NUI_OUT:-../libs/_attainment.dll}"
mkdir -p "$(dirname "$OUT")"
"$GXX" -std=c++17 -O2 -m32 -shared -Wall -Wextra -Inui \
    AttainmentModule.cpp nui/*.cpp exports.def \
    -o "$OUT" -s -static -static-libgcc -static-libstdc++
echo "built libs/_attainment.dll"
