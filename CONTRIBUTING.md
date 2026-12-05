# Contributing to RootCraft

Thank you for your interest in improving **RootCraft**!

## Contributor License Agreement (CLA) & Developer Certificate of Origin (DCO)

Because RootCraft is dual-licensed under **GNU AGPLv3** and a **Commercial License**,
we require all contributors to agree to the following terms before Pull Requests
can be merged:

1. **Developer Certificate of Origin (DCO):**
   Every commit must include a `Signed-off-by` line (`git commit -s`), certifying
   that you wrote the code or have the right to submit it under an open-source license.

2. **Commercial Relicensing Grant:**
   By submitting a Pull Request, issue patch, or translation (`i18n/*.json`), you
   grant the project maintainers a perpetual, worldwide, non-exclusive, royalty-free,
   irrevocable license to reproduce, modify, distribute, and relicense your
   contributions under both the **GNU AGPLv3** and **Commercial Licenses**.

## Code & File Header Standards

Every new source file (`.py`, `.sh`, etc.) must start with the standard header:

```text
# SPDX-License-Identifier: AGPL-3.0-or-later OR Commercial
# Copyright (c) 2026 [Your Company / Author Name]
# Description: <Brief one-line description of this file>
```

## How to Submit Changes

1. Fork the repository and create a feature branch (`git checkout -b feat/my-feature`).
2. Test your changes in both GUI (`rootcraft.py`) and TUI (`rootcraft-tui.sh`) modes.
3. Commit with sign-off: `git commit -s -m "feat: add short description"`.
4. Push to your fork and open a Pull Request.
