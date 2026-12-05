#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Shared ANSI & ASCII-GUI (Newt/Dialog) Color Palette
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

initAnsiColors() {
    if [[ (-t 1 || -t 2 || "${FORCE_COLOR:-0}" == "1") && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
        cReset=$'\033[0m'
        cBold=$'\033[1m'
        cDim=$'\033[2m'
        cRed=$'\033[0;31m'
        cGreen=$'\033[0;32m'
        cYellow=$'\033[1;33m'
        cBlue=$'\033[1;34m'
        cMagenta=$'\033[0;35m'
        cCyan=$'\033[1;36m'
        cWhite=$'\033[0;37m'
        cBrightRed=$'\033[1;91m'
        cBrightGreen=$'\033[1;92m'
        cBrightYellow=$'\033[1;93m'
        cBrightCyan=$'\033[1;96m'

        # Color theme for whiptail (libnewt) ASCII-GUI dialogs
        export NEWT_COLORS='
            root=white,blue
            window=black,lightgray
            border=blue,lightgray
            shadow=black,black
            title=blue,lightgray
            button=white,blue
            actbutton=yellow,red
            compactbutton=black,lightgray
            checkbox=black,lightgray
            actcheckbox=white,blue
            entry=white,blue
            label=black,lightgray
            listbox=black,lightgray
            actlistbox=white,blue
            textbox=black,lightgray
            acttextbox=white,blue
            helpline=white,blue
            roottext=cyan,blue
        '
    else
        cReset=""
        cBold=""
        cDim=""
        cRed=""
        cGreen=""
        cYellow=""
        cBlue=""
        cMagenta=""
        cCyan=""
        cWhite=""
        cBrightRed=""
        cBrightGreen=""
        cBrightYellow=""
        cBrightCyan=""
        unset NEWT_COLORS || true
    fi
}

stripAnsiColors() {
    sed -E 's/\x1B\[[0-9;]*[mK]//g'
}

ansiToDialogColors() {
    sed -E \
        -e 's/\x1B\[0m/\\Zn/g' \
        -e 's/\x1B\[1m/\\Zb/g' \
        -e 's/\x1B\[2m/\\Zn/g' \
        -e 's/\x1B\[(0;)?31m/\\Z1/g' \
        -e 's/\x1B\[(1;)?91m/\\Zb\\Z1/g' \
        -e 's/\x1B\[(0;)?32m/\\Z2/g' \
        -e 's/\x1B\[(1;)?92m/\\Zb\\Z2/g' \
        -e 's/\x1B\[(0;|1;)?33m/\\Zb\\Z3/g' \
        -e 's/\x1B\[(1;)?93m/\\Zb\\Z3/g' \
        -e 's/\x1B\[(0;|1;)?34m/\\Zb\\Z4/g' \
        -e 's/\x1B\[(0;|1;)?35m/\\Z5/g' \
        -e 's/\x1B\[(0;|1;)?36m/\\Zb\\Z6/g' \
        -e 's/\x1B\[(1;)?96m/\\Zb\\Z6/g' \
        -e 's/\x1B\[(0;|1;)?37m/\\Z7/g' \
        -e 's/\x1B\[[0-9;]*[mK]//g'
}

initAnsiColors
