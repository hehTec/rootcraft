#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Shared Task Worker Helper Library
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"
# shellcheck source=../model/jsonIo.sh
source "${rootCraftDir}/sh/model/jsonIo.sh"

taskLogInfo() {
    printf "${cCyan}[INFO]${cReset} %s\n" "$1"
}

taskLogStep() {
    printf "\n${cBlue}==>${cReset} ${cBold}%s${cReset}\n" "$1"
}

taskLogOk() {
    printf "${cGreen}[OK]${cReset}   %s\n" "$1"
}

taskLogWarn() {
    printf "${cYellow}[WARN]${cReset} %s\n" "$1"
}

taskLogError() {
    printf "${cRed}[ERR]${cReset}  %s\n" "$1" >&2
}

resolveProjectPath() {
    local rawPath="$1"
    if [[ "${rawPath}" == /* ]]; then
        printf "%s" "${rawPath}"
    else
        printf "%s/%s" "${rootCraftDir}" "${rawPath#./}"
    fi
}

initTaskWorkspace() {
    ensureActiveConfig || return 1
    validateActiveConfig || return 1

    local relBuildDir
    relBuildDir=$(jsonGet "target.buildDir" "build/aarch64")
    absBuildDir=$(resolveProjectPath "${relBuildDir}")
    absOverlayDir="${absBuildDir}/rootfsOverlay"
    absConfigOutDir="${absBuildDir}/generated"

    mkdir -p "${absBuildDir}" "${absOverlayDir}" "${absConfigOutDir}"
    export absBuildDir absOverlayDir absConfigOutDir
}
