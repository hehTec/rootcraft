#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 05: Generate Eclipse CDT4 + CMake Cross-Compilation Project
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/../.." && pwd)}"

# shellcheck source=taskCommon.sh
source "${scriptDir}/taskCommon.sh"

mapCmakeProcessor() {
    case "$1" in
        aarch64) printf "aarch64" ;;
        armv7)   printf "arm" ;;
        x86_64)  printf "x86_64" ;;
        riscv64) printf "riscv64" ;;
        *)       printf "%s" "$1" ;;
    esac
}

mapCppStandardDigits() {
    case "$1" in
        c++17|C++17) printf "17" ;;
        c++20|C++20) printf "20" ;;
        c++23|C++23) printf "23" ;;
        *)           printf "20" ;;
    esac
}

resetStaleCmakeCache() {
    local buildOutDir="$1"
    local expectedSrcDir="$2"
    local expectedGenerator="$3"
    local expectedToolchain="$4"

    local cacheFile="${buildOutDir}/CMakeCache.txt"
    [[ ! -f "${cacheFile}" ]] && return 0

    local cachedSrc cachedGen cachedTc reason=""
    cachedSrc=$(grep -m1 '^CMAKE_HOME_DIRECTORY:INTERNAL=' "${cacheFile}" | cut -d= -f2- || true)
    cachedGen=$(grep -m1 '^CMAKE_GENERATOR:INTERNAL=' "${cacheFile}" | cut -d= -f2- || true)
    cachedTc=$(grep -m1 '^CMAKE_TOOLCHAIN_FILE:FILEPATH=' "${cacheFile}" | cut -d= -f2- || true)

    if [[ -n "${cachedSrc}" && "${cachedSrc}" != "${expectedSrcDir}" ]]; then
        reason="source directory changed (${cachedSrc} -> ${expectedSrcDir})"
    elif [[ -n "${cachedGen}" && "${cachedGen}" != "${expectedGenerator}" ]]; then
        reason="CMake generator changed (${cachedGen} -> ${expectedGenerator})"
    elif [[ "${cachedTc}" != "${expectedToolchain}" ]]; then
        reason="toolchain file changed (${cachedTc:-none} -> ${expectedToolchain:-none})"
    fi

    if [[ -n "${reason}" ]]; then
        taskLogWarn "Resetting stale CMake build cache (${reason})..."
        rm -rf "${buildOutDir}"
        mkdir -p "${buildOutDir}"
    fi
}

main() {
    initTaskWorkspace

    local arch hostname workspaceDirRaw projectName cppStandard generator toolchainPrefix
    arch=$(jsonGet "target.arch" "aarch64")
    hostname=$(jsonGet "target.hostname" "rootcraft-target")
    workspaceDirRaw=$(jsonGet "ide.workspaceDir" "build/eclipse-${arch}")
    projectName=$(jsonGet "ide.projectName" "rootcraft-${arch}-app")
    cppStandard=$(jsonGet "ide.cppStandard" "c++20")
    generator=$(jsonGet "ide.generator" "Eclipse CDT4 - Ninja")
    toolchainPrefix=$(jsonGet "ide.toolchainPrefix" "")

    local absIdeDir
    absIdeDir=$(resolveProjectPath "${workspaceDirRaw}")
    local srcDir="${absIdeDir}/src"
    local buildOutDir="${absIdeDir}/cmakeBuild"
    mkdir -p "${srcDir}" "${buildOutDir}"

    taskLogStep "Task 05: Generating Eclipse CDT4 C++ Cross-Project (${projectName})"
    taskLogInfo "Workspace Dir:    ${absIdeDir}"
    taskLogInfo "C++ Standard:     ${cppStandard}"
    taskLogInfo "CMake Generator:  ${generator}"
    taskLogInfo "Toolchain Prefix: ${toolchainPrefix:-<native host>}"

    local cxxDigits
    cxxDigits=$(mapCppStandardDigits "${cppStandard}")

    if [[ ! -f "${srcDir}/main.cpp" ]]; then
        cat > "${srcDir}/main.cpp" <<EOF
// =============================================================================
// ${projectName} — RootCraft Target Application Entry Point
// =============================================================================

#include <iostream>
#include <string>

int main(int argc, char* argv[]) {
    const std::string targetHost = "${hostname}";
    const std::string targetArch = "${arch}";
    std::cout << "[RootCraft] Starting " << "${projectName}"
              << " on " << targetHost << " (" << targetArch << ")\\n";
    for (int i = 1; i < argc; ++i) {
        std::cout << "  arg[" << i << "]: " << argv[i] << "\\n";
    }
    return 0;
}
EOF
        taskLogOk "Scaffolded starter source: ${srcDir}/main.cpp"
    else
        taskLogInfo "Preserving existing source file: ${srcDir}/main.cpp"
    fi

    cat > "${absIdeDir}/CMakeLists.txt" <<EOF
cmake_minimum_required(VERSION 3.16)
project(${projectName} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD ${cxxDigits})
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_executable(${projectName}
    src/main.cpp
)

target_compile_options(${projectName} PRIVATE -Wall -Wextra -Wpedantic)
install(TARGETS ${projectName} RUNTIME DESTINATION usr/bin)
EOF
    taskLogOk "Generated ${absIdeDir}/CMakeLists.txt"

    local cmakeProc
    cmakeProc=$(mapCmakeProcessor "${arch}")
    local toolchainFile="${absIdeDir}/toolchain.cmake"
    local activeToolchainFile=""

    if [[ -n "${toolchainPrefix}" ]]; then
        cat > "${toolchainFile}" <<EOF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR ${cmakeProc})
set(CMAKE_C_COMPILER ${toolchainPrefix}gcc)
set(CMAKE_CXX_COMPILER ${toolchainPrefix}g++)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
EOF
        taskLogOk "Generated cross-toolchain file: ${toolchainFile}"
    else
        rm -f "${toolchainFile}"
    fi

    if ! command -v cmake >/dev/null 2>&1; then
        taskLogWarn "'cmake' is not installed on host. Install 'cmake' (and 'ninja-build') to generate Eclipse project files."
        exit 0
    fi

    local -a cmakeArgs=(
        -S "${absIdeDir}"
        -B "${buildOutDir}"
        -G "${generator}"
        "-DCMAKE_ECLIPSE_VERSION=4.29"
        "-DCMAKE_BUILD_TYPE=Debug"
    )

    if [[ -n "${toolchainPrefix}" ]]; then
        if command -v "${toolchainPrefix}g++" >/dev/null 2>&1; then
            activeToolchainFile="${toolchainFile}"
            cmakeArgs+=("-DCMAKE_TOOLCHAIN_FILE=${toolchainFile}")
        else
            taskLogWarn "Cross-compiler '${toolchainPrefix}g++' not found in PATH; configuring CMake without cross-toolchain."
        fi
    fi

    resetStaleCmakeCache "${buildOutDir}" "${absIdeDir}" "${generator}" "${activeToolchainFile}"

    if ! cmake "${cmakeArgs[@]}"; then
        taskLogWarn "CMake configure failed; recreating clean build directory and retrying..."
        rm -rf "${buildOutDir}"
        mkdir -p "${buildOutDir}"
        cmake "${cmakeArgs[@]}"
    fi

    taskLogOk "Eclipse CDT4 project generated in ${buildOutDir}"
}

main "$@"
