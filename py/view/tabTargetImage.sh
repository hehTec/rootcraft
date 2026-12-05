#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 1 View: Target & Image (Shell ASCII/TUI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

promptFieldEdit() {
    local fieldLabel="$1"
    local currentVal="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local newVal=""
        set +e
        newVal=$("${tuiEngine}" --title "RootCraft — Edit ${fieldLabel}" \
            --inputbox "Enter value for ${fieldLabel}:" \
            10 68 "${currentVal}" \
            3>&1 1>&2 2>&3)
        local status=$?
        set -e
        [[ "${status}" -eq 0 ]] && printf "%s" "${newVal}" || return 1
    else
        printf "  %s [%s]: " "${fieldLabel}" "${currentVal}" >&2
        local reply=""
        read -r reply
        if [[ -z "${reply}" ]]; then
            printf "%s" "${currentVal}"
        else
            printf "%s" "${reply}"
        fi
    fi
}

promptChoiceSelect() {
    local fieldLabel="$1"
    local currentVal="$2"
    shift 2
    local -a options=("$@")
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local -a menuItems=()
        local opt
        for opt in "${options[@]}"; do
            local marker=""
            [[ "${opt}" == "${currentVal}" ]] && marker="(current)"
            menuItems+=("${opt}" "${marker}")
        done

        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "RootCraft — Select ${fieldLabel}" \
            --menu "Choose ${fieldLabel}:" \
            15 64 6 \
            "${menuItems[@]}" \
            3>&1 1>&2 2>&3)
        local status=$?
        set -e
        [[ "${status}" -eq 0 ]] && printf "%s" "${chosen}" || return 1
    else
        printf "  %s options (%s) [%s]: " "${fieldLabel}" "${options[*]}" "${currentVal}" >&2
        local reply=""
        read -r reply
        [[ -z "${reply}" ]] && printf "%s" "${currentVal}" || printf "%s" "${reply}"
    fi
}

