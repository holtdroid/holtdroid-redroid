#!/bin/sh
# Builds the shims for Android 16 on a mainline kernel: uname() reporting an
# LTS version to netbpfload, and the ACK kernel's ashmem ioctls on memfds.
set -eu
TC=/w/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
case "${TARGETARCH:-amd64}" in
  amd64)
    CC64="$TC/x86_64-linux-android30-clang"
    CC32="$TC/i686-linux-android30-clang"
    ;;
  arm64)
    CC64="$TC/aarch64-linux-android30-clang"
    CC32="$TC/armv7a-linux-androideabi30-clang"
    ;;
  *) echo "unsupported TARGETARCH: ${TARGETARCH:-}" >&2; exit 1 ;;
esac
mkdir -p /out/system/lib64 /out/system/lib /out/vendor/lib64 /out/vendor/lib
"$CC64" -shared -fPIC -O2 -Wall -Werror -o /out/system/lib64/libholtdroid_uname.so /w/uname.c
"$CC64" -shared -fPIC -O2 -Wall -Werror -o /out/system/lib64/libholtdroid_ashmem.so /w/ashmem.c
"$CC32" -shared -fPIC -O2 -Wall -Werror -o /out/system/lib/libholtdroid_ashmem.so /w/ashmem.c
cp /out/system/lib64/libholtdroid_ashmem.so /out/vendor/lib64/
cp /out/system/lib/libholtdroid_ashmem.so /out/vendor/lib/
"$TC/llvm-strip" /out/system/lib64/*.so /out/system/lib/*.so /out/vendor/lib64/*.so /out/vendor/lib/*.so
