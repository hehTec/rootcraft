#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 06: Build Target C++ Application, Kernel & RootFS Image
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

resolveCrossCompilePrefix() {
    local arch="$1"
    local configuredPrefix="$2"

    if [[ -n "${configuredPrefix}" ]] && command -v "${configuredPrefix}gcc" >/dev/null 2>&1; then
        printf "%s" "${configuredPrefix}"
        return 0
    fi

    local candidates=()
    case "${arch}" in
        aarch64) candidates=("aarch64-linux-gnu-" "aarch64-none-linux-gnu-") ;;
        armv7)   candidates=("arm-linux-gnueabihf-" "arm-linux-gnueabi-") ;;
        riscv64) candidates=("riscv64-linux-gnu-" "riscv64-unknown-linux-gnu-") ;;
        x86_64)  candidates=("") ;;
    esac

    local prefix
    for prefix in "${candidates[@]}"; do
        if [[ -z "${prefix}" ]] || command -v "${prefix}gcc" >/dev/null 2>&1; then
            printf "%s" "${prefix}"
            return 0
        fi
    done

    return 1
}

extractConsoleTtyFromBootargs() {
    local bootargs="$1"
    local token ttySpec
    for token in ${bootargs}; do
        if [[ "${token}" == console=* ]]; then
            ttySpec="${token#console=}"
            ttySpec="${ttySpec%%,*}"
            if [[ -n "${ttySpec}" ]]; then
                printf "%s" "${ttySpec}"
                return 0
            fi
        fi
    done
    return 1
}

applyBoardSourceGuardrails() {
    local qemuMachine="$1"
    local linuxSrcDir="$2"

    if [[ "${qemuMachine}" == raspi* && -f "${linuxSrcDir}/drivers/mmc/host/bcm2835.c" ]]; then
        if grep -q "host->use_dma = true;" "${linuxSrcDir}/drivers/mmc/host/bcm2835.c"; then
            sed -i 's/host->use_dma = true;/host->use_dma = false;/g' "${linuxSrcDir}/drivers/mmc/host/bcm2835.c"
            taskLogInfo "Applied PIO-safe SD guardrail in ${linuxSrcDir}/drivers/mmc/host/bcm2835.c"
        fi
    fi
}

