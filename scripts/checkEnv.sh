#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Host VM Environment Validator & Interactive ASCII Package Installer
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/.." && pwd)}"

# shellcheck source=../sh/utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

# --- CLI Flags ---
nonInteractive=0
directChecklist=0
case "${1:-}" in
    --check|--non-interactive)
        nonInteractive=1
        ;;
    --checklist)
        directChecklist=1
        ;;
esac

# --- State Arrays ---
declare -a missingReqPkgs=()
declare -a missingOptPkgs=()
declare -A pkgDescMap=()
declare -A seenPkgs=()

addMissingPackage() {
    local pkgName="$1"
    local isRequired="$2"
    local description="$3"

    local singlePkg
    for singlePkg in ${pkgName}; do
        if [[ -z "${seenPkgs[${singlePkg}]:-}" ]]; then
            seenPkgs["${singlePkg}"]=1
            pkgDescMap["${singlePkg}"]="${description}"
            if [[ "${isRequired}" == "required" ]]; then
                missingReqPkgs+=("${singlePkg}")
            else
                missingOptPkgs+=("${singlePkg}")
            fi
        fi
    done
}

printHeader() {
    printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
    printf "${cCyan}|  RootCraft — Debian Host Environment & Dependency Studio   |${cReset}\n"
    printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
}

checkCommand() {
    local cmdName="$1"
    local pkgHint="$2"
    local isRequired="$3"
    local desc="$4"

    if command -v "${cmdName}" >/dev/null 2>&1; then
        printf "  [${cGreen}OK${cReset}]   %-20s (%s)\n" "${cmdName}" "$(command -v "${cmdName}")"
    else
        if [[ "${isRequired}" == "required" ]]; then
            printf "  [${cRed}MISS${cReset}] %-20s -> pkg: %s\n" "${cmdName}" "${pkgHint}"
        else
            printf "  [${cYellow}OPT${cReset}]  %-20s -> pkg: %s\n" "${cmdName}" "${pkgHint}"
        fi
        addMissingPackage "${pkgHint}" "${isRequired}" "${desc}"
    fi
}

checkPythonModule() {
    local modName="$1"
    local pkgHint="$2"
    local isRequired="$3"
    local desc="$4"

    if python3 -c "import ${modName}" >/dev/null 2>&1; then
        printf "  [${cGreen}OK${cReset}]   python3:%-12s (available)\n" "${modName}"
    else
        if [[ "${isRequired}" == "required" ]]; then
            printf "  [${cRed}MISS${cReset}] python3:%-12s -> pkg: %s\n" "${modName}" "${pkgHint}"
        else
            printf "  [${cYellow}OPT${cReset}]  python3:%-12s -> pkg: %s\n" "${modName}" "${pkgHint}"
        fi
        addMissingPackage "${pkgHint}" "${isRequired}" "${desc}"
    fi
}

checkSystemInfo() {
    printf "\n${cCyan}[1/4] Host System & Resources${cReset}\n"
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        printf "  OS:           %s\n" "${PRETTY_NAME:-Unknown Linux}"
    fi
    local totalRamMb
    totalRamMb=$(awk '/MemTotal/ {printf "%.0f", $2/1024}' /proc/meminfo 2>/dev/null || echo "0")
    local freeDiskGb
    freeDiskGb=$(df -BG . | awk 'NR==2 {print $4}' | tr -d 'G')
    printf "  RAM:          %s MB\n" "${totalRamMb}"
    printf "  Free Disk:    %s GB (current workspace)\n" "${freeDiskGb}"

    if [[ "${freeDiskGb}" -lt 15 ]]; then
        printf "  [${cYellow}WARN${cReset}] Less than 15 GB free disk space; Buildroot/Kernel builds may fail.\n"
    fi
}

