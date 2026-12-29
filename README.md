# nova-kpm

Standalone incremental-build snapshot for Xiaomi Mi 10T (`apollo`). This repository is independent and starts with a new Git history. The complete source workspace, saved `out/`, exact LLVM 14 toolchain used for the build, and final AnyKernel3 ZIP are attached to the GitHub Release `v1.0.0-kpm`.

- **Device:** Xiaomi Mi 10T (apollo)
- **ROM:** MIUI - Android 12
- **Kernel:** 4.19.259 (Nova + KPM only, without SUSFS)
- **Status:** Built & Booted successfully (تم البناء والإقلاع بنجاح)

## Release assets

Download all three assets from this repository's `v1.0.0-kpm` Release. They are hosted here; no source or toolchain is fetched from another repository.

- `nova-kpm-workspace.tar.gz` — complete kernel source snapshot and retained `kernel419/out/`, including `out/.config`, the pre-KPM backup, and all incremental build intermediates. The imported source `.git` history is intentionally omitted; the Git repository itself is new and independent.
- `clang14-toolchain-linux-arm64.tar.gz` — the actual LLVM/Clang 14.0.6 binaries and libraries used for this build, preserving `/usr/bin/*-14` and `/usr/lib/llvm-14` paths.
- `Kernel419-KPM-AnyKernel3.zip` — the final compressed MIUI AnyKernel3 package.
- `SHA256SUMS.txt` — checksums for all three assets.

## Restore the workspace

The bundled toolchain is for Linux ARM64, matching the build host. Ubuntu 24.04 ARM64 is the tested host. Install standard kernel-build host dependencies if they are not already present: `build-essential`, `bc`, `bison`, `flex`, `libssl-dev`, `cpio`, `python3`, `perl`, `libelf-dev`, `libncurses-dev`, `zlib1g-dev`, `zip`, and `unzip`.

From a clean checkout of this repository:

```sh
gh release download v1.0.0-kpm \
  --repo Elsaidmohamed/nova-kpm \
  --pattern 'nova-kpm-workspace.tar.gz' \
  --pattern 'clang14-toolchain-linux-arm64.tar.gz' \
  --pattern 'Kernel419-KPM-AnyKernel3.zip' \
  --pattern 'SHA256SUMS.txt'
sha256sum -c SHA256SUMS.txt
sudo tar -xzf clang14-toolchain-linux-arm64.tar.gz -C /
tar -xzf nova-kpm-workspace.tar.gz -C .
```

The workspace archive creates `./kernel419/`. The checked-in build script and `kernel419/` should be in the same directory.

## Incremental build

Do not run `make clean` or `make mrproper`. The `out/` directory is the retained incremental build state. The saved root configuration is `kernel419/out/.config`; it has KPM enabled, retains the existing KernelSU/root options, and leaves SUSFS disabled.

Run from the repository root after restoring the assets:

```sh
./build-incremental.sh
```

The script uses the same build command and versioned compiler paths used for this artifact: `clang-14`, `clang++-14`, `ld.lld-14`, and `LLVM=-14`. It also adds compatibility aliases for the unversioned LLVM helper names expected by this 4.19 Kbuild. It builds `Image` and `dtbo.img`; the DTB bundle comprises the three built Apollo base DTBs (`kona.dtb`, `kona-v2.dtb`, and `kona-v2.1.dtb`).

For manual invocation from `kernel419/`:

```sh
PATH="$HOME/.local/bin:$PATH" make -j6 O=out ARCH=arm64 \
  CC=clang-14 HOSTCC=clang-14 HOSTCXX=clang++-14 \
  LD=ld.lld-14 LLVM=-14 \
  KSU_VERSION=30007 \
  KSU_VERSION_FULL=v3.0.0-sukisu-nova \
  Image dtbo.img
```

To refresh the flashable package after a successful build, replace its `kernels/miui/Image` with `kernel419/out/arch/arm64/boot/Image`, `kernels/miui/dtbo.img` with `kernel419/out/arch/arm64/boot/dtbo.img`, and concatenate the three Apollo DTBs listed above into `kernels/miui/dtb`.
