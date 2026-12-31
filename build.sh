#!/usr/bin/env bash
set -e

TARGET=${1:-all}
ARCH=arm64
JOBS=$(nproc --all)
OUT_BASE="dist"
mkdir -p "$OUT_BASE"

build_variant() {
    local VARIANT=$1
    local OUT_DIR="out_${VARIANT}"
    local LOCAL_VER=$2
    local KSU_FLAG=$3

    echo "========================================="
    echo ">>> Building KernelPanic+ [$VARIANT]"
    echo "========================================="

    mkdir -p "$OUT_DIR"

    # Salin .config dari out/ jika folder out_VARIANT belum punya .config
    if [ ! -f "${OUT_DIR}/.config" ]; then
        if [ -f "out/.config" ]; then
            cp out/.config "${OUT_DIR}/.config"
        else
            make O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1 gki_defconfig
        fi
    fi

    # Atur opsi KSU & LOCALVERSION secara otomatis tanpa mengubah source
    ./scripts/config --file "${OUT_DIR}/.config" ${KSU_FLAG} CONFIG_KSU
    ./scripts/config --file "${OUT_DIR}/.config" --set-str CONFIG_LOCALVERSION "$LOCAL_VER" -d CONFIG_LOCALVERSION_AUTO
    ./scripts/config --file "${OUT_DIR}/.config" -e CONFIG_NTFS3_FS -e CONFIG_NTFS3_LZX_XPRESS -e CONFIG_NTFS3_FS_POSIX_ACL

    make O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1 olddefconfig
    make -j"$JOBS" O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1

    # Salin hasil Image ke folder dist/ dengan nama jelas
    cp "${OUT_DIR}/arch/arm64/boot/Image" "${OUT_BASE}/Image-${VARIANT}"
    echo ">>> Selesai! Output: ${OUT_BASE}/Image-${VARIANT}"
}

case "$TARGET" in
    ksu)
        build_variant "ksu" "-KernelPanic+" "-e"
        ;;
    noksu)
        build_variant "noksu" "-KernelPanic+" "-d"
        ;;
    all)
        build_variant "ksu" "-KernelPanic+" "-e"
        build_variant "noksu" "-KernelPanic+" "-d"
        ;;
    *)
        echo "Penggunaan: ./build.sh [ksu | noksu | all]"
        exit 1
        ;;
esac
