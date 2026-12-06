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

main() {
    initTaskWorkspace

    local arch defconfig imageName buildJobs workspaceDirRaw projectName sourceType localPath
    arch=$(jsonGet "target.arch" "aarch64")
    defconfig=$(jsonGet "target.defconfig" "qemu_aarch64_virt_defconfig")
    imageName=$(jsonGet "target.imageName" "rootcraft-${arch}.img")
    buildJobs=$(jsonGet "target.buildJobs" "1")
    workspaceDirRaw=$(jsonGet "ide.workspaceDir" "build/eclipse-${arch}")
    projectName=$(jsonGet "ide.projectName" "rootcraft-${arch}-app")
    sourceType=$(jsonGet "kernel.sourceType" "tarball")
    localPath=$(jsonGet "kernel.localPath" "")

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

    local outputImagePath="${absBuildDir}/${imageName}"

    if [[ -f "${buildrootDir}/Makefile" ]]; then
        local brOutDir="${absBuildDir}/brOut"
        mkdir -p "${brOutDir}"
        taskLogStep "Building Buildroot Image (${defconfig}) with -j${buildJobs}"
        make -C "${buildrootDir}" O="${brOutDir}" "${defconfig}"
        cat "${absConfigOutDir}/rootcraftBuildroot.fragment" \
            "${absConfigOutDir}/rootcraftServices.fragment" >> "${brOutDir}/.config"
        make -C "${buildrootDir}" O="${brOutDir}" olddefconfig
        make -C "${buildrootDir}" O="${brOutDir}" -j"${buildJobs}"

        if [[ -f "${brOutDir}/images/disk.img" ]]; then
            cp -f "${brOutDir}/images/disk.img" "${outputImagePath}"
            taskLogOk "Built disk image: ${outputImagePath}"
        elif [[ -f "${brOutDir}/images/rootfs.ext4" ]]; then
            cp -f "${brOutDir}/images/rootfs.ext4" "${outputImagePath}"
            taskLogOk "Built rootfs image: ${outputImagePath}"
        fi
    elif [[ -f "${linuxDir}/Makefile" ]]; then
        local kArch
        kArch=$(mapKernelArch "${arch}")
        taskLogStep "Building Linux Kernel (${kArch}) with -j${buildJobs}"
        if [[ ! -f "${linuxDir}/.config" ]]; then
            make -C "${linuxDir}" ARCH="${kArch}" defconfig
        fi
        if [[ -x "${linuxDir}/scripts/kconfig/merge_config.sh" ]]; then
            ARCH="${kArch}" "${linuxDir}/scripts/kconfig/merge_config.sh" -m -O "${linuxDir}" \
                "${linuxDir}/.config" "${absConfigOutDir}/rootcraftKernel.fragment"
        fi
        make -C "${linuxDir}" ARCH="${kArch}" -j"${buildJobs}"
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
