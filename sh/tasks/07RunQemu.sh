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

resolveDtbPath() {
    local dtb="$1"
    [[ -z "${dtb}" ]] && return 1

    local baseDtb
    baseDtb=$(basename "${dtb}")
    local candidates=(
        "${absBuildDir}/${dtb}"
        "${absBuildDir}/${baseDtb}"
        "${absBuildDir}/brOut/images/${dtb}"
        "${absBuildDir}/brOut/images/${baseDtb}"
        "${absBuildDir}/linux/arch/arm64/boot/dts/${dtb}"
        "${absBuildDir}/linux/arch/arm/boot/dts/${dtb}"
    )

    local candidate
    for candidate in "${candidates[@]}"; do
        if [[ -f "${candidate}" ]]; then
            printf "%s" "${candidate}"
            return 0
        fi
    done
    return 1
}

prepareQemuDtb() {
    local machine="$1"
    local srcDtb="$2"
    [[ -z "${srcDtb}" ]] && return 0

    # On Raspberry Pi 3B+ DTBs, serial@7e201000 has a child 'bluetooth' node with no status property,
    # causing Linux serdev (serial0) to claim ttyAMA0 RX in QEMU. Strip only the 'bluetooth' node cleanly.
    if [[ "${machine}" == raspi* ]] && command -v python3 >/dev/null 2>&1; then
        local qemuDtb="${absBuildDir}/qemu-$(basename "${srcDtb}")"
        cp -f "${srcDtb}" "${qemuDtb}"
        python3 -c '
import struct, sys

p = sys.argv[1]
buf = bytearray(open(p, "rb").read())
magic, totalsize, off_struct, off_strings, off_mem_rsvmap, version, last_comp, boot_cpu, size_strings, size_struct = struct.unpack(">10I", buf[:40])
if magic != 0xd00dfeed:
    sys.exit(0)

out = bytearray()
pos = off_struct
end_struct = off_struct + size_struct
skip_depth = 0

while pos < end_struct:
    token, = struct.unpack(">I", buf[pos:pos+4])
    if token == 1:  # FDT_BEGIN_NODE
        nend = buf.find(b"\x00", pos + 4)
        name = buf[pos+4:nend].decode("ascii", "ignore")
        aligned = (nend + 1 + 3) & ~3
        if skip_depth > 0:
            skip_depth += 1
        elif name == "bluetooth" or name.startswith("bluetooth@"):
            skip_depth = 1
        else:
            out += buf[pos:aligned]
        pos = aligned
    elif token == 2:  # FDT_END_NODE
        if skip_depth > 0:
            skip_depth -= 1
        else:
            out += buf[pos:pos+4]
        pos += 4
    elif token == 3:  # FDT_PROP
        plen, nameoff = struct.unpack(">II", buf[pos+4:pos+12])
        aligned = (pos + 12 + plen + 3) & ~3
        if skip_depth == 0:
            out += buf[pos:aligned]
        pos = aligned
    elif token == 4:  # FDT_NOP
        if skip_depth == 0:
            out += buf[pos:pos+4]
        pos += 4
    elif token == 9:  # FDT_END
        out += buf[pos:pos+4]
        pos += 4
        break
    else:
        break

delta = len(out) - size_struct
new_buf = bytearray(buf[:off_struct]) + out + bytearray(buf[end_struct:])
if off_strings > off_struct:
    off_strings += delta
if off_mem_rsvmap > off_struct:
    off_mem_rsvmap += delta
struct.pack_into(">I", new_buf, 4, len(new_buf))
struct.pack_into(">I", new_buf, 12, off_strings)
struct.pack_into(">I", new_buf, 16, off_mem_rsvmap)
struct.pack_into(">I", new_buf, 36, len(out))
open(p, "wb").write(new_buf)
' "${qemuDtb}"
        printf "%s" "${qemuDtb}"
        return 0
    fi

    printf "%s" "${srcDtb}"
}

