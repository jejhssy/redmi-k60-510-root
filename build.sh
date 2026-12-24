#!/usr/bin/env bash
# 构建 mi_k60_root_nopw
# 需要 Android NDK，默认 /data/android-ndk-r29，可用 NDK=... 覆盖
# 加 --exploit 会顺带从 src/exploit/、src/exploit198/、src/exploit226/ 重新编译 exploit 并写回 src/blobs/
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
NDK="${NDK:-/data/android-ndk-r29}"
API="${API:-30}"
BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
CC="$BIN/aarch64-linux-android${API}-clang"
CXX="$BIN/aarch64-linux-android${API}-clang++"
STRIP="$BIN/llvm-strip"

if [ ! -x "$CC" ]; then echo "找不到编译器: $CC" >&2; exit 1; fi

SRCS="root236k2.cpp gl_util.cpp fdset.cpp sync.cpp kprobe_leak.cpp cred_patch.cpp profile.cpp runner.cpp"

if [ "${1:-}" = "--exploit" ]; then
    cd "$HERE/src/exploit"
    "$CXX" -std=c++17 -O2 -fno-exceptions -fno-rtti -pthread $SRCS -o root236k2
    [ -x "$STRIP" ] && "$STRIP" root236k2
    cp root236k2 "$HERE/src/blobs/t236k.bin"
    rm -f root236k2
    echo "[+] exploit -> src/blobs/t236k.bin"

    cd "$HERE/src/exploit198"
    "$CXX" -std=c++17 -O2 -fno-exceptions -fno-rtti -pthread $SRCS -o root198k
    [ -x "$STRIP" ] && "$STRIP" root198k
    cp root198k "$HERE/src/blobs/t198k.bin"
    rm -f root198k
    echo "[+] exploit -> src/blobs/t198k.bin"

    cd "$HERE/src/exploit226"
    "$CXX" -std=c++17 -O2 -fno-exceptions -fno-rtti -pthread $SRCS -o root226k
    [ -x "$STRIP" ] && "$STRIP" root226k
    cp root226k "$HERE/src/blobs/t226k.bin"
    rm -f root226k
    echo "[+] exploit -> src/blobs/t226k.bin"
fi

cd "$HERE/src"
"$CC" -O2 -o "$HERE/mi_k60_root_nopw" mi_k60_root.c blobs.S
[ -x "$STRIP" ] && "$STRIP" "$HERE/mi_k60_root_nopw"
echo "[+] $HERE/mi_k60_root_nopw"