renderTabTargetImageView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local arch boardName cpuModel crossPrefix endianness
        local buildSystem brVersion defconfig rootfsFormat rootfsSize overlayDir outputDir

        arch=$(jsonGet "target.arch" "aarch64")
        boardName=$(jsonGet "target.boardName" "")
        cpuModel=$(jsonGet "target.cpuModel" "")
        crossPrefix=$(jsonGet "target.crossCompilePrefix" "")
        endianness=$(jsonGet "target.endianness" "little")

        buildSystem=$(jsonGet "image.buildSystem" "buildroot")
        brVersion=$(jsonGet "image.buildrootVersion" "")
        defconfig=$(jsonGet "image.defconfig" "")
        rootfsFormat=$(jsonGet "image.rootfsFormat" "ext4")
        rootfsSize=$(jsonGet "image.rootfsSizeMb" "256")
        overlayDir=$(jsonGet "image.overlayDir" "")
        outputDir=$(jsonGet "image.outputDir" "")

        local choice=""
        if [[ -n "${tuiEngine}" ]]; then
            set +e
            choice=$("${tuiEngine}" --title "RootCraft — Tab 1: Target & Image" \
                --menu "Select a field to edit (auto-saved to presets/customActive.json):" \
                22 78 13 \
                "1"  "target.arch               : ${arch}" \
                "2"  "target.boardName          : ${boardName}" \
                "3"  "target.cpuModel           : ${cpuModel}" \
                "4"  "target.crossCompilePrefix : ${crossPrefix}" \
                "5"  "target.endianness         : ${endianness}" \
                "6"  "image.buildSystem         : ${buildSystem}" \
                "7"  "image.buildrootVersion    : ${brVersion}" \
                "8"  "image.defconfig           : ${defconfig}" \
                "9"  "image.rootfsFormat        : ${rootfsFormat}" \
                "10" "image.rootfsSizeMb        : ${rootfsSize}" \
                "11" "image.overlayDir          : ${overlayDir}" \
                "12" "image.outputDir           : ${outputDir}" \
                "B"  "Back to Main Menu" \
                3>&1 1>&2 2>&3)
            local exitCode=$?
            set -e
            [[ "${exitCode}" -ne 0 ]] && break
        else
            printf "\n+--- Tab 1: Target & Image (customActive.json) ---+\n" >&2
            printf "  [1]  target.arch               : %s\n" "${arch}" >&2
            printf "  [2]  target.boardName          : %s\n" "${boardName}" >&2
            printf "  [3]  target.cpuModel           : %s\n" "${cpuModel}" >&2
            printf "  [4]  target.crossCompilePrefix : %s\n" "${crossPrefix}" >&2
            printf "  [5]  target.endianness         : %s\n" "${endianness}" >&2
            printf "  [6]  image.buildSystem         : %s\n" "${buildSystem}" >&2
            printf "  [7]  image.buildrootVersion    : %s\n" "${brVersion}" >&2
            printf "  [8]  image.defconfig           : %s\n" "${defconfig}" >&2
            printf "  [9]  image.rootfsFormat        : %s\n" "${rootfsFormat}" >&2
            printf "  [10] image.rootfsSizeMb        : %s\n" "${rootfsSize}" >&2
            printf "  [11] image.overlayDir          : %s\n" "${overlayDir}" >&2
            printf "  [12] image.outputDir           : %s\n" "${outputDir}" >&2
            printf "  [B]  Back to Main Menu\n" >&2
            printf "Select field: " >&2
            read -r choice
        fi

        local val=""
        case "${choice^^}" in
            "1")
                if val=$(promptChoiceSelect "target.arch" "${arch}" "aarch64" "armv7" "x86_64" "riscv64"); then
                    jsonSetString "target.arch" "${val}"
                fi
                ;;
            "2")
                if val=$(promptFieldEdit "target.boardName" "${boardName}"); then
                    jsonSetString "target.boardName" "${val}"
                fi
                ;;
            "3")
                if val=$(promptFieldEdit "target.cpuModel" "${cpuModel}"); then
                    jsonSetString "target.cpuModel" "${val}"
                fi
                ;;
            "4")
                if val=$(promptFieldEdit "target.crossCompilePrefix" "${crossPrefix}"); then
                    jsonSetString "target.crossCompilePrefix" "${val}"
                fi
                ;;
            "5")
                if val=$(promptChoiceSelect "target.endianness" "${endianness}" "little" "big"); then
                    jsonSetString "target.endianness" "${val}"
                fi
                ;;
            "6")
                if val=$(promptChoiceSelect "image.buildSystem" "${buildSystem}" "buildroot" "customKernelOnly" "externalRootfs"); then
                    jsonSetString "image.buildSystem" "${val}"
                fi
                ;;
            "7")
                if val=$(promptFieldEdit "image.buildrootVersion" "${brVersion}"); then
                    jsonSetString "image.buildrootVersion" "${val}"
                fi
                ;;
            "8")
                if val=$(promptFieldEdit "image.defconfig" "${defconfig}"); then
                    jsonSetString "image.defconfig" "${val}"
                fi
                ;;
            "9")
                if val=$(promptChoiceSelect "image.rootfsFormat" "${rootfsFormat}" "ext4" "cpio" "cpio.gz" "squashfs" "initramfs"); then
                    jsonSetString "image.rootfsFormat" "${val}"
                fi
                ;;
            "10")
                if val=$(promptFieldEdit "image.rootfsSizeMb" "${rootfsSize}"); then
                    if [[ "${val}" =~ ^[0-9]+$ ]] && [[ "${val}" -ge 16 ]]; then
                        jsonSetRaw "image.rootfsSizeMb" "${val}"
                    else
                        renderMessageModal "Validation Error" "image.rootfsSizeMb must be an integer >= 16."
                    fi
                fi
                ;;
            "11")
                if val=$(promptFieldEdit "image.overlayDir" "${overlayDir}"); then
                    jsonSetString "image.overlayDir" "${val}"
                fi
                ;;
            "12")
                if val=$(promptFieldEdit "image.outputDir" "${outputDir}"); then
                    jsonSetString "image.outputDir" "${val}"
                fi
                ;;
            "B"|"")
                break
                ;;
        esac
    done
}
