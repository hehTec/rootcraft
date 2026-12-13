#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 1 View: Target & Image (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

applyTargetArchDefaultsShell() {
    local arch="$1"
    case "${arch}" in
        aarch64)
            jsonSetString "target.arch" "aarch64"
            jsonSetString "target.defconfig" "qemu_aarch64_virt_defconfig"
            jsonSetString "target.dtb" ""
            jsonSetString "target.qemuMachine" "virt"
            jsonSetString "target.hostname" "rootcraft-arm64"
            jsonSetString "target.buildDir" "build/aarch64"
            jsonSetString "target.imageName" "rootcraft-aarch64.img"
            ;;
        armv7)
            jsonSetString "target.arch" "armv7"
            jsonSetString "target.defconfig" "qemu_arm_vexpress_defconfig"
            jsonSetString "target.dtb" "vexpress-v2p-ca9.dtb"
            jsonSetString "target.qemuMachine" "vexpress-a9"
            jsonSetString "target.hostname" "rootcraft-armv7"
            jsonSetString "target.buildDir" "build/armv7"
            jsonSetString "target.imageName" "rootcraft-armv7.img"
            ;;
        x86_64)
            jsonSetString "target.arch" "x86_64"
            jsonSetString "target.defconfig" "qemu_x86_64_defconfig"
            jsonSetString "target.dtb" ""
            jsonSetString "target.qemuMachine" "q35"
            jsonSetString "target.hostname" "rootcraft-x86"
            jsonSetString "target.buildDir" "build/x86_64"
            jsonSetString "target.imageName" "rootcraft-x86_64.img"
            ;;
        riscv64)
            jsonSetString "target.arch" "riscv64"
            jsonSetString "target.defconfig" "qemu_riscv64_virt_defconfig"
            jsonSetString "target.dtb" ""
            jsonSetString "target.qemuMachine" "virt"
            jsonSetString "target.hostname" "rootcraft-riscv64"
            jsonSetString "target.buildDir" "build/riscv64"
            jsonSetString "target.imageName" "rootcraft-riscv64.img"
            ;;
        *)
            return 1
            ;;
    esac
}

promptTargetArchSelector() {
    local currentArch="$1"
    local title="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "${title}" \
            --menu "Current: ${currentArch}" 15 62 5 \
            "aarch64" "64-bit ARM (ARMv8 / Cortex-A)" \
            "armv7"   "32-bit ARM (ARMv7 / Cortex-A9)" \
            "x86_64"  "64-bit x86 / AMD64" \
            "riscv64" "64-bit RISC-V (RV64GC)" \
            3>&1 1>&2 2>&3)
        local rc=$?
        set -e
        if [[ "${rc}" -eq 0 && -n "${chosen}" ]]; then
            printf "%s" "${chosen}"
            return 0
        fi
        return 1
    else
        initAnsiColors
        printf "\n${cCyan}=== %s (current: %s) ===${cReset}\n" "${title}" "${currentArch}" >&2
        printf "  ${cYellow}[1]${cReset} aarch64\n" >&2
        printf "  ${cYellow}[2]${cReset} armv7\n" >&2
        printf "  ${cYellow}[3]${cReset} x86_64\n" >&2
        printf "  ${cYellow}[4]${cReset} riscv64\n" >&2
        printf "${cBold}Select architecture [1-4] or Enter to keep:${cReset} " >&2
        local pick=""
        read -r pick
        case "${pick}" in
            1|aarch64) printf "aarch64"; return 0 ;;
            2|armv7)   printf "armv7"; return 0 ;;
            3|x86_64)  printf "x86_64"; return 0 ;;
            4|riscv64) printf "riscv64"; return 0 ;;
            *) return 1 ;;
        esac
    fi
}

