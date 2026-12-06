#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 07: Launch QEMU Emulation Instance & Smoke-Boot Validator
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/../.." && pwd)}"

# shellcheck source=taskCommon.sh
source "${scriptDir}/taskCommon.sh"

smokeTest=0
case "${1:-}" in
    --smoke-test)
        smokeTest=1
        ;;
esac

findKernelImage() {
    local searchDirs=(
        "${absBuildDir}"
        "${absBuildDir}/brOut/images"
        "${absBuildDir}/linux/arch/arm64/boot"
        "${absBuildDir}/linux/arch/arm/boot"
        "${absBuildDir}/linux/arch/x86/boot"
        "${absBuildDir}/linux/arch/riscv/boot"
    )
    local names=("Image" "zImage" "bzImage" "vmlinuz")
    local dir name
    for dir in "${searchDirs[@]}"; do
        for name in "${names[@]}"; do
            if [[ -f "${dir}/${name}" ]]; then
                printf "%s" "${dir}/${name}"
                return 0
            fi
        done
    done
    return 1
}

runQemuSmokeBoot() {
    local qemuBin="$1"
    local qemuMachine="$2"
    local qemuCpu="$3"
    local memoryMb="$4"
    local diskImg="$5"
    local kernelImg="$6"
    local bootargsExtra="$7"

    local timeoutSec="${ROOTCRAFT_QEMU_SMOKE_TIMEOUT:-5}"
    local tempSmokeImg=""

    local -a smokeCmd=(
        "${qemuBin}"
        -M "${qemuMachine}"
        -cpu "${qemuCpu}"
        -smp 1
        -m "${memoryMb}"
        -nographic
        -monitor none
        -serial stdio
    )

    if [[ -n "${kernelImg}" ]]; then
        smokeCmd+=(-kernel "${kernelImg}")
        [[ -n "${bootargsExtra}" ]] && smokeCmd+=(-append "${bootargsExtra}")
    fi

    if [[ -n "${diskImg}" ]]; then
        smokeCmd+=(-drive "file=${diskImg},if=virtio,format=raw")
    else
        tempSmokeImg=$(mktemp "${absBuildDir}/.smokeDisk_XXXXXX.img")
        truncate -s 16M "${tempSmokeImg}"
        smokeCmd+=(-drive "file=${tempSmokeImg},if=virtio,format=raw")
    fi

    taskLogInfo "Running headless QEMU smoke-boot check (${timeoutSec}s timeout)..."
    local smokeLog
    smokeLog=$(mktemp)

    set +e
    timeout "${timeoutSec}" "${smokeCmd[@]}" </dev/null >"${smokeLog}" 2>&1
    local rc=$?
    set -e

    [[ -n "${tempSmokeImg}" ]] && rm -f "${tempSmokeImg}"

    if [[ "${rc}" -eq 0 || "${rc}" -eq 124 ]]; then
        taskLogOk "QEMU headless smoke-boot verified (${qemuBin} -M ${qemuMachine}, exit=${rc})."
        rm -f "${smokeLog}"
        return 0
    else
        taskLogError "QEMU smoke-boot failed with exit code ${rc}:"
        cat "${smokeLog}" >&2
        rm -f "${smokeLog}"
        return 1
    fi
}

