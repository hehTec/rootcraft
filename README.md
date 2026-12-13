# RootCraft

**General-Purpose Embedded Linux Image, Kernel, IDE & QEMU Studio**

> Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt) (`hehtec.de@gmail.com`)
> Dual-Licensed under **AGPL-3.0-or-later OR Commercial**
> Repository: `https://github.com`
> Documentation & Tutorial: `docs/index.html` (GitHub Pages)

---

## Overview

**General-Purpose Embedded Linux Image, Kernel, IDE & QEMU Studio**

**RootCraft** is a lightweight, zero-dependency configuration and build studio for Embedded Linux systems—covering Buildroot, custom Linux kernels, local ECDSA Root CA / TLS provisioning, fallback Wi-Fi AP & Dropbear SSH hardening, Monit/nftables runtime services, Eclipse CDT4 cross-projects, and QEMU emulation. Designed for low-RAM Debian developer workstations and headless SSH environments alike, it combines a symmetric Model-View-Controller (MVC) architecture across Python and POSIX/Bash Shell with clean separation between public and private board presets.

---

## Key Features

* **Multi-Board Targets:** First-class support for `aarch64`, `armv7`, `x86_64`, and `riscv64` architectures with one-click architecture defaults.
* **7-Tab Symmetric Studio:**
  1. **Target & Image (`target`):** Architecture, Buildroot `defconfig`, `.dtb`, QEMU machine profile, hostname, build directory, output image name, and parallel `-j` jobs.
  2. **Kernel & Modules (`kernel`):** Git/tarball/local kernel source settings, extra bootargs, and 19 toggleable `CONFIG_*` subsystem/driver flags (PREEMPT_RT, cpusets, NO_HZ_FULL, I2C, SPI, GPIO chardev, PWM, SocketCAN, 1-Wire, nftables, WireGuard, 802.1Q VLAN, USB RNDIS, mac80211 Wi-Fi, SquashFS zstd, OverlayFS, ext4, F2FS, NFS).
  3. **TLS & Root CA (`security`):** Automated local ECDSA P-256 Root CA (`orgName`, `caCn`, `caBasicConstraints`) and device SAN (`deviceName`, `DNS` + `IP`) TLS certificate generation.
  4. **Wi-Fi & SSH (`network`):** Fallback `hostapd` Wi-Fi AP credentials & regulatory domain, Dropbear SSH port, `root` password, `authorized_keys` deployment, and PNG-to-ASCII `/etc/motd` branding.
  5. **Services & Watchdog (`services`):** Lighttpd TLS 1.3 (`:443`), Avahi mDNS (`.local`), Monit process watchdog, `nftables` packet filter, and `gdbserver` remote debugging.
  6. **Eclipse CDT4 IDE (`ide`):** Automated `CMakeLists.txt`, cross-compiler `toolchain.cmake`, and Eclipse CDT4 + Ninja project generation (`C++17`/`C++20`/`C++23`).
  7. **Build & QEMU (`build`):** QEMU CPU, SMP cores, RAM, host SSH/HTTPS port forwarding, and 8-stage pipeline execution.
* **Symmetric Dual Frontend:**
  * **GUI:** Lightweight desktop interface built with Tkinter (`rootcraft.py`) with `< Back` / `Next >` wizard navigation, ANSI-colored log console, and interactive package installer modal.
  * **TUI / CLI:** Standalone terminal interface powered by `dialog` / `whiptail` with colored plain-text CLI fallback (`rootcraft.sh` / `rootcraft.sh --cli`).
* **Internationalization (`i18n`):** Live English (`en`) and German (`de`) UI switching across both Python GUI and Shell TUI/CLI.
* **Strict Conventions:** Enforced `camelCase` naming across all files, functions, and JSON schemas, plus clean public/private preset isolation.

---

## Project Structure

```text
rootcraft/
├── .gitignore
├── CONTRIBUTING.md
├── LICENSE
├── README.md
├── docs/                        # GitHub Pages Tutorial (Raspberry Pi 3 B+ & RPi 4)
│   ├── index.html
│   ├── style.css
│   ├── app.js
│   └── assets/                  # UI & terminal screenshots across GUI, TUI, and CLI
├── i18n/                        # Symmetric UI localization dictionaries
│   ├── de.json
│   └── en.json
├── presets/
│   ├── public/                  # Version-controlled reference board presets
│   │   ├── defaultAarch64.json
│   │   └── defaultX86_64.json
│   └── customActive.json        # Active local working configuration (git-ignored)
├── py/                          # Python MVC Frontend & Logic
│   ├── model/
│   │   ├── configModel.py
│   │   └── i18nModel.py
│   ├── view/
│   │   ├── mainWindow.py
│   │   ├── targetTabView.py
│   │   ├── kernelTabView.py
│   │   ├── securityTabView.py
│   │   ├── networkTabView.py
│   │   ├── servicesTabView.py
│   │   ├── ideTabView.py
│   │   └── buildTabView.py
│   └── controller/
│       └── mainController.py
├── sh/                          # Shell MVC TUI & Backend Workers
│   ├── model/
│   │   ├── i18nIo.sh
│   │   └── jsonIo.sh
│   ├── view/
│   │   ├── mainWindow.sh
│   │   ├── targetTabView.sh
│   │   ├── kernelTabView.sh
│   │   ├── securityTabView.sh
│   │   ├── networkTabView.sh
│   │   ├── servicesTabView.sh
│   │   ├── ideTabView.sh
│   │   └── buildTabView.sh
│   ├── controller/
│   │   └── mainController.sh
│   ├── utility/
│   │   └── ansiColor.sh         # Shared ANSI & dialog/whiptail color palette
│   └── tasks/                   # Step 5 & 6 Backend Pipeline Workers
│       ├── taskCommon.sh
│       ├── 00FetchSources.sh
│       ├── 01ApplyImage.sh
│       ├── 01bMenuconfig.sh
│       ├── 02GenSsl.sh
│       ├── 03ApplyWifiSsh.sh
│       ├── 04ApplyServices.sh
│       ├── 05GenIde.sh
│       ├── 06BuildImage.sh
│       └── 07RunQemu.sh
├── scripts/
│   ├── checkEnv.sh              # Host VM validator & interactive ASCII installer
│   └── testStep.sh              # Automated regression verification suite
├── rootcraft.py                 # Python GUI entry point
└── rootcraft.sh                 # Standalone Shell TUI / CLI entry point
```

