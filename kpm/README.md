# Kernel Parameter Preview Tool

Read-only KernelPatch module for arm64. It has an in-source static test table, reads `saved_command_line` through KernelPatch's symbol resolver when available, and prints a proposed command line after replacing matching keys and appending absent test keys. The proposal is assembled in private memory and is **not applied** to kernel state.

## Build (without building the kernel)

Use the official `bmax121/KernelPatch` SDK tree and an AArch64 Linux cross-compiler:

```sh
make -C kpm KP_DIR=/path/to/KernelPatch TARGET_COMPILE=aarch64-linux-gnu-
```

Output: `kpm/kpm_preview.kpm`.

## Runtime and safety

KPM initialization runs when KernelPatch loads the module. This is not Linux's `early_initcall` phase. By then Linux has already parsed its boot command line, so attempting to hook an early parser from a dynamically loaded KPM cannot retroactively affect boot parameters and may destabilize the device. This module therefore does not install hooks or write command-line memory: it only logs a preview. It does not access external files.

A `.kpm` file alone does not ensure persistence across reboot. Load it using the device's supported KernelPatch/APatch module manager and enable that module for boot if the manager offers that option. Test on a recoverable device and review kernel logs. This artifact does not modify kernel images or build the kernel.
