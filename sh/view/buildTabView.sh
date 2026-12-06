#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 7 View: Build & QEMU (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

PIPELINE_ACTION_DEFS=(
    "01ApplyImage:btn.apply_image"
    "01bMenuconfig:btn.launch_menuconfig"
    "02GenSsl:btn.gen_ssl"
    "03ApplyWifiSsh:btn.apply_wifi_ssh"
    "04ApplyServices:btn.apply_services"
    "05GenIde:btn.gen_ide"
    "06BuildImage:btn.build_image"
    "07RunQemu:btn.run_qemu"
)

executePipelineStepShell() {
    local stepId="$1"
    local stepLabel="$2"
    local taskScript="${rootCraftDir}/sh/tasks/${stepId}.sh"

    if ! validateActiveConfig; then
        renderMessageModal "Validation Error" "Fix configuration validation errors before running '${stepLabel}'."
        return 1
    fi

    if [[ -f "${taskScript}" ]]; then
        clear
        initAnsiColors
        printf "${cCyan}=== Running %s (%s) ===${cReset}\n\n" "${stepLabel}" "sh/tasks/${stepId}.sh"
        bash "${taskScript}"
        local rc=$?
        printf "\n${cGreen}Task exited with status %d. Press [ENTER] to return to RootCraft...${cReset}" "${rc}"
        read -r _
    else
        renderMessageModal "${stepLabel}" "Worker script 'sh/tasks/${stepId}.sh' is scheduled for Step 5.\nActive config in presets/customActive.json is validated and ready."
    fi
}

renderPipelineActionsMenu() {
    local tabTitle="$1"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local secActions
        secActions=$(i18nGet "section.actions" "Build & QEMU Execution")

        local choice=""
        if [[ -n "${tuiEngine}" ]]; then
            local -a menuArgs=()
            local idx=1
            local entry stepId i18nKey label
            for entry in "${PIPELINE_ACTION_DEFS[@]}"; do
                stepId="${entry%%:*}"
                i18nKey="${entry#*:}"
                label=$(i18nGet "${i18nKey}" "${stepId}")
                menuArgs+=("${idx}" "${label}")
                idx=$((idx + 1))
            done
            menuArgs+=("B" "< Back to ${tabTitle}")

            set +e
            choice=$("${tuiEngine}" --title "${secActions}" \
                --menu "Select build or QEMU pipeline action:" 20 74 10 \
                "${menuArgs[@]}" \
                3>&1 1>&2 2>&3)
            local rc=$?
            set -e
            [[ "${rc}" -ne 0 ]] && choice="B"
        else
            initAnsiColors
            printf "\n${cCyan}=== %s ===${cReset}\n" "${secActions}" >&2
            local idx=1
            local entry stepId i18nKey label
            for entry in "${PIPELINE_ACTION_DEFS[@]}"; do
                stepId="${entry%%:*}"
                i18nKey="${entry#*:}"
                label=$(i18nGet "${i18nKey}" "${stepId}")
                printf "  ${cYellow}[%d]${cReset} %s\n" "${idx}" "${label}" >&2
                idx=$((idx + 1))
            done
            printf "  ${cYellow}[B]${cReset} Back to %s\n" "${tabTitle}" >&2
            printf "${cBold}Select action [1-%d] or [B]:${cReset} " "${#PIPELINE_ACTION_DEFS[@]}" >&2
            read -r choice
        fi

        case "${choice^^}" in
            "B"|"Q"|"")
                return 0
                ;;
            *)
                if [[ "${choice}" =~ ^[0-9]+$ ]] && [[ "${choice}" -ge 1 && "${choice}" -le "${#PIPELINE_ACTION_DEFS[@]}" ]]; then
                    local entry="${PIPELINE_ACTION_DEFS[$((choice - 1))]}"
                    local stepId="${entry%%:*}"
                    local i18nKey="${entry#*:}"
                    local label
                    label=$(i18nGet "${i18nKey}" "${stepId}")
                    executePipelineStepShell "${stepId}" "${label}"
                else
                    renderMessageModal "Invalid Option" "Unknown choice: '${choice}'"
                fi
                ;;
        esac
    done
}

renderBuildTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secActions
        tabTitle=$(i18nGet "tab.build" "Build & QEMU")
        secActions=$(i18nGet "section.actions" "Build & QEMU Execution")

        local valBinary valCpu valSmp valMem valSshFwd valHttpsFwd valExtra
        valBinary=$(jsonGet "qemu.binary" "qemu-system-aarch64")
        valCpu=$(jsonGet "qemu.cpu" "cortex-a53")
        valSmp=$(jsonGet "qemu.smpCores" "2")
        valMem=$(jsonGet "qemu.memoryMb" "1024")
        valSshFwd=$(jsonGet "qemu.sshForwardPort" "2222")
        valHttpsFwd=$(jsonGet "qemu.httpsForwardPort" "8443")
        valExtra=$(jsonGet "qemu.extraArgs" "-nographic")

        local choice=""

        if [[ -n "${tuiEngine}" ]]; then
            local termLines termCols boxHeight boxWidth listHeight
            termLines=$(tput lines 2>/dev/null || echo 24)
            termCols=$(tput cols 2>/dev/null || echo 80)

            boxHeight=$(( termLines - 1 ))
            [[ "${boxHeight}" -gt 23 ]] && boxHeight=23
            [[ "${boxHeight}" -lt 19 ]] && boxHeight=19

            boxWidth=$(( termCols - 4 ))
            [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
            [[ "${boxWidth}" -lt 62 ]] && boxWidth=62

            listHeight=$(( boxHeight - 8 ))
            [[ "${listHeight}" -lt 10 ]] && listHeight=10

            set +e
            choice=$("${tuiEngine}" --title "${tabTitle}" \
                --menu "QEMU Emulation Parameters & Pipeline Execution" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "R" ">>> ${secActions} (Steps 1-8) >>>" \
                "1" "QEMU Binary: [${valBinary}]" \
                "2" "CPU Model: [${valCpu}]" \
                "3" "SMP Cores: [${valSmp}]" \
                "4" "RAM (MB): [${valMem}]" \
                "5" "Host SSH Forward Port: [${valSshFwd}]" \
                "6" "Host HTTPS Forward Port: [${valHttpsFwd}]" \
                "7" "Extra QEMU Args: [${valExtra}]" \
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
            printf "  ${cGreen}[R]${cReset} >>> %s (Steps 1-8) >>>\n" "${secActions}" >&2
            printf "  ${cDim}-- QEMU Parameters --${cReset}\n" >&2
            printf "  ${cYellow}[1]${cReset} %-30s : ${cGreen}%s${cReset}\n" "QEMU Binary" "${valBinary}" >&2
            printf "  ${cYellow}[2]${cReset} %-30s : ${cGreen}%s${cReset}\n" "CPU Model" "${valCpu}" >&2
            printf "  ${cYellow}[3]${cReset} %-30s : ${cGreen}%s${cReset}\n" "SMP Cores" "${valSmp}" >&2
            printf "  ${cYellow}[4]${cReset} %-30s : ${cGreen}%s${cReset}\n" "RAM (MB)" "${valMem}" >&2
            printf "  ${cYellow}[5]${cReset} %-30s : ${cGreen}%s${cReset}\n" "Host SSH Forward Port" "${valSshFwd}" >&2
            printf "  ${cYellow}[6]${cReset} %-30s : ${cGreen}%s${cReset}\n" "Host HTTPS Forward Port" "${valHttpsFwd}" >&2
            printf "  ${cYellow}[7]${cReset} %-30s : ${cGreen}%s${cReset}\n" "Extra QEMU Args" "${valExtra}" >&2
            printf "  ${cDim}------------------------------------------------------------------${cReset}\n" >&2
            printf "  ${cYellow}[B]${cReset} Back to Main Menu\n" >&2
            printf "${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "${cBold}Select option:${cReset} " >&2
            read -r choice
            choice="${choice^^}"
        fi

        local newVal=""
        case "${choice^^}" in
            "R")
                renderPipelineActionsMenu "${tabTitle}"
                ;;
            "1")
                if newVal=$(promptTextField "${tabTitle}" "QEMU Binary" "${valBinary}"); then
                    jsonSetString "qemu.binary" "${newVal}"
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "CPU Model" "${valCpu}"); then
                    jsonSetString "qemu.cpu" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptTextField "${tabTitle}" "SMP Cores" "${valSmp}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]]; then
                        jsonSetRaw "qemu.smpCores" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "SMP Cores must be an integer >= 1."
                    fi
                fi
                ;;
            "4")
                if newVal=$(promptTextField "${tabTitle}" "RAM (MB)" "${valMem}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]] && [[ "${newVal}" -ge 64 ]]; then
                        jsonSetRaw "qemu.memoryMb" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "RAM (MB) must be an integer >= 64."
                    fi
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "Host SSH Forward Port" "${valSshFwd}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]] && [[ "${newVal}" -ge 1 && "${newVal}" -le 65535 ]]; then
                        jsonSetRaw "qemu.sshForwardPort" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "SSH Forward Port must be between 1 and 65535."
                    fi
                fi
                ;;
            "6")
                if newVal=$(promptTextField "${tabTitle}" "Host HTTPS Forward Port" "${valHttpsFwd}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]] && [[ "${newVal}" -ge 1 && "${newVal}" -le 65535 ]]; then
                        jsonSetRaw "qemu.httpsForwardPort" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "HTTPS Forward Port must be between 1 and 65535."
                    fi
                fi
                ;;
            "7")
                if newVal=$(promptTextField "${tabTitle}" "Extra QEMU Args" "${valExtra}"); then
                    jsonSetString "qemu.extraArgs" "${newVal}"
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