main() {
    unset BR2_EXTERNAL
    initTaskWorkspace

    local arch defconfig dtb qemuMachine imageName buildJobs workspaceDirRaw projectName sourceType localPath toolchainPrefix bootargsExtra
    arch=$(jsonGet "target.arch" "aarch64")
    defconfig=$(jsonGet "target.defconfig" "qemu_aarch64_virt_defconfig")
    dtb=$(jsonGet "target.dtb" "")
    qemuMachine=$(jsonGet "target.qemuMachine" "virt")
    imageName=$(jsonGet "target.imageName" "rootcraft-${arch}.img")
    buildJobs=$(jsonGet "target.buildJobs" "1")
    workspaceDirRaw=$(jsonGet "ide.workspaceDir" "build/eclipse-${arch}")
    projectName=$(jsonGet "ide.projectName" "rootcraft-${arch}-app")
    sourceType=$(jsonGet "kernel.sourceType" "tarball")
    localPath=$(jsonGet "kernel.localPath" "")
    toolchainPrefix=$(jsonGet "ide.toolchainPrefix" "")
    bootargsExtra=$(jsonGet "kernel.bootargsExtra" "")

    taskLogStep "Task 06: Executing Full Build Pipeline (Jobs: -j${buildJobs})"

    if [[ "${sourceType}" == "local" && -n "${localPath}" ]]; then
        bash "${scriptDir}/00FetchSources.sh"
    elif [[ "${ROOTCRAFT_AUTO_FETCH:-0}" == "1" ]]; then
        bash "${scriptDir}/00FetchSources.sh"
    fi

    bash "${scriptDir}/01ApplyImage.sh"
    bash "${scriptDir}/02GenSsl.sh"
    bash "${scriptDir}/03ApplyWifiSsh.sh"
    bash "${scriptDir}/04ApplyServices.sh"
    bash "${scriptDir}/05GenIde.sh"

    local absIdeDir cmakeBuildDir
    absIdeDir=$(resolveProjectPath "${workspaceDirRaw}")
    cmakeBuildDir="${absIdeDir}/cmakeBuild"

    if command -v cmake >/dev/null 2>&1 && [[ -f "${cmakeBuildDir}/build.ninja" || -f "${cmakeBuildDir}/Makefile" ]]; then
        taskLogStep "Compiling C++ Application (${projectName}) with -j${buildJobs}"
        cmake --build "${cmakeBuildDir}" --parallel "${buildJobs}"
        if [[ -f "${cmakeBuildDir}/${projectName}" ]]; then
            mkdir -p "${absOverlayDir}/usr/bin"
            install -m 0755 "${cmakeBuildDir}/${projectName}" "${absOverlayDir}/usr/bin/${projectName}"
            taskLogOk "Installed compiled binary -> ${absOverlayDir}/usr/bin/${projectName}"
        fi
    fi

    local buildrootDir="${absBuildDir}/buildroot"
    local linuxDir="${absBuildDir}/linux"
    if [[ -n "${localPath}" ]]; then
        local resolvedLocal
        resolvedLocal=$(resolveProjectPath "${localPath}")
        [[ -d "${resolvedLocal}" ]] && linuxDir="${resolvedLocal}"
    fi

    applyBoardSourceGuardrails "${qemuMachine}" "${linuxDir}"
    local outputImagePath="${absBuildDir}/${imageName}"
    local rootfsSize="${ROOTCRAFT_ROOTFS_SIZE:-64M}"
    if [[ -f "${buildrootDir}/Makefile" && ( ! -f "${linuxDir}/Makefile" || -d "${linuxDir}/kernel" ) ]]; then
        local brOutDir="${absBuildDir}/brOut"
        mkdir -p "${brOutDir}"
        taskLogStep "Building Compact Buildroot Image (${defconfig}, rootfs=${rootfsSize}) with -j${buildJobs}"

        make -C "${buildrootDir}" O="${brOutDir}" "${defconfig}"
        local consoleTty=""
        consoleTty=$(extractConsoleTtyFromBootargs "${bootargsExtra}" || true)

        local hasKernelDefconfig=0
        if grep -Eq '^BR2_LINUX_KERNEL_(DEFCONFIG|USE_ARCH_DEFAULT_CONFIG)=' "${brOutDir}/.config"; then
            hasKernelDefconfig=1
        fi

        local brOverrideFrag="${absConfigOutDir}/rootcraftBuildrootOverrides.fragment"
        {
            printf "# Auto-generated by RootCraft Task 06\n"
            printf "# BR2_ROOTFS_DEVICE_CREATION_STATIC is not set\n"
            printf "BR2_ROOTFS_DEVICE_CREATION_DYNAMIC_DEVTMPFS=y\n"
            printf "BR2_ROOTFS_OVERLAY=\"%s\"\n" "${absOverlayDir}"
            printf "BR2_TARGET_ROOTFS_EXT2_SIZE=\"%s\"\n" "${rootfsSize}"
            printf "BR2_TARGET_ROOTFS_EXT2_4=y\n"
            if [[ -n "${consoleTty}" ]]; then
                printf "BR2_TARGET_GENERIC_GETTY=y\n"
                printf "BR2_TARGET_GENERIC_GETTY_PORT=\"%s\"\n" "${consoleTty}"
            fi
            if [[ -f "${linuxDir}/Makefile" ]]; then
                printf "BR2_LINUX_KERNEL=y\n"
                if [[ "${hasKernelDefconfig}" -eq 0 ]]; then
                    printf "BR2_LINUX_KERNEL_USE_ARCH_DEFAULT_CONFIG=y\n"
                fi
                printf "BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=\"%s\"\n" "${absConfigOutDir}/rootcraftKernel.fragment"
            fi
        } > "${brOverrideFrag}"

        if [[ -f "${linuxDir}/Makefile" ]]; then
            printf "LINUX_OVERRIDE_SRCDIR = %s\n" "${linuxDir}" > "${brOutDir}/local.mk"
        else
            rm -f "${brOutDir}/local.mk"
        fi

        local fragFile
        for fragFile in \
            "${absConfigOutDir}/rootcraftBuildroot.fragment" \
            "${absConfigOutDir}/rootcraftNetwork.fragment" \
            "${absConfigOutDir}/rootcraftServices.fragment" \
            "${brOverrideFrag}"; do
            if [[ -f "${fragFile}" ]]; then
                cat "${fragFile}" >> "${brOutDir}/.config"
            fi
        done

        make -C "${buildrootDir}" O="${brOutDir}" olddefconfig

        # Automatically re-apply kernel config & rebuild Image if rootcraftKernel.fragment or bcm2835.c changed
        local linuxBuildObj
        for linuxBuildObj in "${brOutDir}/build"/linux-*; do
            if [[ -d "${linuxBuildObj}" && -f "${absConfigOutDir}/rootcraftKernel.fragment" ]]; then
                if [[ ! -f "${linuxBuildObj}/.stamp_built" \
                   || "${absConfigOutDir}/rootcraftKernel.fragment" -nt "${linuxBuildObj}/.stamp_built" \
                   || ( -f "${linuxDir}/drivers/mmc/host/bcm2835.c" && "${linuxDir}/drivers/mmc/host/bcm2835.c" -nt "${linuxBuildObj}/.stamp_built" ) ]]; then
                    taskLogInfo "Kernel config or source updated; scheduling kernel reconfigure & rebuild..."
                    rm -f "${linuxBuildObj}/.stamp_rsynced" "${linuxBuildObj}/.stamp_configured" "${linuxBuildObj}/.stamp_built" "${linuxBuildObj}/.stamp_images_installed"
                fi
            fi
        done

        # Automatically rebuild Dropbear if SSH/root-login fragment changed so compile-time root auth matches
        local dropbearBuildObj
        for dropbearBuildObj in "${brOutDir}/build"/dropbear-*; do
            if [[ -d "${dropbearBuildObj}" && -f "${absConfigOutDir}/rootcraftNetwork.fragment" ]]; then
                if [[ ! -f "${dropbearBuildObj}/.stamp_built" \
                   || "${absConfigOutDir}/rootcraftNetwork.fragment" -nt "${dropbearBuildObj}/.stamp_built" ]]; then
                    taskLogInfo "Network/SSH config updated; scheduling Dropbear reconfigure & rebuild..."
                    rm -f "${dropbearBuildObj}/.stamp_configured" "${dropbearBuildObj}/.stamp_built" "${dropbearBuildObj}/.stamp_target_installed"
                fi
            fi
        done

        make -C "${buildrootDir}" O="${brOutDir}" -j"${buildJobs}"

        if [[ -f "${brOutDir}/images/sdcard.img" ]]; then
            cp -f "${brOutDir}/images/sdcard.img" "${outputImagePath}"
            taskLogOk "Built compact SD card image: ${outputImagePath}"
        elif [[ -f "${brOutDir}/images/disk.img" ]]; then
            cp -f "${brOutDir}/images/disk.img" "${outputImagePath}"
            taskLogOk "Built disk image: ${outputImagePath}"
        elif [[ -f "${brOutDir}/images/rootfs.ext4" ]]; then
            cp -f "${brOutDir}/images/rootfs.ext4" "${outputImagePath}"
            taskLogOk "Built rootfs image: ${outputImagePath}"
        fi

        if [[ -f "${brOutDir}/images/Image" ]]; then
            cp -f "${brOutDir}/images/Image" "${absBuildDir}/Image"
            taskLogOk "Staged kernel Image -> ${absBuildDir}/Image"
        fi
        if [[ -n "${dtb}" && -f "${brOutDir}/images/$(basename "${dtb}")" ]]; then
            cp -f "${brOutDir}/images/$(basename "${dtb}")" "${absBuildDir}/$(basename "${dtb}")"
            taskLogOk "Staged Device Tree -> ${absBuildDir}/$(basename "${dtb}")"
        fi
    elif [[ -f "${linuxDir}/Makefile" ]]; then
        local kArch crossCompile
        kArch=$(mapKernelArch "${arch}")

        if ! crossCompile=$(resolveCrossCompilePrefix "${arch}" "${toolchainPrefix}"); then
            taskLogError "No cross-compiler found for '${arch}'. Install it first (e.g., sudo apt-get install -y gcc-aarch64-linux-gnu)."
            exit 1
        fi

        taskLogStep "Building Linux Kernel (${kArch}, CROSS_COMPILE=${crossCompile}) with -j${buildJobs}"

        local kernelDefconfig="defconfig"
        if [[ "${kArch}" == "arm64" && "${defconfig}" == *raspberrypi3* && -f "${linuxDir}/arch/arm64/configs/bcmrpi3_defconfig" ]]; then
            kernelDefconfig="bcmrpi3_defconfig"
        elif [[ "${kArch}" == "arm64" && "${defconfig}" == *raspberrypi4* && -f "${linuxDir}/arch/arm64/configs/bcm2711_defconfig" ]]; then
            kernelDefconfig="bcm2711_defconfig"
        fi

        if [[ ! -f "${linuxDir}/.config" ]]; then
            taskLogInfo "Applying kernel defconfig: ${kernelDefconfig}"
            make -C "${linuxDir}" ARCH="${kArch}" CROSS_COMPILE="${crossCompile}" "${kernelDefconfig}"
        fi

        if [[ -x "${linuxDir}/scripts/kconfig/merge_config.sh" && -f "${absConfigOutDir}/rootcraftKernel.fragment" ]]; then
            ARCH="${kArch}" CROSS_COMPILE="${crossCompile}" "${linuxDir}/scripts/kconfig/merge_config.sh" \
                -m -O "${linuxDir}" "${linuxDir}/.config" "${absConfigOutDir}/rootcraftKernel.fragment"
        fi

        if [[ -d "${linuxDir}/scripts/kconfig" ]]; then
            make -C "${linuxDir}" ARCH="${kArch}" CROSS_COMPILE="${crossCompile}" olddefconfig
        fi

        local buildTargets=("Image")
        if [[ -n "${dtb}" ]]; then
            buildTargets+=("${dtb}")
        fi
        if [[ ! -d "${linuxDir}/kernel" ]]; then
            buildTargets=("all")
        fi

        make -C "${linuxDir}" ARCH="${kArch}" CROSS_COMPILE="${crossCompile}" -j"${buildJobs}" "${buildTargets[@]}"

        if [[ -f "${linuxDir}/arch/${kArch}/boot/Image" ]]; then
            cp -f "${linuxDir}/arch/${kArch}/boot/Image" "${absBuildDir}/Image"
            taskLogOk "Staged kernel Image -> ${absBuildDir}/Image"
        fi
        if [[ -n "${dtb}" && -f "${linuxDir}/arch/${kArch}/boot/dts/${dtb}" ]]; then
            cp -f "${linuxDir}/arch/${kArch}/boot/dts/${dtb}" "${absBuildDir}/$(basename "${dtb}")"
            taskLogOk "Staged Device Tree -> ${absBuildDir}/$(basename "${dtb}")"
        fi

        local overlayArchive="${absBuildDir}/${imageName%.img}-overlay.tar.gz"
        tar -czf "${overlayArchive}" -C "${absOverlayDir}" .
        taskLogOk "Kernel compilation completed in ${linuxDir}"
    else
        local overlayArchive="${absBuildDir}/${imageName%.img}-overlay.tar.gz"
        tar -czf "${overlayArchive}" -C "${absOverlayDir}" .
        taskLogWarn "No Buildroot (${buildrootDir}) or Linux (${linuxDir}) source tree present yet."
        taskLogOk "Packaged complete rootfs overlay archive: ${overlayArchive}"
        taskLogInfo "Run 'ROOTCRAFT_AUTO_FETCH=1 ./sh/tasks/06BuildImage.sh' to download & build kernel sources automatically."
    fi
}

main "$@"
