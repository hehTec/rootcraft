#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 00: Fetch & Cache Buildroot + Linux Kernel Sources
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/../.." && pwd)}"

# shellcheck source=taskCommon.sh
source "${scriptDir}/taskCommon.sh"

dryRun=0
case "${1:-}" in
    --dry-run|--verify-only)
        dryRun=1
        ;;
esac

resolveKernelTarballUrl() {
    local baseUrl="$1"
    local version="$2"

    baseUrl="${baseUrl%/}"

    if [[ "${baseUrl}" =~ \.(tar\.xz|tar\.gz|tgz|tar\.bz2)$ ]]; then
        printf "%s" "${baseUrl}"
        return 0
    fi

    if [[ "${baseUrl}" == "https://kernel.org" || "${baseUrl}" == "http://kernel.org" || "${baseUrl}" == "https://kernel.org" ]]; then
        baseUrl="https://kernel.org"
    fi

    if [[ -z "${version}" ]]; then
        taskLogError "kernel.branchOrTag (version) is required when kernel.sourceUrl is a base mirror URL."
        return 1
    fi

    local majorVer="${version%%.*}"
    printf "%s/v%s.x/linux-%s.tar.xz" "${baseUrl}" "${majorVer}" "${version}"
}

downloadFileWithTool() {
    local url="$1"
    local destFile="$2"
    local tmpPart="${destFile}.part"

    rm -f "${tmpPart}"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 15 -o "${tmpPart}" "${url}"
    elif command -v wget >/dev/null 2>&1; then
        wget -q --show-progress -O "${tmpPart}" "${url}"
    else
        taskLogError "Neither 'curl' nor 'wget' is installed on host."
        return 1
    fi
    mv -f "${tmpPart}" "${destFile}"
}

fetchBuildrootSource() {
    local brVersion="$1"
    local brDestDir="$2"

    local gitlabRepo="https://gitlab.com/buildroot.org/buildroot.git"
    local githubRepo="https://github.com/buildroot/buildroot.git"

    taskLogInfo "Buildroot Git Repo:   $gitlabRepo (tag/branch: $brVersion)"
    taskLogInfo "Buildroot Target Dir: $brDestDir"

    if [[ "$dryRun" -eq 1 ]]; then
        taskLogOk "Dry-run verified Buildroot Git resolution ($gitlabRepo @ $brVersion)"
        return 0
    fi

    if [[ -d "$brDestDir/.git" && -f "$brDestDir/Makefile" ]]; then
        taskLogInfo "Buildroot Git tree already present at $brDestDir"
        return 0
    fi

    if [[ -f "$brDestDir/Makefile" ]]; then
        taskLogInfo "Buildroot tree already extracted at $brDestDir"
        return 0
    fi

    if ! command -v git >/dev/null 2>&1; then
        taskLogError "'git' is not installed on host."
        return 1
    fi

    mkdir -p "$(dirname "$brDestDir")"
    taskLogInfo "Cloning shallow Buildroot repository (--depth 1 --branch $brVersion)..."
    if ! git clone --depth 1 --branch "$brVersion" "$gitlabRepo" "$brDestDir"; then
        taskLogWarn "Primary GitLab clone failed; trying GitHub mirror ($githubRepo)..."
        git clone --depth 1 --branch "$brVersion" "$githubRepo" "$brDestDir"
    fi
    taskLogOk "Cloned Buildroot ($brVersion) into $brDestDir"
}

fetchTarballSource() {
    local sourceUrl="$1"
    local branchOrTag="$2"
    local linuxDestDir="$3"

    local resolvedUrl
    resolvedUrl=$(resolveKernelTarballUrl "${sourceUrl}" "${branchOrTag}")
    local archiveName
    archiveName=$(basename "${resolvedUrl}")

    local cacheDir="${rootCraftDir}/.cache/sources"
    mkdir -p "${cacheDir}"
    local cachedArchive="${cacheDir}/${archiveName}"

    taskLogInfo "Resolved Tarball URL: ${resolvedUrl}"
    taskLogInfo "Local Source Cache:   ${cachedArchive}"

    if [[ "${dryRun}" -eq 1 ]]; then
        taskLogOk "Dry-run verified tarball source resolution for ${archiveName}"
        return 0
    fi

    if [[ ! -f "${cachedArchive}" ]]; then
        taskLogInfo "Downloading ${archiveName}..."
        downloadFileWithTool "${resolvedUrl}" "${cachedArchive}"
        taskLogOk "Downloaded and cached ${archiveName}"
    else
        taskLogInfo "Using cached archive: ${cachedArchive}"
    fi

    if [[ -f "${linuxDestDir}/Makefile" ]]; then
        taskLogInfo "Linux source tree already extracted at ${linuxDestDir}"
        return 0
    fi

    mkdir -p "${linuxDestDir}"
    taskLogInfo "Extracting ${archiveName} -> ${linuxDestDir} ..."
    tar -xf "${cachedArchive}" --strip-components=1 -C "${linuxDestDir}"
    taskLogOk "Extracted Linux kernel sources into ${linuxDestDir}"
}