main() {
    initTaskWorkspace

    local qemuBin qemuMachine qemuCpu smpCores memoryMb
    local sshFwdPort httpsFwdPort extraArgs imageName dtb bootargsExtra sshPort

    qemuBin=$(jsonGet "qemu.binary" "qemu-system-aarch64")
    qemuMachine=$(jsonGet "target.qemuMachine" "virt")
    qemuCpu=$(jsonGet "qemu.cpu" "cortex-a53")
    smpCores=$(jsonGet "qemu.smpCores" "2")
    memoryMb=$(jsonGet "qemu.memoryMb" "1024")
    sshFwdPort=$(jsonGet "qemu.sshForwardPort" "2222")
    httpsFwdPort=$(jsonGet "qemu.httpsForwardPort" "8443")
    extraArgs=$(jsonGet "qemu.extraArgs" "-nographic")
    imageName=$(jsonGet "target.imageName" "rootcraft.img")
    dtb=$(jsonGet "target.dtb" "")
    bootargsExtra=$(jsonGet "kernel.bootargsExtra" "")
    sshPort=$(jsonGet "network.sshPort" "22")

    taskLogStep "Task 07: Preparing QEMU Emulation Instance"

    local diskImg=""
    if [[ -f "${absBuildDir}/${imageName}" ]]; then
        diskImg="${absBuildDir}/${imageName}"
    elif [[ -f "${absBuildDir}/brOut/images/disk.img" ]]; then
        diskImg="${absBuildDir}/brOut/images/disk.img"
    elif [[ -f "${absBuildDir}/brOut/images/rootfs.ext4" ]]; then
        diskImg="${absBuildDir}/brOut/images/rootfs.ext4"
    fi

    local kernelImg=""
    kernelImg=$(findKernelImage || true)

    local -a qemuCmd=(
        "${qemuBin}"
        -M "${qemuMachine}"
        -cpu "${qemuCpu}"
        -smp "${smpCores}"
        -m "${memoryMb}"
        -netdev "user,id=net0,hostfwd=tcp::${sshFwdPort}-:${sshPort},hostfwd=tcp::${httpsFwdPort}-:443"
        -device "virtio-net-device,netdev=net0"
    )

    if [[ -n "${kernelImg}" ]]; then
        qemuCmd+=(-kernel "${kernelImg}")
        [[ -n "${bootargsExtra}" ]] && qemuCmd+=(-append "${bootargsExtra}")
    fi

    if [[ -n "${dtb}" && -f "${absBuildDir}/${dtb}" ]]; then
        qemuCmd+=(-dtb "${absBuildDir}/${dtb}")
    elif [[ -n "${dtb}" && -f "${absBuildDir}/brOut/images/${dtb}" ]]; then
        qemuCmd+=(-dtb "${absBuildDir}/brOut/images/${dtb}")
    fi

    if [[ -n "${diskImg}" ]]; then
        qemuCmd+=(-drive "file=${diskImg},if=virtio,format=raw")
    fi

    if [[ -n "${extraArgs}" ]]; then
        local -a extraArr=()
        read -r -a extraArr <<< "${extraArgs}"
        qemuCmd+=("${extraArr[@]}")
    fi

    local launchScript="${absBuildDir}/launchQemu.sh"
    {
        printf "#!/usr/bin/env bash\n"
        printf "# Auto-generated by RootCraft Task 07\n"
        printf "exec"
        printf " %q" "${qemuCmd[@]}"
        printf "\n"
    } > "${launchScript}"
    chmod +x "${launchScript}"
    taskLogOk "Generated QEMU launch script: ${launchScript}"

    if ! command -v "${qemuBin}" >/dev/null 2>&1; then
        taskLogWarn "'${qemuBin}' is not installed on host. Install QEMU or run './scripts/checkEnv.sh'."
        exit 0
    fi

    if [[ "${smokeTest}" -eq 1 ]]; then
        runQemuSmokeBoot "${qemuBin}" "${qemuMachine}" "${qemuCpu}" "${memoryMb}" "${diskImg}" "${kernelImg}" "${bootargsExtra}"
        exit $?
    fi

    if [[ -z "${diskImg}" && -z "${kernelImg}" ]]; then
        taskLogWarn "No compiled kernel or disk image found in ${absBuildDir}."
        taskLogInfo "Run Task 06 (Build Image) first, then re-run Task 07 (or execute ${launchScript})."
        exit 0
    fi

    taskLogInfo "Forwarding Host :${sshFwdPort} -> Guest :${sshPort} (SSH) | Host :${httpsFwdPort} -> Guest :443 (HTTPS)"
    taskLogInfo "Executing: ${qemuCmd[*]}"
    exec "${qemuCmd[@]}"
}

main "$@"
