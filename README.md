# Windows on Pixel (Tensor) via QEMU + KVM

This project documents a **working setup to run Windows (including Windows PE / Recovery)** on Google Pixel devices powered by **Tensor SoCs**, using **QEMU + /dev/kvm** inside an **Android Linux chroot** environment.

The main challenge is **Tensor’s big.LITTLE CPU topology and KVM behavior during early boot**, which causes Windows to hang at the EDK2 screen unless CPU affinity is carefully controlled.

This repository provides a `run.sh` script and a prebuilt QEMU binary to solve that.![3](imgs/3.jpg)

![1](imgs/1.jpg)

------

## Key Problem: Windows Hangs at EDK2 on Tensor

On Pixel Tensor devices, starting Windows with QEMU + KVM **without CPU pinning** often results in:

- Windows stuck at the **EDK2 / UEFI splash**
- No disk activity
- No crash, just never boots

This happens even though Linux guests boot fine.

### Root Cause (Likely)

- Tensor uses **heterogeneous cores (big + little)**
- During very early boot, Windows + EDK2 appears to be **sensitive to CPU topology and scheduling**
- If all cores are available immediately, EDK2 may stall indefinitely

### Solution

Use `taskset` to:

1. **Restrict QEMU to a subset of cores at launch**
2. Let Windows pass the EDK2 phase safely
3. **Unlock all cores after a short delay** for full performance

This is exactly what `run.sh` does.

------

## Why `taskset f` Is Required

At startup, QEMU is launched with:

```
taskset f qemu-system-aarch64 ...
```

This pins the process to a **safe subset of CPU cores**, preventing Windows from seeing an unstable CPU topology during UEFI initialization.

After Windows passes early boot, the script waits a few seconds and then:

- Unlocks CPU affinity for the QEMU process
- Unlocks affinity for **all QEMU threads**
- Allows Windows to use **all Tensor cores** at full performance

You can adjust the delay here:

```
sleep 18
```

Different Tensor generations or workloads may require different values.

------

## Display Device: Why `ramfb` Is Used

### The Problem with virtio-gpu-pci

- Most GNU/Linux and Termux-provided QEMU builds **do not include `ramfb`**
- The usual fallback is `virtio-gpu-pci`
- However on Windows:
  - No display during early boot
  - No Windows installer UI
  - No Windows Recovery / PE UI
  - Even with VirtIO drivers installed, boot-time display is unavailable.

This makes `virtio-gpu-pci` **not recommended** for Windows on ARM in this context.

### Why `ramfb` Is the Best Choice

- Works immediately at UEFI stage
- Displays Windows installer, PE, Recovery, and first boot reliably
- No guest drivers required
- Extremely stable

Because most distributions do not ship QEMU with `ramfb` enabled, **a custom QEMU binary is required**.

------

## Prebuilt QEMU Binary

I provide a **custom-built `qemu-system-aarch64` with `ramfb` support** in: https://github.com/EdwardLab/qemu-system-aarch64-ramfb-build/releases/

This binary is built specifically for this use case.

If you prefer, you can also:

- Build QEMU yourself
- Replace the binary
- Modify any QEMU arguments freely

------

## Environment

This setup runs in:

- **Android**
- **Linux chroot** (e.g. Ubuntu 24.04)
- Using the device’s native **/dev/kvm**

In my case:

- Device: **Pixel 10 Pro XL**
- SoC: **Tensor G5**
- Guest: Windows 11 ARM
- Performance: very smooth after full CPU unlock

------

## Script Overview (`run.sh`)

The script does the following:

- Launches QEMU with:
  - KVM acceleration
  - UEFI (AAVMF)
  - `ramfb` display
  - USB input devices
  - User-mode networking with port forwarding
- Pins CPU affinity during early boot
- Unlocks all cores after a configurable delay
- Supports Windows PE and Recovery environments

Important parameters you may want to change:

- Disk image path
- Firmware paths
- Memory size
- CPU count
- Port forwarding rules
- Sleep duration before unlocking CPUs

Refer to QEMU documentation for details.

------

## Firmware and Paths

This setup uses:

- `-L /usr/share/qemu`
- AAVMF firmware (`AAVMF_CODE.fd` / `AAVMF_VARS.fd`)

You may need to adjust paths depending on your distribution or chroot layout.

ISO images, disk images, and port mappings can all be customized via standard QEMU arguments.

------

## Enabling KVM (pkvm + NVHE) on Pixel

To get usable KVM performance, **pkvm must be enabled and accessible**.

### Steps

Boot into bootloader, then run:

```
fastboot oem pkvm enable
fastboot oem cmdline add kvm-arm.mode=nvhe
fastboot oem cmdline show
```

Reboot into Android afterward.

Even if:

```
cat /proc/cmdline
```

still shows:

```
kvm-arm.mode=protected
```

KVM may still be working correctly.

### Disable NVHE

```
fastboot oem cmdline del kvm-arm.mode=nvhe
```

------

## Final Notes

This project is experimental but proven to work.

You are encouraged to:

- Modify `run.sh`
- Adjust CPU pinning behavior
- Rebuild QEMU
- Tune performance for your Tensor generation

This repository exists to document a **real, working solution** to running Windows on Pixel hardware using native KVM.

![2](imgs/2.jpg)