runAllChecks() {
    missingReqPkgs=()
    missingOptPkgs=()
    pkgDescMap=()
    seenPkgs=()

    printf "\n${cCyan}[2/4] Core CLI & JSON Tooling${cReset}\n"
    checkCommand "bash" "bash" "required" "POSIX/Bash shell interpreter"
    checkCommand "python3" "python3" "required" "Python 3 runtime for GUI & models"
    checkCommand "jq" "jq" "required" "JSON processor for Shell MVC"
    checkCommand "git" "git" "required" "Version control & kernel/Buildroot fetch"
    checkCommand "make" "build-essential" "required" "GNU Make & C/C++ build toolchain"
    checkCommand "gcc" "build-essential" "required" "Host GCC compiler"

    printf "\n${cCyan}[3/4] Symmetric UI Frontends (TUI & GUI)${cReset}\n"
    checkCommand "whiptail" "whiptail" "required" "Primary ASCII/TUI dialog engine"
    checkCommand "dialog" "dialog" "optional" "Alternative ASCII/TUI dialog engine"
    checkPythonModule "tkinter" "python3-tk" "optional" "Lightweight Python Tk GUI toolkit"
    checkPythonModule "gi" "python3-gi" "optional" "Python GObject introspection (GTK3)"
    if ! python3 -c "import gi; gi.require_version('Gtk', '3.0'); from gi.repository import Gtk" >/dev/null 2>&1; then
        printf "  [${cYellow}OPT${cReset}]  %-20s -> pkg: gir1.2-gtk-3.0\n" "gtk3-typelib"
        addMissingPackage "gir1.2-gtk-3.0" "optional" "GTK 3.0 GObject typelib bindings"
    else
        printf "  [${cGreen}OK${cReset}]   %-20s (available)\n" "gtk3-typelib"
    fi

    printf "\n${cCyan}[4/4] Kernel, Buildroot & QEMU Tooling${cReset}\n"
    checkCommand "bc" "bc" "required" "Arbitrary precision calculator (Kernel)"
    checkCommand "bison" "bison" "required" "Parser generator (Kernel/Buildroot)"
    checkCommand "flex" "flex" "required" "Lexical analyzer (Kernel/Buildroot)"
    checkCommand "cpio" "cpio" "required" "Initramfs archive utility"
    checkCommand "unzip" "unzip" "required" "Archive extraction utility"
    checkCommand "rsync" "rsync" "required" "Rootfs & overlay synchronization"
    checkCommand "qemu-system-x86_64" "qemu-system-x86" "optional" "QEMU x86_64 target emulator"
    checkCommand "qemu-system-aarch64" "qemu-system-arm" "optional" "QEMU ARM64/ARMv7 target emulator"
    checkCommand "qemu-system-riscv64" "qemu-system-misc" "optional" "QEMU RISC-V 64 target emulator"
}

