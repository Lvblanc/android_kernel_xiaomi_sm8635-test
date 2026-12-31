#!/usr/bin/env bash
set -e

TARGET=${1:-all}
ARCH=arm64
JOBS=$(nproc --all)
OUT_BASE="dist"
AK3_DIR="$HOME/AnyKernel3"
DOWNLOAD_DIR="/sdcard/Download"
mkdir -p "$OUT_BASE"

build_variant() {
    local VARIANT=$1
    local OUT_DIR="out_${VARIANT}"
    local LOCAL_VER=$2
    local KSU_FLAG=$3
    local ZIP_NAME=$4

    echo "========================================="
    echo ">>> Building KernelPanic+ [$VARIANT]"
    echo "========================================="

    mkdir -p "$OUT_DIR"

    # Copy .config from out/ if out_VARIANT does not have one yet
    if [ ! -f "${OUT_DIR}/.config" ]; then
        if [ -f "out/.config" ]; then
            cp out/.config "${OUT_DIR}/.config"
        else
            make O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1 gki_defconfig
        fi
    fi

    # Configure KSU, LOCALVERSION, and NTFS3 automatically
    ./scripts/config --file "${OUT_DIR}/.config" ${KSU_FLAG} CONFIG_KSU
    ./scripts/config --file "${OUT_DIR}/.config" --set-str CONFIG_LOCALVERSION "$LOCAL_VER" -d CONFIG_LOCALVERSION_AUTO
    ./scripts/config --file "${OUT_DIR}/.config" -e CONFIG_NTFS3_FS -e CONFIG_NTFS3_LZX_XPRESS -e CONFIG_NTFS3_FS_POSIX_ACL

    make O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1 olddefconfig
    make -j"$JOBS" O="$OUT_DIR" ARCH="$ARCH" LLVM=1 LLVM_IAS=1

    # Copy compiled Image to dist/
    cp "${OUT_DIR}/arch/arm64/boot/Image" "${OUT_BASE}/Image-${VARIANT}"
    echo ">>> Done! Image output: ${OUT_BASE}/Image-${VARIANT}"

    # Package Image into AnyKernel3 ZIP
    if [ -d "$AK3_DIR" ]; then
        echo ">>> Packaging AnyKernel3 ZIP: $ZIP_NAME"
        rm -f "$AK3_DIR/Image" "${OUT_BASE}/${ZIP_NAME}"
        cp "${OUT_DIR}/arch/arm64/boot/Image" "$AK3_DIR/Image"

        (cd "$AK3_DIR" && zip -r9 "$(realpath "$OLDPWD/${OUT_BASE}")/${ZIP_NAME}" . -x ".git*" "README.md" "*placeholder")
        echo ">>> ZIP created: ${OUT_BASE}/${ZIP_NAME}"

        # Auto-copy to /sdcard/Download if writable in proot
        if [ -d "$DOWNLOAD_DIR" ] && [ -w "$DOWNLOAD_DIR" ]; then
            cp -f "${OUT_BASE}/${ZIP_NAME}" "${DOWNLOAD_DIR}/${ZIP_NAME}"
            echo ">>> Copied to: ${DOWNLOAD_DIR}/${ZIP_NAME}"
        else
            echo ">>> Warning: Cannot write to ${DOWNLOAD_DIR} from proot."
            echo ">>> ZIP is safely saved at: ${OUT_BASE}/${ZIP_NAME}"
        fi
    else
        echo ">>> Warning: $AK3_DIR not found. Skipping ZIP packaging."
    fi
}

case "$TARGET" in
    ksu)
        build_variant "ksu" "-KernelPanic+" "-e" "Kernelpanic+KSUN.zip"
        ;;
    noksu)
        build_variant "noksu" "-KernelPanic+" "-d" "Kernelpanic+NoKSU.zip"
        ;;
    all)
        build_variant "ksu" "-KernelPanic+" "-e" "Kernelpanic+KSUN.zip"
        build_variant "noksu" "-KernelPanic+" "-d" "Kernelpanic+NoKSU.zip"
        ;;
    *)
        echo "Usage: ./build.sh [ksu | noksu | all]"
        exit 1
        ;;
esac
