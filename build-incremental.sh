#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_DIR="${KERNEL_TREE:-${REPO_DIR}/kernel419}"

if [[ ! -f "${KERNEL_DIR}/Makefile" || ! -f "${KERNEL_DIR}/out/.config" ]]; then
  echo "Kernel workspace or retained out/.config not found: ${KERNEL_DIR}" >&2
  echo "Restore nova-kpm-workspace.tar.gz beside this script first." >&2
  exit 2
fi

for tool in clang-14 clang++-14 ld.lld-14 llvm-ar-14 llvm-nm-14 llvm-objdump-14 llvm-objcopy-14 llvm-ranlib-14 llvm-readelf-14 llvm-size-14 llvm-strip-14; do
  command -v "${tool}" >/dev/null || { echo "Missing toolchain executable: ${tool}" >&2; exit 2; }
done

# Linux 4.19 Kbuild invokes several LLVM helpers without the -14 suffix.
HELPER_DIR="${HOME}/.local/bin"
mkdir -p "${HELPER_DIR}"
for tool in ar nm objdump objcopy ranlib readelf size strip; do
  ln -sf "$(command -v "llvm-${tool}-14")" "${HELPER_DIR}/llvm-${tool}"
done
export PATH="${HELPER_DIR}:${PATH}"

cd "${KERNEL_DIR}"
./scripts/config --file out/.config --enable KPM --enable KALLSYMS --enable KALLSYMS_ALL
make O=out ARCH=arm64 olddefconfig
for option in CONFIG_KPM CONFIG_KALLSYMS CONFIG_KALLSYMS_ALL; do
  grep -qx "${option}=y" out/.config || {
    echo "Required KPM configuration missing after olddefconfig: ${option}" >&2
    exit 3
  }
done

make -j6 O=out ARCH=arm64 \
  CC=clang-14 HOSTCC=clang-14 HOSTCXX=clang++-14 \
  LD=ld.lld-14 LLVM=-14 \
  KSU_VERSION=30007 \
  KSU_VERSION_FULL=v3.0.0-sukisu-nova \
  Image dtbo.img

# CONFIG_KPM builds the KernelSU bridge, but KPM is not operational until
# KernelPatch's kpimg is embedded in Image. Keep the raw Kbuild Image intact;
# emit a separate patched image so later incremental runs remain deterministic.
KPTTOOLS_BIN="${KPTTOOLS_BIN:-${REPO_DIR}/release-assets/kptools-sukisu-v0.14.0}"
KPIMG_FILE="${KPIMG_FILE:-${REPO_DIR}/release-assets/kpimg-sukisu-v0.14.0-abi-v2}"
RAW_IMAGE="${KERNEL_DIR}/out/arch/arm64/boot/Image"
PATCHED_IMAGE="${KERNEL_DIR}/out/arch/arm64/boot/Image.kpm"

if [[ ! -x "${KPTTOOLS_BIN}" || ! -f "${KPIMG_FILE}" ]]; then
  echo "Missing official KPM patch tools or kpimg: ${KPTTOOLS_BIN} / ${KPIMG_FILE}" >&2
  exit 2
fi

"${KPTTOOLS_BIN}" -p -i "${RAW_IMAGE}" -k "${KPIMG_FILE}" -o "${PATCHED_IMAGE}"
if ! "${KPTTOOLS_BIN}" -l -i "${PATCHED_IMAGE}" | grep -q 'patched=true'; then
  echo "KernelPatch verification failed for ${PATCHED_IMAGE}" >&2
  exit 3
fi
echo "Verified KPM-patched image: ${PATCHED_IMAGE}"
