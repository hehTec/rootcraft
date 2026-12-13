#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Python Tkinter Desktop GUI Entry Point
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import sys
from pathlib import Path

projectRoot = Path(__file__).resolve().parent
if str(projectRoot) not in sys.path:
    sys.path.insert(0, str(projectRoot))

from py.controller.mainController import MainController


def main() -> int:
    app = MainController(projectRoot=projectRoot)
    app.run()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