promptTextField() {
    local title="$1"
    local promptLabel="$2"
    local currentVal="$3"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local inputVal=""
        set +e
        inputVal=$("${tuiEngine}" --title "${title}" \
            --inputbox "${promptLabel}" 10 68 "${currentVal}" \
            3>&1 1>&2 2>&3)
        local rc=$?
        set -e
        if [[ "${rc}" -eq 0 ]]; then
            printf "%s" "${inputVal}"
            return 0
        fi
        return 1
    else
        initAnsiColors
        printf "\n${cCyan}%s${cReset} [${cGreen}%s${cReset}]\n" "${promptLabel}" "${currentVal}" >&2
        printf "${cBold}New value (Enter to keep, '-' to clear):${cReset} " >&2
        local reply=""
        read -r reply
        if [[ -z "${reply}" ]]; then
            return 1
        elif [[ "${reply}" == "-" ]]; then
            printf ""
            return 0
        else
            printf "%s" "${reply}"
            return 0
        fi
    fi
}

renderTargetTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secBoard secOutput
        local lblArch lblDefconfig lblDtb lblQemuMachine
        local lblHostname lblBuildDir lblImageName lblBuildJobs

        tabTitle=$(i18nGet "tab.target" "Target & Image")
        secBoard=$(i18nGet "section.board" "Board & Architecture")
        secOutput=$(i18nGet "section.output" "Image Identity & Host Guardrails")

        lblArch=$(i18nGet "field.arch" "Target Architecture")
        lblDefconfig=$(i18nGet "field.defconfig" "Buildroot Defconfig")
        lblDtb=$(i18nGet "field.dtb" "Device Tree Blob (.dtb)")
        lblQemuMachine=$(i18nGet "field.qemu_machine" "QEMU Machine Profile")
        lblHostname=$(i18nGet "field.hostname" "System Hostname (.local)")
        lblBuildDir=$(i18nGet "field.build_dir" "Build / Workspace Folder")
        lblImageName=$(i18nGet "field.image_name" "Output Image Name")
        lblBuildJobs=$(i18nGet "field.build_jobs" "Parallel Make Jobs (-j)")

        local valArch valDefconfig valDtb valQemuMachine
        local valHostname valBuildDir valImageName valBuildJobs

        valArch=$(jsonGet "target.arch" "aarch64")
        valDefconfig=$(jsonGet "target.defconfig" "")
        valDtb=$(jsonGet "target.dtb" "")
        valQemuMachine=$(jsonGet "target.qemuMachine" "")
        valHostname=$(jsonGet "target.hostname" "")
        valBuildDir=$(jsonGet "target.buildDir" "build/aarch64")
        valImageName=$(jsonGet "target.imageName" "")
        valBuildJobs=$(jsonGet "target.buildJobs" "1")

        local choice=""

        if [[ -n "${tuiEngine}" ]]; then
            local termLines termCols boxHeight boxWidth listHeight
            termLines=$(tput lines 2>/dev/null || echo 24)
            termCols=$(tput cols 2>/dev/null || echo 80)

            boxHeight=$(( termLines - 1 ))
            [[ "${boxHeight}" -gt 24 ]] && boxHeight=24
            [[ "${boxHeight}" -lt 20 ]] && boxHeight=20

            boxWidth=$(( termCols - 4 ))
            [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
            [[ "${boxWidth}" -lt 62 ]] && boxWidth=62

            listHeight=$(( boxHeight - 8 ))
            [[ "${listHeight}" -lt 11 ]] && listHeight=11


            set +e
            choice=$("${tuiEngine}" --title "${tabTitle}" \
                --menu "${secBoard} / ${secOutput}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "1" "${lblArch}: [${valArch}]" \
                "A" "Apply Arch Defaults (${valArch})" \
                "2" "${lblDefconfig}: [${valDefconfig}]" \
                "3" "${lblDtb}: [${valDtb:-<none>}]" \
                "4" "${lblQemuMachine}: [${valQemuMachine}]" \
                "5" "${lblHostname}: [${valHostname}]" \
                "6" "${lblBuildDir}: [${valBuildDir}]" \
                "7" "${lblImageName}: [${valImageName}]" \
                "8" "${lblBuildJobs}: [${valBuildJobs}]" \
                "B" "< Back to Main Menu" \
                3>&1 1>&2 2>&3)
            local rc=$?
            set -e
            [[ "${rc}" -ne 0 ]] && choice="B"
        else
            initAnsiColors
            printf "\n${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "${cCyan}|${cReset} ${cBold}%-66s${cReset} ${cCyan}|${cReset}\n" "${tabTitle}" >&2
            printf "${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "  ${cDim}-- %s --${cReset}\n" "${secBoard}" >&2
            printf "  ${cYellow}[1]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblArch}" "${valArch}" >&2
            printf "  ${cBlue}[A]${cReset} Apply Arch Defaults (%s)\n" "${valArch}" >&2
            printf "  ${cYellow}[2]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblDefconfig}" "${valDefconfig}" >&2
            printf "  ${cYellow}[3]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblDtb}" "${valDtb:-<none>}" >&2
            printf "  ${cYellow}[4]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblQemuMachine}" "${valQemuMachine}" >&2
            printf "  ${cDim}-- %s --${cReset}\n" "${secOutput}" >&2
            printf "  ${cYellow}[5]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblHostname}" "${valHostname}" >&2
            printf "  ${cYellow}[6]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblBuildDir}" "${valBuildDir}" >&2
            printf "  ${cYellow}[7]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblImageName}" "${valImageName}" >&2
            printf "  ${cYellow}[8]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblBuildJobs}" "${valBuildJobs}" >&2
            printf "  ${cDim}------------------------------------------------------------------${cReset}\n" >&2
            printf "  ${cYellow}[B]${cReset} Back to Main Menu\n" >&2
            printf "${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "${cBold}Select field to edit:${cReset} " >&2
            read -r choice
            choice="${choice^^}"
        fi

        local newVal=""
        case "${choice^^}" in
            "1")
                if newVal=$(promptTargetArchSelector "${valArch}" "${lblArch}"); then
                    jsonSetString "target.arch" "${newVal}"
                fi
                ;;
            "A")
                if applyTargetArchDefaultsShell "${valArch}"; then
                    renderMessageModal "${tabTitle}" "Applied architecture defaults for '${valArch}'."
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "${lblDefconfig}" "${valDefconfig}"); then
                    jsonSetString "target.defconfig" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptTextField "${tabTitle}" "${lblDtb}" "${valDtb}"); then
                    jsonSetString "target.dtb" "${newVal}"
                fi
                ;;
            "4")
                if newVal=$(promptTextField "${tabTitle}" "${lblQemuMachine}" "${valQemuMachine}"); then
                    jsonSetString "target.qemuMachine" "${newVal}"
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "${lblHostname}" "${valHostname}"); then
                    jsonSetString "target.hostname" "${newVal}"
                fi
                ;;
            "6")
                if newVal=$(promptTextField "${tabTitle}" "${lblBuildDir}" "${valBuildDir}"); then
                    if [[ -n "${newVal}" ]]; then
                        jsonSetString "target.buildDir" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "${lblBuildDir} cannot be empty."
                    fi
                fi
                ;;
            "7")
                if newVal=$(promptTextField "${tabTitle}" "${lblImageName}" "${valImageName}"); then
                    jsonSetString "target.imageName" "${newVal}"
                fi
                ;;
            "8")
                if newVal=$(promptTextField "${tabTitle}" "${lblBuildJobs}" "${valBuildJobs}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]]; then
                        jsonSetRaw "target.buildJobs" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "${lblBuildJobs} must be an integer >= 1."
                    fi
                fi
                ;;
            "B"|"Q"|"")
                return 0
                ;;
            *)
                renderMessageModal "Invalid Option" "Unknown choice: '${choice}'"
                ;;
        esac
    done
}