defaultNetDeviceForMachine() {
    local machine="$1"
    case "${machine}" in
        raspi*) printf "usb-net,netdev=net0" ;;
        q35|pc*) printf "e1000,netdev=net0" ;;
        *) printf "virtio-net-device,netdev=net0" ;;
    esac
}

defaultDriveInterfaceForMachine() {
    local machine="$1"
    case "${machine}" in
        raspi*) printf "sd" ;;
        *) printf "virtio" ;;
    esac
}

preparePowerOfTwoSdImage() {
    local srcImg="$1"
    local sizeBytes
    sizeBytes=$(stat -c%s "${srcImg}")

    # QEMU SD controller requires a power-of-2 size; pad to at least 256 MiB for /data testing
    local minTarget=$((256 * 1024 * 1024))
    local targetBytes=1048576
    while [[ "${targetBytes}" -lt "${sizeBytes}" || "${targetBytes}" -lt "${minTarget}" ]]; do
        targetBytes=$((targetBytes * 2))
    done

    if [[ "${sizeBytes}" -eq "${targetBytes}" ]]; then
        printf "%s" "${srcImg}"
        return 0
    fi

    local testImg="${absBuildDir}/qemu-sd-test.img"
    if [[ ! -f "${testImg}" || "${srcImg}" -nt "${testImg}" ]]; then
        cp -f "${srcImg}" "${testImg}"
        if command -v qemu-img >/dev/null 2>&1; then
            qemu-img resize -f raw "${testImg}" "${targetBytes}" >/dev/null
        else
            truncate -s "${targetBytes}" "${testImg}"
        fi
    fi

    printf "%s" "${testImg}"
}

launchInDesktopTerminal() {
    local scriptPath="$1"
    local title="RootCraft QEMU Serial Console"

    if command -v x-terminal-emulator >/dev/null 2>&1; then
        x-terminal-emulator -T "${title}" -e "${scriptPath}" &
        return 0
    elif command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal --title="${title}" -- "${scriptPath}" &
        return 0
    elif command -v xfce4-terminal >/dev/null 2>&1; then
        xfce4-terminal --title="${title}" -e "${scriptPath}" &
        return 0
    elif command -v konsole >/dev/null 2>&1; then
        konsole -p tabtitle="${title}" -e "${scriptPath}" &
        return 0
    elif command -v mate-terminal >/dev/null 2>&1; then
        mate-terminal --title="${title}" -e "${scriptPath}" &
        return 0
    elif command -v lxterminal >/dev/null 2>&1; then
        lxterminal -t "${title}" -e "${scriptPath}" &
        return 0
    elif command -v xterm >/dev/null 2>&1; then
        xterm -T "${title}" -e "${scriptPath}" &
        return 0
    fi

    return 1
}

