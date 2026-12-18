#!/usr/bin/env bash
# 构建 mi_k60_root_nopw
# 需要 Android NDK，默认 /data/android-ndk-r29，可用 NDK=... 覆盖
# 加 --exploit 会顺带从 src/exploit/ 重新编译 exploit 并写回 src/blobs/t236k.bin
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
NDK="${NDK:-/data/android-ndk-r29}"
API="${API:-30}"
BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
CC="$BIN/aarch64-linux-android${API}-clang"
CXX="$BIN/aarch64-linux-android${API}-clang++"
STRIP="$BIN/llvm-strip"

if [ ! -x "$CC" ]; then echo "找不到编译器: $CC" >&2; exit 1; fi

if [ "${1:-}" = "--exploit" ]; then
    cd "$HERE/src/exploit"
    "$CXX" -std=c++17 -O2 -fno-exceptions -fno-rtti -pthread \
        root236k2.cpp gl_util.cpp fdset.cpp sync.cpp kprobe_leak.cpp \
        cred_patch.cpp profile.cpp runner.cpp -o root236k2
    [ -x "$STRIP" ] && "$STRIP" root236k2
    cp root236k2 "$HERE/src/blobs/t236k.bin"
    rm -f root236k2
    echo "[+] exploit -> src/blobs/t236k.bin"
fi

cd "$HERE/src"
"$CC" -O2 -o "$HERE/mi_k60_root_nopw" mi_k60_root.c blobs.S
[ -x "$STRIP" ] && "$STRIP" "$HERE/mi_k60_root_nopw"
echo "[+] $HERE/mi_k60_root_nopw"
