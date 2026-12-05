#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Standalone Shell Entry Point (ASCII-GUI or Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export rootCraftDir

case "${1:-}" in
    --tui|-t|"")
        # shellcheck source=sh/controller/mainController.sh
        source "${rootCraftDir}/sh/controller/mainController.sh"
        runMainController
        ;;
    --cli|-c)
        export ROOTCRAFT_FORCE_CLI=1
        # shellcheck source=sh/controller/mainController.sh
        source "${rootCraftDir}/sh/controller/mainController.sh"
        runMainController
        ;;
    --help|-h)
        printf "Usage: ./rootcraft.sh [--tui | --cli]\n"
        printf "  (default)  Auto-select ASCII-GUI (whiptail/dialog) if supported, else colored CLI\n"
        printf "  --tui      Launch ASCII-GUI (whiptail/dialog) or colored CLI fallback\n"
        printf "  --cli      Force colored plain-text CLI mode\n"
        ;;
    *)
        printf "Unknown option: %s (use --tui or --cli)\n" "$1" >&2
        exit 1
        ;;
esac
