#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 01b: Launch Interactive Kernel / Buildroot menuconfig
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/../.." && pwd)}"

# shellcheck source=taskCommon.sh
source "${scriptDir}/taskCommon.sh"

mapKernelArch() {
    case "$1" in
        aarch64) printf "arm64" ;;
        armv7)   printf "arm" ;;
        x86_64)  printf "x86_64" ;;
        riscv64) printf "riscv" ;;
        *)       printf "%s" "$1" ;;
    esac
}

main() {
    unset BR2_EXTERNAL
    initTaskWorkspace

    if [[ ! -f "${absConfigOutDir}/rootcraftKernel.fragment" ]]; then
        bash "${scriptDir}/01ApplyImage.sh"
    fi

    local arch defconfig kArch localPath kernelFrag
    arch=$(jsonGet "target.arch" "aarch64")
    defconfig=$(jsonGet "target.defconfig" "qemu_aarch64_virt_defconfig")
    kArch=$(mapKernelArch "${arch}")
    localPath=$(jsonGet "kernel.localPath" "")
    kernelFrag="${absConfigOutDir}/rootcraftKernel.fragment"

    taskLogStep "Task 01b: Launching Interactive Kernel menuconfig (${arch})"

    local buildrootDir="${absBuildDir}/buildroot"
    local linuxDir="${absBuildDir}/linux"

    if [[ -n "${localPath}" ]]; then
        local resolvedLocal
        resolvedLocal=$(resolveProjectPath "${localPath}")
        if [[ -d "${resolvedLocal}" ]]; then
            linuxDir="${resolvedLocal}"
        fi
    fi

    if [[ -f "${buildrootDir}/Makefile" ]]; then
        local brOutDir="${absBuildDir}/brOut"
        mkdir -p "${brOutDir}"
        taskLogInfo "Detected Buildroot tree at ${buildrootDir}"

        if [[ ! -f "${brOutDir}/.config" ]]; then
            taskLogInfo "Initializing Buildroot output config (${defconfig})..."
            make -C "${buildrootDir}" O="${brOutDir}" "${defconfig}"
            if [[ -f "${linuxDir}/Makefile" ]]; then
                printf "LINUX_OVERRIDE_SRCDIR = %s\n" "${linuxDir}" > "${brOutDir}/local.mk"
            fi
            cat "${absConfigOutDir}/rootcraftBuildroot.fragment" >> "${brOutDir}/.config"
            make -C "${buildrootDir}" O="${brOutDir}" olddefconfig
        fi

        if [[ ! -t 0 ]]; then
            taskLogWarn "Non-interactive terminal detected; skipping interactive TUI menuconfig."
            exit 0
        fi
        make -C "${buildrootDir}" O="${brOutDir}" linux-menuconfig
        taskLogOk "Buildroot linux-menuconfig completed."
    elif [[ -f "${linuxDir}/Makefile" ]]; then
        taskLogInfo "Detected Linux kernel source tree at ${linuxDir}"
        if [[ -x "${linuxDir}/scripts/kconfig/merge_config.sh" && -f "${linuxDir}/.config" ]]; then
            ARCH="${kArch}" "${linuxDir}/scripts/kconfig/merge_config.sh" -m -O "${linuxDir}" "${linuxDir}/.config" "${kernelFrag}"
        fi
        if [[ ! -t 0 ]]; then
            taskLogWarn "Non-interactive terminal detected; skipping interactive TUI menuconfig."
            exit 0
        fi
        make -C "${linuxDir}" ARCH="${kArch}" menuconfig
        taskLogOk "Kernel menuconfig completed."
    else
        taskLogWarn "No extracted Buildroot (${buildrootDir}) or Linux (${linuxDir}) source tree found yet."
        taskLogInfo "Kernel fragment is staged at: ${kernelFrag}"
        taskLogInfo "Run Task 06 (Build Image) or point 'kernel.localPath' to an extracted kernel source tree first."
    fi
}

main "$@"
