# RootCraft

**General-Purpose Embedded Linux Image, Kernel, IDE & QEMU Studio**

RootCraft is a lightweight, zero-dependency configuration and build studio for Embedded Linux systems (Buildroot, custom Linux kernels, Eclipse CDT4 projects, and QEMU). Designed for low-RAM developer workstations and headless SSH environments alike.

## Key Features

* **Multi-Board & Multi-Architecture:** Built-in presets (defaulting to **Raspberry Pi 3 B+ `aarch64`**) plus custom `aarch64`, `armv7`, `x86_64`, and `riscv64` targets.
* **Flexible Kernel Sources:** Use the default Raspberry Pi LTS kernel (`rpi-6.18.y`), any custom Git repository/branch, HTTP(S) tarball, or local source directory.
* **Modular Kernel Fragment Generator:** Toggle real-time (`CONFIG_PREEMPT`, `CONFIG_CPUSETS`), industrial buses (`I2C`, `SPI`, `GPIO`, `PWM`, `CAN`, `1-Wire`), networking (`nftables`, `WireGuard`, `VLAN`), and filesystems (`SquashFS`, `OverlayFS`, `F2FS`) without digging through thousands of symbols—or launch `linux-menuconfig` directly.
* **Zero-Dependency Dual Frontend:**
  * **Desktop GUI (`rootcraft.py`):** Native GTK3 (`PyGObject`) interface with automatic Tkinter fallback.
  * **Headless TUI (`rootcraft-tui.sh`):** Interactive terminal wizard (`whiptail`/`dialog`) over SSH.
* **Integrated Appliance Tooling:** Local Root CA + ECDSA P-256 TLS certificate generation, Wi-Fi/Dropbear SSH setup, `monit` service watchdogs, Eclipse CDT4 + Ninja scaffolding, and QEMU test runner.

## Quickstart

```bash
# Desktop GUI (auto-detects GTK or Tkinter)
./rootcraft.py --ui auto

# Terminal / SSH TUI
./rootcraft-tui.sh
```

## Licensing

RootCraft is dual-licensed under the **GNU AGPLv3** and a **Commercial License**. See [LICENSE](LICENSE) and [CONTRIBUTING.md](CONTRIBUTING.md) for details.
