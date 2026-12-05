# Contributing to RootCraft

Thank you for your interest in contributing to **RootCraft**! Please review these guidelines before submitting issues or pull requests.

---

## 1. Branching Strategy

* **`main`**: Stable, tagged releases only. Do not open pull requests directly against `main`.
* **`dev`**: Active daily integration branch. All feature branches and bug fixes must target `dev`.

---

## 2. Coding Standards & Conventions

To maintain strict symmetry across the Python and Shell codebases, all contributions must adhere to the following rules:

* **Naming Convention:** Use strict `camelCase` for all filenames, directories, variables, functions, and JSON schema keys (e.g., `configModel.py`, `jsonIo.sh`, `customActive.json`, `loadActivePreset`). Exceptions are standard repo metadata files (`README.md`, `LICENSE`, `CONTRIBUTING.md`) and numbered task prefixes (`01ApplyImage.sh`).
* **Symmetric MVC Architecture:** Keep business logic/data (`model/`), UI rendering (`view/`), and event routing (`controller/`) strictly decoupled across both `py/` and `sh/`.
* **Zero Heavy Dependencies:** Keep the core studio lightweight for low-RAM Debian workstations and headless SSH sessions. Avoid introducing third-party Python/Shell dependencies beyond standard Debian packages.
* **Preset Hygiene:** Never commit local working states (`presets/customActive.json`) or proprietary board configurations into `presets/public/`.

---

## 3. Contributor License Agreement (CLA) & Developer Certificate of Origin (DCO)

Because RootCraft is dual-licensed under **GNU AGPLv3 (`AGPL-3.0-or-later`)** and a **Commercial License**, all contributors must agree to the following terms before Pull Requests can be merged:

1. **Developer Certificate of Origin (DCO):**
   Every commit must include a `Signed-off-by` line (`git commit -s`), certifying that you wrote the code or have the right to submit it under an open-source license:
   ```bash
   git commit -s -m "feat(model): add schema validation for target architectures"
   ```
   This automatically appends:
   ```text
   Signed-off-by: Your Name <your.email@example.com>
   ```

2. **Commercial Relicensing Grant:**
   By submitting a Pull Request, issue patch, or translation (`i18n/*.json`), you grant the project maintainers (`Heh Tec UG (haftungsbeschränkt)`) a perpetual, worldwide, non-exclusive, royalty-free, irrevocable license to reproduce, modify, distribute, and relicense your contributions under both the **GNU AGPLv3** and **Commercial Licenses**.

---

## 4. How to Submit Changes

1. Fork the repository and create a feature branch off `dev` (`git checkout -b feat/myFeature dev`).
2. Ensure all new files include the standard copyright and license header:
   ```text
   Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
   SPDX-License-Identifier: AGPL-3.0-or-later
   ```
3. Verify `./scripts/checkEnv.sh` passes and test your changes in both GUI (`rootcraft.py`) and TUI (`rootcraft.sh`) modes.
4. Commit with sign-off: `git commit -s -m "feat: add short description"`.
5. Push to your fork and open a Pull Request targeting `dev`.