runAsciiChecklistInstaller() {
    local -a checklistItems=()
    local pkg

    for pkg in "${missingReqPkgs[@]}"; do
        checklistItems+=("${pkg}" "[REQUIRED] ${pkgDescMap[${pkg}]}" "ON")
    done
    for pkg in "${missingOptPkgs[@]}"; do
        checklistItems+=("${pkg}" "[OPTIONAL] ${pkgDescMap[${pkg}]}" "OFF")
    done

    local totalItems=$(( ${#missingReqPkgs[@]} + ${#missingOptPkgs[@]} ))
    local listHeight=${totalItems}
    if [[ "${listHeight}" -gt 14 ]]; then
        listHeight=14
    fi
    local boxHeight=$(( listHeight + 8 ))

    local selectedRaw=""
    local tuiTool=""
    if command -v dialog >/dev/null 2>&1; then
        tuiTool="dialog"
    elif command -v whiptail >/dev/null 2>&1; then
        tuiTool="whiptail"
    fi

    if [[ -n "${tuiTool}" ]]; then
        set +e
        selectedRaw=$("${tuiTool}" --title "RootCraft — Dependency Installer" \
            --checklist "Use [SPACE] to toggle packages, [TAB] to move, and [ENTER] to install:" \
            "${boxHeight}" 78 "${listHeight}" \
            "${checklistItems[@]}" \
            3>&1 1>&2 2>&3)
        local dialogStatus=$?
        set -e

        if [[ "${dialogStatus}" -ne 0 ]]; then
            printf "\n${cYellow}[INFO] Installation canceled by user.${cReset}\n"
            return 1
        fi
    else
        # Pure-ASCII fallback when neither dialog nor whiptail is installed
        printf "\n${cCyan}+------------------------------------------------------------+${cReset}\n"
        printf "${cCyan}|          ASCII Dependency Checklist (No TUI Engine)        |${cReset}\n"
        printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
        for pkg in "${missingReqPkgs[@]}"; do
            printf "  [X] %-22s (REQUIRED) %s\n" "${pkg}" "${pkgDescMap[${pkg}]}"
        done
        for pkg in "${missingOptPkgs[@]}"; do
            printf "  [ ] %-22s (OPTIONAL) %s\n" "${pkg}" "${pkgDescMap[${pkg}]}"
        done
        printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
        printf "Install all REQUIRED packages now? [Y/n]: "
        local reply=""
        read -r reply
        if [[ "${reply}" =~ ^[Nn]$ ]]; then
            printf "${cYellow}[INFO] Installation canceled by user.${cReset}\n"
            return 1
        fi
        selectedRaw="${missingReqPkgs[*]}"
    fi

    # Strip quotes returned by whiptail/dialog
    selectedRaw="${selectedRaw//\"/}"
    if [[ -z "${selectedRaw// /}" ]]; then
        printf "\n${cYellow}[INFO] No packages selected.${cReset}\n"
        return 1
    fi

    # Convert space-separated string into array
    local -a selectedPkgs=()
    read -r -a selectedPkgs <<< "${selectedRaw}"

    printf "\n${cCyan}+------------------------------------------------------------+${cReset}\n"
    printf "${cCyan}| Executing APT Installation                                 |${cReset}\n"
    printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
    printf "  Packages: ${cBold}%s${cReset}\n\n" "${selectedPkgs[*]}"

    sudo apt-get update
    sudo apt-get install -y "${selectedPkgs[@]}"

    printf "\n${cGreen}[OK] Package installation finished. Re-verifying environment...${cReset}\n"
    return 0
}

main() {
    if [[ "${directChecklist}" -eq 1 ]]; then
        runAllChecks >/dev/null 2>&1
        if [[ "${#missingReqPkgs[@]}" -eq 0 && "${#missingOptPkgs[@]}" -eq 0 ]]; then
            printf "\n${cGreen}[READY] All required and optional packages are already installed!${cReset}\n"
            exit 0
        fi
        runAsciiChecklistInstaller
        exit $?
    fi

    printHeader
    checkSystemInfo
    runAllChecks

    local reqCount=${#missingReqPkgs[@]}
    local optCount=${#missingOptPkgs[@]}

    printf "\n${cCyan}+------------------------------------------------------------+${cReset}\n"
    if [[ "${reqCount}" -eq 0 && "${optCount}" -eq 0 ]]; then
        printf "| Result: ${cGreen}READY${cReset} — All required & optional tools installed!    |\n"
        printf "${cCyan}+------------------------------------------------------------+${cReset}\n"
        exit 0
    fi

    if [[ "${reqCount}" -gt 0 ]]; then
        printf "| Result: ${cRed}INCOMPLETE${cReset} (%d required, %d optional missing)       |\n" "${reqCount}" "${optCount}"
    else
        printf "| Result: ${cGreen}READY${cReset} (0 required missing, %d optional available)    |\n" "${optCount}"
    fi

    printf "${cCyan}+------------------------------------------------------------+${cReset}\n"

    if [[ "${nonInteractive}" -eq 1 || ! -t 0 ]]; then
        [[ "${reqCount}" -gt 0 ]] && exit 1 || exit 0
    fi

    printf "\nLaunch interactive ASCII package checklist installer? [Y/n]: "
    local launchPrompt=""
    read -r launchPrompt

    if [[ ! "${launchPrompt}" =~ ^[Nn]$ ]]; then
        if runAsciiChecklistInstaller; then
            runAllChecks
            if [[ "${#missingReqPkgs[@]}" -gt 0 ]]; then
                printf "\n${cRed}[FAIL] Some required packages are still missing.${cReset}\n"
                exit 1
            fi
            printf "\n${cGreen}[READY] RootCraft host environment is verified!${cReset}\n"
            exit 0
        fi
    fi

    [[ "${reqCount}" -gt 0 ]] && exit 1 || exit 0
}

main "$@"