runQemuSmokeBoot() {
    local qemuBin="$1"
    local qemuMachine="$2"
    local qemuCpu="$3"
    local memoryMb="$4"
    local diskImg="$5"
    local kernelImg="$6"
    local dtbPath="$7"
    local bootargsExtra="$8"

    local timeoutSec="${ROOTCRAFT_QEMU_SMOKE_TIMEOUT:-5}"
    local tempSmokeImg=""
    local driveIf
    driveIf=$(defaultDriveInterfaceForMachine "${qemuMachine}")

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

    if [[ -n "${dtbPath}" ]]; then
        smokeCmd+=(-dtb "${dtbPath}")
    fi

    if [[ -n "${diskImg}" ]]; then
        local effectiveSmokeDisk="${diskImg}"
        [[ "${driveIf}" == "sd" ]] && effectiveSmokeDisk=$(preparePowerOfTwoSdImage "${diskImg}")
        smokeCmd+=(-drive "file=${effectiveSmokeDisk},if=${driveIf},format=raw")
    elif [[ "${driveIf}" == "virtio" ]]; then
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

    local dtbPath=""
    dtbPath=$(resolveDtbPath "${dtb}" || true)
    if [[ -n "${dtbPath}" ]]; then
        dtbPath=$(prepareQemuDtb "${qemuMachine}" "${dtbPath}")
    fi

    local -a qemuCmd=(
        "${qemuBin}"
        -M "${qemuMachine}"
        -cpu "${qemuCpu}"
        -smp "${smpCores}"
        -m "${memoryMb}"
    )

    # Allow user to override network devices via Extra QEMU Args (-netdev / -device / -nic)
    if [[ "${extraArgs}" != *"-netdev"* && "${extraArgs}" != *"-nic"* && "${extraArgs}" != *"netdev=net0"* ]]; then
        local netDevArg
        netDevArg=$(defaultNetDeviceForMachine "${qemuMachine}")
        qemuCmd+=(
            -netdev "user,id=net0,hostfwd=tcp::${sshFwdPort}-:${sshPort},hostfwd=tcp::${httpsFwdPort}-:443"
            -device "${netDevArg}"
        )
    fi

    if [[ -n "${kernelImg}" ]]; then
        qemuCmd+=(-kernel "${kernelImg}")
        [[ -n "${bootargsExtra}" ]] && qemuCmd+=(-append "${bootargsExtra}")
    fi

    if [[ -n "${dtbPath}" ]]; then
        qemuCmd+=(-dtb "${dtbPath}")
    fi

    if [[ -n "${diskImg}" && "${extraArgs}" != *"-drive"* && "${extraArgs}" != *"-sd"* ]]; then
        local driveIf effectiveDisk
        driveIf=$(defaultDriveInterfaceForMachine "${qemuMachine}")
        effectiveDisk="${diskImg}"
        if [[ "${driveIf}" == "sd" ]]; then
            effectiveDisk=$(preparePowerOfTwoSdImage "${diskImg}")
            [[ "${effectiveDisk}" != "${diskImg}" ]] && taskLogInfo "Padded QEMU SD test copy to power-of-2 size: ${effectiveDisk}"
        fi
        qemuCmd+=(-drive "file=${effectiveDisk},if=${driveIf},format=raw")
    fi

    if [[ -n "${extraArgs}" ]]; then
        local -a extraArr=()
        read -r -a extraArr <<< "${extraArgs}"
        qemuCmd+=("${extraArr[@]}")
        # Route stdio directly to the serial console without QEMU monitor multiplexing
        if [[ "${extraArgs}" == *"-nographic"* && "${extraArgs}" != *"-monitor"* && "${extraArgs}" != *"-serial"* ]]; then
            qemuCmd+=(-monitor none -serial stdio)
        fi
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
        runQemuSmokeBoot "${qemuBin}" "${qemuMachine}" "${qemuCpu}" "${memoryMb}" "${diskImg}" "${kernelImg}" "${dtbPath}" "${bootargsExtra}"
        exit $?
    fi

    if [[ -z "${diskImg}" && -z "${kernelImg}" ]]; then
        taskLogWarn "No compiled kernel or disk image found in ${absBuildDir}."
        taskLogInfo "Run Task 06 (Build Image) first, then re-run Task 07 (or execute ${launchScript})."
        exit 0
    fi

    taskLogInfo "Forwarding Host :${sshFwdPort} -> Guest :${sshPort} (SSH) | Host :${httpsFwdPort} -> Guest :443 (HTTPS)"

    # If invoked from non-interactive GUI with -nographic, open an interactive desktop terminal window
    if [[ ! -t 0 && "${extraArgs}" == *"-nographic"* && ( -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ) ]]; then
        if launchInDesktopTerminal "${launchScript}"; then
            taskLogOk "Opened interactive QEMU serial console in desktop terminal window."
            exit 0
        fi
        taskLogWarn "No desktop terminal emulator found; falling back to non-interactive serial output."
    fi

    stty sane </dev/tty >/dev/tty 2>/dev/null || true
    taskLogInfo "Executing: ${qemuCmd[*]}"
    exec "${qemuCmd[@]}"
}

main "$@"
