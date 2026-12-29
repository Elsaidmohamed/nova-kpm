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
make -j6 O=out ARCH=arm64 \
  CC=clang-14 HOSTCC=clang-14 HOSTCXX=clang++-14 \
  LD=ld.lld-14 LLVM=-14 \
  KSU_VERSION=30007 \
  KSU_VERSION_FULL=v3.0.0-sukisu-nova \
  Image dtbo.img