---

## Quickstart

### 1. Clone the Repository
```bash
git clone https://github.com
cd rootcraft
```

### 2. Verify Host Environment & Install Dependencies
Run the environment checker on your Debian Linux VM. If any required or optional packages are missing, an interactive checklist allows you to select and install them automatically (use `--check` for non-interactive CI runs or `--checklist` to jump directly to the package selector):
```bash
chmod +x scripts/checkEnv.sh
./scripts/checkEnv.sh
```

### 3. Launch RootCraft
* **Graphical User Interface (GUI):**
  ```bash
  python3 rootcraft.py
  ```
* **Terminal User Interface (ASCII-GUI / Colored CLI):**
  ```bash
  ./rootcraft.sh          # Auto-selects dialog/whiptail ASCII-GUI, falls back to colored CLI
  ./rootcraft.sh --cli    # Force colored plain-text CLI mode
  ```

### 4. Step-by-Step Board Tutorial & Regression Suite
* **Raspberry Pi 3 Model B+ & Raspberry Pi 4 Walkthrough:** Open `docs/index.html` (or view via GitHub Pages).
* **Automated Regression Verification:**
  ```bash
  ./scripts/testStep.sh
  ```

---

## Incremental Build Roadmap

- [x] **Step 0:** Repo metadata (`.gitignore`, `LICENSE`, `CONTRIBUTING.md`, `README.md`) + interactive `scripts/checkEnv.sh`.
- [x] **Step 1:** Base JSON presets, `i18n` (`en`/`de`) dictionaries, and symmetric MVC Model implementation (`py/model/*`, `sh/model/*`).
- [x] **Step 2:** Main Window Skeleton (`rootcraft.py`, `rootcraft.sh`, controllers, views, shared `sh/utility/ansiColor.sh`, and interactive dependency checklist modals).
- [x] **Step 3:** Render Tab 1 (`Target & Image`) fields with `buildDir` folder picker and verify saving to `presets/customActive.json`.
- [x] **Step 4:** Render all remaining 6 configuration tabs symmetrically across Python GUI and Shell TUI/CLI with live `i18n` bindings.
- [x] **Step 5:** Implement backend worker scripts (`sh/tasks/01ApplyImage.sh` through `07RunQemu.sh`) with end-to-end artifact verification.
- [x] **Step 6:** Automated Linux kernel source fetching & caching (`sh/tasks/00FetchSources.sh`) and QEMU emulation (`raspi3b` / `virt`) with interactive UART console, Dropbear SSH, and TLS 1.3 Lighttpd verification.
- [x] **Step 7:** Static GitHub Pages tutorial (`docs/index.html`, `docs/style.css`, `docs/app.js`) covering Raspberry Pi 3 Model B+ & Raspberry Pi 4 workflows across GUI, TUI, and CLI.

---

## Contributing & Branch Rules

* **`main`:** Stable, tagged releases only.
* **`dev`:** Daily integration branch. Please target all pull requests against `dev`.
* **CLA & Developer Certificate of Origin (DCO):** All commits must be signed off using `git commit -s` and comply with the dual-license grant. See `CONTRIBUTING.md` for full details.

---

## Acknowledgments & Transparency

In the spirit of open-source transparency, all project scripts, boilerplate, repository scaffolding, and symmetric MVC modules in RootCraft were generated with the assistance of Google's AI assistant (LLM), and subsequently reviewed, adapted, and maintained by **Heh Tec UG (haftungsbeschränkt)**.

---

## Disclaimer & Authorized Use

**RootCraft** is provided strictly for lawful embedded systems engineering, hardware prototyping, educational use, and authorized security testing. **Heh Tec UG (haftungsbeschränkt)** provides this software "AS IS" without warranty of any kind and expressly disclaims all responsibility and liability for any misuse, unauthorized access, unlawful deployment, hardware damage, data loss, or other harmful use resulting from the software or images built with it. Users are solely responsible for ensuring that their use of RootCraft complies with all applicable local, national, and international laws, export controls, and wireless regulatory requirements.

---

## License

RootCraft is dual-licensed under **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)** or a **Commercial License** from Heh Tec UG (haftungsbeschränkt). For commercial licensing inquiries, contact `hehtec.de@gmail.com`.