fetchGitSource() {
    local sourceUrl="$1"
    local branchOrTag="$2"
    local linuxDestDir="$3"

    if [[ -z "${sourceUrl}" ]]; then
        taskLogError "kernel.sourceUrl must not be empty when fetching via Git."
        return 1
    fi

    local gitUrl="${sourceUrl%/}"
    if [[ "${gitUrl}" == "https://kernel.org" || "${gitUrl}" == "http://kernel.org" || "${gitUrl}" == "https://kernel.org" ]]; then
        gitUrl="https://kernel.org"
    fi

    if [[ -n "${branchOrTag}" ]]; then
        taskLogInfo "Resolved Git Repo:    ${gitUrl} (branch/tag: ${branchOrTag})"
    else
        taskLogInfo "Resolved Git Repo:    ${gitUrl} (default remote branch)"
    fi

    if [[ "${dryRun}" -eq 1 ]]; then
        taskLogOk "Dry-run verified Git source resolution (${gitUrl})"
        return 0
    fi

    if ! command -v git >/dev/null 2>&1; then
        taskLogError "'git' is not installed on host."
        return 1
    fi

    if [[ -d "${linuxDestDir}/.git" ]]; then
        taskLogInfo "Updating existing Git checkout at ${linuxDestDir}..."
        if [[ -n "${branchOrTag}" ]]; then
            git -C "${linuxDestDir}" fetch --depth 1 origin "${branchOrTag}"
        else
            git -C "${linuxDestDir}" fetch --depth 1 origin
        fi
        git -C "${linuxDestDir}" checkout FETCH_HEAD
        taskLogOk "Updated Git kernel checkout (${branchOrTag:-default branch})"
    else
        mkdir -p "$(dirname "${linuxDestDir}")"
        if [[ -n "${branchOrTag}" ]]; then
            taskLogInfo "Cloning shallow Linux repository (--depth 1 --branch ${branchOrTag})..."
            git clone --depth 1 --branch "${branchOrTag}" "${gitUrl}" "${linuxDestDir}"
        else
            taskLogInfo "Cloning shallow Linux repository (--depth 1, default branch)..."
            git clone --depth 1 "${gitUrl}" "${linuxDestDir}"
        fi
        taskLogOk "Cloned Linux kernel repository into ${linuxDestDir}"
    fi
}

fetchLocalSource() {
    local localPathRaw="$1"
    local linuxDestDir="$2"

    if [[ -z "${localPathRaw}" ]]; then
        taskLogError "kernel.sourceType is 'local', but kernel.localPath is empty."
        return 1
    fi

    local resolvedLocal
    resolvedLocal=$(resolveProjectPath "${localPathRaw}")

    if [[ ! -f "${resolvedLocal}/Makefile" ]]; then
        taskLogError "Local kernel path does not contain a valid Makefile: ${resolvedLocal}"
        return 1
    fi

    taskLogInfo "Verified local kernel tree: ${resolvedLocal}"

    if [[ "${dryRun}" -eq 1 ]]; then
        taskLogOk "Dry-run verified local kernel tree at ${resolvedLocal}"
        return 0
    fi

    if [[ ! -e "${linuxDestDir}" ]]; then
        ln -s "${resolvedLocal}" "${linuxDestDir}"
        taskLogOk "Linked ${linuxDestDir} -> ${resolvedLocal}"
    else
        taskLogInfo "Target kernel path already exists: ${linuxDestDir}"
    fi
}

main() {
    initTaskWorkspace

    local sourceType sourceUrl branchOrTag localPath brVersion
    sourceType=$(jsonGet "kernel.sourceType" "tarball")
    sourceUrl=$(jsonGet "kernel.sourceUrl" "https://kernel.org")
    branchOrTag=$(jsonGet "kernel.branchOrTag" "")
    localPath=$(jsonGet "kernel.localPath" "")
    brVersion="${ROOTCRAFT_BUILDROOT_VERSION:-$(jsonGet "target.buildrootVersion" "2026.11")}"

    if [[ "${sourceType}" != "local" && ( "${sourceUrl}" =~ \.git/?$ || "${sourceUrl}" == git@* || "${sourceUrl}" == ssh://* ) ]]; then
        sourceType="git"
    fi

    local linuxDestDir="${absBuildDir}/linux"
    local brDestDir="${absBuildDir}/buildroot"

    taskLogStep "Task 00: Fetching & Verifying Buildroot (${brVersion}) & Kernel Sources (${sourceType})"

    if [[ "${ROOTCRAFT_SKIP_BUILDROOT:-0}" != "1" ]]; then
        fetchBuildrootSource "${brVersion}" "${brDestDir}"
    fi

    case "${sourceType}" in
        tarball) fetchTarballSource "${sourceUrl}" "${branchOrTag}" "${linuxDestDir}" ;;
        git)     fetchGitSource "${sourceUrl}" "${branchOrTag}" "${linuxDestDir}" ;;
        local)   fetchLocalSource "${localPath}" "${linuxDestDir}" ;;
        *)
            taskLogError "Unsupported kernel.sourceType: '${sourceType}'"
            exit 1
            ;;
    esac
}

main "$@"
