# KernelPatch patcher provenance

The KPM image patcher used for this build comes from the official [SukiSU-Nova KernelPatch patch repository](https://github.com/SukiSU-Nova/SukiSU_KernelPatch_patch), version 0.14.0, source commit `1c5b608916357ac86a94cc736e235db1fac4a29d` (2026-10-28). The official source's [KPM supercall header](https://github.com/SukiSU-Nova/SukiSU_KernelPatch_patch/blob/1c5b608916357ac86a94cc736e235db1fac4a29d/kernel/patch/sukisu/supercall.h) defines the same three protocol markers and ABI version 2 as `kernel419/drivers/kernelsu/extension/kpm/bridge.h` in this workspace.

The ARM64 Android `kpimg` was built from that source commit in a temporary exported source copy, using `aarch64-linux-gnu-gcc` with freestanding non-PIE flags and no stack protector. The existing official `kptools` source from the same repository revision was used to patch and inspect the image. Neither the official checkout nor any other kernel source tree was modified for this build.

Bundled assets and SHA-256:

| File | SHA-256 |
|---|---|
| `release-assets/kpimg-sukisu-v0.14.0-abi-v2` | `1373f6dfac5f14628943c7d2d3526ebc95a064a7eb8f80db444ee1dff487f074` |
| `release-assets/kptools-sukisu-v0.14.0` | `1e6fd04b86fd43483f00c39e8829cbf359a93824642685f514bc6bbf8f3138bb` |

The completed image was inspected with `kptools`; it reports `patched=true`, kpimg version `0xe00`, and ARM64 Android release configuration. The flashable ZIP was also inspected after extraction, and its embedded `kernels/miui/Image` reports `patched=true`. This confirms image-patch inclusion, not runtime behavior on a physical device.

The upstream `0.11-beta` release binary was deliberately not used: its tag tree does not contain the ABI-v2 SukiSU supercall handler required by this kernel bridge.
