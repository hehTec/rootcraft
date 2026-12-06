# RootCraft

**General-Purpose Embedded Linux Image, Kernel, IDE & QEMU Studio**

> Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt) (`hehtec.de@gmail.com`)
> Dual-Licensed under **AGPL-3.0-or-later OR Commercial**
> Repository: `https://github.com`

---

## Overview

**General-Purpose Embedded Linux Image, Kernel, IDE & QEMU Studio**

**RootCraft** is a lightweight, zero-dependency configuration and build studio for Embedded Linux systems—covering Buildroot, custom Linux kernels, Eclipse CDT4 projects, and QEMU emulation. Designed for low-RAM Debian developer workstations and headless SSH environments alike, it combines a symmetric Model-View-Controller (MVC) architecture across Python and POSIX/Bash Shell with clean separation between public and private board presets.

---

## Key Features

* **Multi-Board Targets:** First-class support for `aarch64`, `armv7`, `x86_64`, and `riscv64` architectures.
* **Buildroot & Custom Kernel Workflows:** Streamlined fetching, `defconfig` / fragment management, `menuconfig` integration, and cross-compilation.
* **Eclipse CDT4 Project Generation:** Automated workspace and indexer metadata generation for embedded C/C++ and kernel development.
* **Symmetric Dual Frontend:**
  * **GUI:** Lightweight desktop interface built with Tkinter (`rootcraft.py`) with ANSI-colored log console and interactive package installer modal.
  * **TUI / CLI:** Standalone terminal interface powered by `dialog` / `whiptail` with colored plain-text CLI fallback (`rootcraft.sh` / `rootcraft.sh --cli`).
* **Internationalization (`i18n`):** Live English (`en`) and German (`de`) UI switching across both Python GUI and Shell TUI/CLI.
* **Integrated QEMU Studio:** One-click target emulation with configurable CPU, memory, networking, and SSH port forwarding.
* **Strict Conventions:** Enforced `camelCase` naming across all files, functions, and JSON schemas, plus clean public/private preset isolation.

---

## Project Structure

```text
rootcraft/
├── .gitignore
├── CONTRIBUTING.md
├── LICENSE
├── README.md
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
│   │   └── targetTabView.py
│   └── controller/
│       └── mainController.py
├── sh/                          # Shell MVC TUI & Backend Workers
│   ├── model/
│   │   ├── i18nIo.sh
│   │   └── jsonIo.sh
│   ├── view/
│   │   ├── mainWindow.sh
│   │   └── targetTabView.sh
│   ├── controller/
│   │   └── mainController.sh
│   ├── utility/
│   │   └── ansiColor.sh         # Shared ANSI & dialog/whiptail color palette
│   └── tasks/
│       ├── 01ApplyImage.sh
│       └── ...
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

---

## Incremental Build Roadmap

- [x] **Step 0:** Repo metadata (`.gitignore`, `LICENSE`, `CONTRIBUTING.md`, `README.md`) + interactive `scripts/checkEnv.sh`.
- [x] **Step 1:** Base JSON presets, `i18n` (`en`/`de`) dictionaries, and symmetric MVC Model implementation (`py/model/*`, `sh/model/*`).
- [x] **Step 2:** Main Window Skeleton (`rootcraft.py`, `rootcraft.sh`, controllers, views, shared `sh/utility/ansiColor.sh`, and interactive dependency checklist modals).
- [x] **Step 3:** Render Tab 1 (`Target & Image`) fields with `buildDir` folder picker and verify saving to `presets/customActive.json`.
- [ ] **Step 4:** Render remaining configuration tabs and bottom log console.
- [ ] **Step 5:** Implement backend worker scripts (`sh/tasks/01ApplyImage.sh` through `07RunQemu.sh`).

---

## Contributing & Branch Rules

* **`main`:** Stable, tagged releases only.
* **`dev`:** Daily integration branch. Please target all pull requests against `dev`.
* **CLA & Developer Certificate of Origin (DCO):** All commits must be signed off using `git commit -s` and comply with the dual-license grant. See `CONTRIBUTING.md` for full details.

---

## Acknowledgments & Transparency

In the spirit of open-source transparency, all project scripts, boilerplate, repository scaffolding, and symmetric MVC modules in RootCraft were generated with the assistance of Google's AI assistant (LLM), and subsequently reviewed, adapted, and maintained by **Heh Tec UG (haftungsbeschränkt)**.

---

## License

RootCraft is dual-licensed under **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)** or a **Commercial License** from Heh Tec UG (haftungsbeschränkt). For commercial licensing inquiries, contact `hehtec.de@gmail.com`.
