#!/bin/bash
# Build VoodooI2CHID Rev 17 dengan Command Line Tools (tanpa Xcode). Pakai: bash build-voodooi2chid.sh <folder kerja kosong>
set -euo pipefail
P="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$1"; cd "$1"; W="$PWD"
git clone -q --depth 1 --branch v2.9.1 https://github.com/VoodooI2C/VoodooI2C.git
git clone -q --depth 1 https://github.com/VoodooI2C/VoodooGPIO.git VoodooI2C/Dependencies/VoodooGPIO
git clone -q https://github.com/acidanthera/MacKernelSDK.git && git -C MacKernelSDK checkout -q 3f750085caa17ec3a7880f11c11bf4f48cd6a164
S="VoodooI2C/VoodooI2C Satellites/VoodooI2CHID"; rm -rf "$S"
git clone -q --depth 1 --branch v1.1 https://github.com/ganzo-ok/VoodooI2CHID_XPS_9560.git "$S"
cd "$S"; git apply --whitespace=nowarn "$P/VoodooI2CHID-1.1-rev17-sleep.patch"; mkdir "$W/o"
cat > "$W/o/info.c" <<'C'
#include <mach/mach_types.h>
extern kern_return_t _start(kmod_info_t *ki, void *data);
extern kern_return_t _stop(kmod_info_t *ki, void *data);
__attribute__((visibility("default"))) KMOD_EXPLICIT_DECL(com.alexandred.VoodooI2CHID, "1.0.0d1", _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = 0;
__private_extern__ kmod_stop_func_t *_antimain = 0;
__private_extern__ int _kext_apple_cc = __APPLE_CC__;
C
F=(-arch x86_64 -mmacosx-version-min=10.11 -mkernel -nostdinc -isystem "$W/MacKernelSDK/Headers" -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT
   -Os -IVoodooI2CHID -IVoodooI2CHID/Overrides -IVoodooI2CHID/Sensors -fno-builtin -fno-common -fvisibility=default -w -Werror=return-type)
find VoodooI2CHID -name '*.cpp' | while read -r f; do
  clang++ "${F[@]}" -std=gnu++11 -fapple-kext -fno-rtti -fno-exceptions -c "$f" -o "$W/o/$(basename "$f" .cpp).o"
done
clang "${F[@]}" -c "$W/o/info.c" -o "$W/o/info.o"
clang++ -arch x86_64 -mmacosx-version-min=10.11 -nostdlib -Xlinker -kext -Xlinker -export_dynamic -L"$W/MacKernelSDK/Library/universal" "$W"/o/*.o -lkmodc++ -lkmod -lcc_kext -o "$W/VoodooI2CHID"
dwarfdump --uuid "$W/VoodooI2CHID"
