# nova-kpm

Incremental-build snapshot for Xiaomi Mi 10T (`apollo`), MIUI Android 12, Linux 4.19.259. The initial assets are preserved; the KPM/SELinux correction is published as a dated asset set on the existing `v1.0.0-kpm` release.

- **Kernel:** SukiSU-Nova + KPM, without SUSFS additions
- **Build:** incremental Linux 4.19 build succeeded; `kptools` verified `Image.kpm` as `patched=true`
- **Device testing:** runtime/boot validation is pending; a successful build does not prove phone compatibility

## Latest correction assets — 2026-12-29

Use these assets for the corrected KPM and SELinux sources. They are attached to the existing GitHub Release `v1.0.0-kpm`; earlier assets were not deleted or replaced.

- `nova-kpm-workspace-20261229.tar.gz` — corrected `kernel419/` source, retained `out/` state and `.config`, plus the pinned KernelPatch image tools in `release-assets/`.
- `Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip` — AnyKernel3 package containing the patched `Image.kpm`.
- `SHA256SUMS-20261229.txt` — checksums for the dated workspace, installer ZIP and reused toolchain.
- `clang14-toolchain-linux-arm64.tar.gz` — LLVM/Clang 14.0.6 toolchain used for this kernel build.

Read the Arabic [KPM incremental rebuild guide](KPM-INCREMENTAL-BUILD.md) for the fix summary, restore commands, verification and repackaging steps. See [KPM patch provenance and sources](KPM-PATCH-SOURCES.md) for the official KernelPatch tool details and [SELinux/KPM research notes](KPM-SELinux-Official-Research.md) for the upstream comparison and diagnostic limits.

## Restore the workspace

The toolchain is for Linux ARM64. Ubuntu 24.04 ARM64 was the build host. Install standard kernel-build dependencies if missing, including `build-essential`, `bc`, `bison`, `flex`, `libssl-dev`, `cpio`, `python3`, `perl`, `libelf-dev`, `libncurses-dev`, `zlib1g-dev`, `zip`, and `unzip`.

From a clean checkout of this repository:

```sh
gh release download v1.0.0-kpm \
  --repo Elsaidmohamed/nova-kpm \
  --pattern 'nova-kpm-workspace-20261229.tar.gz' \
  --pattern 'clang14-toolchain-linux-arm64.tar.gz' \
  --pattern 'Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip' \
  --pattern 'SHA256SUMS-20261229.txt'
sha256sum -c SHA256SUMS-20261229.txt
sudo tar -xzf clang14-toolchain-linux-arm64.tar.gz -C /
tar -xzf nova-kpm-workspace-20261229.tar.gz -C .
```

The workspace archive creates `./kernel419/` and `./release-assets/` beside the checked-in build script. It includes the retained `kernel419/out/` build state; do not discard it if you want an incremental build.

## Incremental build

Do not run `make clean` or `make mrproper`. The saved `kernel419/out/.config` and `out/` intermediates are required. From the repository root, run:

```sh
./build-incremental.sh
```

The script enables and verifies `CONFIG_KPM=y`, `CONFIG_KALLSYMS=y`, and `CONFIG_KALLSYMS_ALL=y`, runs `olddefconfig`, and builds `Image` and `dtbo.img` with the bundled LLVM 14 toolchain. It then embeds the pinned KernelPatch image into a separate `kernel419/out/arch/arm64/boot/Image.kpm` and checks that `kptools` reports `patched=true`. Use `Image.kpm`—not the raw `Image`—in the flashable package.

To refresh AnyKernel3 after later builds, extract the dated ZIP, replace `kernels/miui/Image` with the verified `Image.kpm`, update `dtbo.img` if that output changed, re-create the ZIP from the package directory and run `unzip -t`. Full commands are in `KPM-INCREMENTAL-BUILD.md`.
