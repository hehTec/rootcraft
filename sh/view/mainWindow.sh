#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Main Window View (Shell ASCII-GUI & Colored CLI Fallback)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

detectTuiEngine() {
    if [[ "${ROOTCRAFT_FORCE_CLI:-0}" == "1" ]]; then
        printf ""
        return
    fi

    # Check stdin (-t 0) and stderr (-t 2) because stdout (-t 1) is a pipe inside $(...)
    if [[ ! -t 0 || ! -t 2 ]]; then
        printf ""
        return
    fi

    # Prefer dialog because 'dialog --colors' renders inline text colors and 3 bottom buttons
    if command -v dialog >/dev/null 2>&1; then
        printf "dialog"
    elif command -v whiptail >/dev/null 2>&1; then
        printf "whiptail"
    else
        printf ""
    fi
}

calcTuiBoxDimensions() {
    local maxH="${1:-22}"
    local minH="${2:-14}"
    local termLines termCols boxHeight boxWidth listHeight
    termLines=$(tput lines </dev/tty 2>/dev/null || echo 24)
    termCols=$(tput cols </dev/tty 2>/dev/null || echo 100)

    boxHeight=$(( termLines - 3 ))
    [[ "${boxHeight}" -gt "${maxH}" ]] && boxHeight="${maxH}"
    [[ "${boxHeight}" -lt "${minH}" ]] && boxHeight="${minH}"
    [[ "${boxHeight}" -ge "${termLines}" ]] && boxHeight=$(( termLines - 1 ))

    boxWidth=$(( termCols - 6 ))
    [[ "${boxWidth}" -gt 112 ]] && boxWidth=112
    [[ "${boxWidth}" -lt 68 ]] && boxWidth=68
    [[ "${boxWidth}" -ge "${termCols}" ]] && boxWidth=$(( termCols - 2 ))

    listHeight=$(( boxHeight - 8 ))
    [[ "${listHeight}" -lt 5 ]] && listHeight=5

    printf "%d %d %d\n" "${boxHeight}" "${boxWidth}" "${listHeight}"
}

renderMainMenuView() {
    local presetName="$1"
    local targetArch="$2"
    local prevStepLabel="${3:-}"
    local nextStepLabel="${4:-}"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    local appTitle tTab1 tTab2 tTab3 tTab4 tTab5 tTab6 tTab7
    local tLoadPreset tSaveConfig tCheckEnv tLang

    appTitle=$(i18nGet "app.title" "RootCraft — Embedded Linux Studio")
    tTab1=$(i18nGet "tab.target" "Target & Image")
    tTab2=$(i18nGet "tab.kernel" "Kernel & Modules")
    tTab3=$(i18nGet "tab.security" "TLS & Root CA")
    tTab4=$(i18nGet "tab.network" "Wi-Fi & SSH")
    tTab5=$(i18nGet "tab.services" "Services & Watchdog")
    tTab6=$(i18nGet "tab.ide" "Eclipse CDT4 IDE")
    tTab7=$(i18nGet "tab.build" "Build & QEMU")
    tLoadPreset=$(i18nGet "toolbar.load_preset" "Load Preset")
    tSaveConfig=$(i18nGet "toolbar.save_config" "Save Config")
    tCheckEnv=$(i18nGet "toolbar.check_env" "Check Env")
    tLang=$(i18nGet "toolbar.language" "Language")

    local statusBanner="Active: ${presetName} | Arch: ${targetArch} | Lang: ${activeLang}"

    if [[ -n "${tuiEngine}" ]]; then
        local boxHeight=22 boxWidth=100 listHeight=14
        read -r boxHeight boxWidth listHeight < <(calcTuiBoxDimensions 22 15) || true

        local choice=""
        local exitCode=0

        if [[ "${tuiEngine}" == "dialog" ]]; then
            set +e
            choice=$(dialog --colors \
                --ok-label "Select" \
                --extra-button --extra-label "Next >" \
                --cancel-label "Quit" \
                --title "${appTitle}" \
                --menu "${statusBanner}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "I" "1. ${tTab1}" \
                "K" "2. ${tTab2}" \
                "T" "3. ${tTab3}" \
                "N" "4. ${tTab4}" \
                "W" "5. ${tTab5}" \
                "C" "6. ${tTab6}" \
                "B" "7. ${tTab7}" \
                "P" "${tLoadPreset}" \
                "S" "${tSaveConfig}" \
                "E" "${tCheckEnv} (scripts/checkEnv.sh)" \
                "L" "${tLang} (${activeLang})" \
                "<" "< Back (${prevStepLabel})" \
                ">" "Next > (${nextStepLabel})" \
                3>&1 1>&2 2>&3 </dev/tty)
            exitCode=$?
            set -e

            if [[ "${exitCode}" -eq 3 ]]; then
                printf ">"
            elif [[ "${exitCode}" -ne 0 ]]; then
                printf "Q"
            else
                printf "%s" "${choice}"
            fi
        else
            set +e
            choice=$(whiptail \
                --ok-button "Select" \
                --cancel-button "Quit" \
                --title "${appTitle}" \
                --menu "${statusBanner}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "I" "1. ${tTab1}" \
                "K" "2. ${tTab2}" \
                "T" "3. ${tTab3}" \
                "N" "4. ${tTab4}" \
                "W" "5. ${tTab5}" \
                "C" "6. ${tTab6}" \
                "B" "7. ${tTab7}" \
                "P" "${tLoadPreset}" \
                "S" "${tSaveConfig}" \
                "E" "${tCheckEnv} (scripts/checkEnv.sh)" \
                "L" "${tLang} (${activeLang})" \
                "<" "< Back (${prevStepLabel})" \
                ">" "Next > (${nextStepLabel})" \
                3>&1 1>&2 2>&3 </dev/tty)
            exitCode=$?
            set -e

            if [[ "${exitCode}" -ne 0 ]]; then
                printf "Q"
            else
                printf "%s" "${choice}"
            fi
        fi
    else
        initAnsiColors
        printf "\n${cCyan}+----------------------------------------------------------------------------+${cReset}\n" >&2
        printf "${cCyan}|${cReset} ${cBold}%-74s${cReset} ${cCyan}|${cReset}\n" "${appTitle}" >&2
        printf "${cCyan}|${cReset} ${cGreen}%-74s${cReset} ${cCyan}|${cReset}\n" "${statusBanner}" >&2
        printf "${cCyan}+----------------------------------------------------------------------------+${cReset}\n" >&2
        printf "  ${cYellow}[I]${cReset} 1. %s\n" "${tTab1}" >&2
        printf "  ${cYellow}[K]${cReset} 2. %s\n" "${tTab2}" >&2
        printf "  ${cYellow}[T]${cReset} 3. %s\n" "${tTab3}" >&2
        printf "  ${cYellow}[N]${cReset} 4. %s\n" "${tTab4}" >&2
        printf "  ${cYellow}[W]${cReset} 5. %s\n" "${tTab5}" >&2
        printf "  ${cYellow}[C]${cReset} 6. %s\n" "${tTab6}" >&2
        printf "  ${cYellow}[B]${cReset} 7. %s\n" "${tTab7}" >&2
        printf "  ${cDim}--------------------------------------------------------------------------${cReset}\n" >&2
        printf "  ${cBlue}[P]${cReset} %s\n" "${tLoadPreset}" >&2
        printf "  ${cBlue}[S]${cReset} %s\n" "${tSaveConfig}" >&2
        printf "  ${cBlue}[E]${cReset} %s\n" "${tCheckEnv}" >&2
        printf "  ${cBlue}[L]${cReset} %s (%s)\n" "${tLang}" "${activeLang}" >&2
        printf "  ${cDim}--------------------------------------------------------------------------${cReset}\n" >&2
        printf "  ${cGreen}[<]${cReset} < Back (${prevStepLabel})   ${cGreen}[>]${cReset} Next > (${nextStepLabel})   ${cYellow}[Q]${cReset} Quit\n" >&2
        printf "${cCyan}+----------------------------------------------------------------------------+${cReset}\n" >&2
        printf "${cBold}Select option:${cReset} " >&2
        local asciiChoice=""
        read -r asciiChoice
        printf "%s" "${asciiChoice^^}"
    fi
}

renderMessageModal() {
    local title="$1"
    local message="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local -a extraArgs=()
        [[ "${tuiEngine}" == "dialog" ]] && extraArgs+=("--colors")
        "${tuiEngine}" "${extraArgs[@]}" --title "${title}" --msgbox "${message}" 12 86 3>&1 1>&2 2>&3 </dev/tty || true
    else
        initAnsiColors
        printf "\n${cCyan}[%s]${cReset} %s\n" "${title}" "${message}" >&2
        printf "${cDim}Press [ENTER] to continue...${cReset}" >&2
        read -r _
    fi
}

renderConfirmModal() {
    local title="$1"
    local question="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local -a extraArgs=()
        [[ "${tuiEngine}" == "dialog" ]] && extraArgs+=("--colors")
        set +e
        "${tuiEngine}" "${extraArgs[@]}" --title "${title}" --yesno "${question}" 11 86 3>&1 1>&2 2>&3 </dev/tty
        local rc=$?
        set -e
        return "${rc}"
    else
        initAnsiColors
        printf "\n${cYellow}[%s]${cReset} %s [Y/n]: " "${title}" "${question}" >&2
        local reply=""
        read -r reply
        [[ ! "${reply}" =~ ^[Nn]$ ]]
    fi
}

renderTextModal() {
    local title="$1"
    local bodyText="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local boxHeight=22 boxWidth=100 _listHeight=14
        read -r boxHeight boxWidth _listHeight < <(calcTuiBoxDimensions 22 14) || true

        local tmpFile
        tmpFile=$(mktemp)

        if [[ "${tuiEngine}" == "dialog" ]]; then
            printf "%s\n" "${bodyText}" | ansiToDialogColors > "${tmpFile}"
            dialog --colors --title "${title}" --textbox "${tmpFile}" "${boxHeight}" "${boxWidth}" 3>&1 1>&2 2>&3 </dev/tty || true
        else
            printf "%s\n" "${bodyText}" | stripAnsiColors > "${tmpFile}"
            whiptail --title "${title}" --scrolltext --textbox "${tmpFile}" "${boxHeight}" "${boxWidth}" 3>&1 1>&2 2>&3 </dev/tty || true
        fi
        rm -f "${tmpFile}"
    else
        initAnsiColors
        printf "\n${cCyan}=== %s ===${cReset}\n" "${title}" >&2
        printf "%b\n" "${bodyText}" >&2
        printf "${cDim}Press [ENTER] to return to RootCraft...${cReset}" >&2
        read -r _
    fi
}

renderPresetSelectorView() {
    local -a presets=("$@")
    local tuiEngine
    tuiEngine=$(detectTuiEngine)
    local title
    title=$(i18nGet "toolbar.load_preset" "Load Preset")

    if [[ "${#presets[@]}" -eq 0 ]]; then
        renderMessageModal "${title}" "No public presets found in presets/public/."
        return 1
    fi

    if [[ -n "${tuiEngine}" ]]; then
        local -a menuItems=()
        local idx=1
        for p in "${presets[@]}"; do
            menuItems+=("${idx}" "${p}")
            idx=$((idx + 1))
        done

        local selectedIdx=""
        set +e
        selectedIdx=$("${tuiEngine}" --title "${title}" \
            --menu "Select a board preset:" 16 84 8 \
            "${menuItems[@]}" \
            3>&1 1>&2 2>&3 </dev/tty)
        local rc=$?
        set -e

        if [[ "${rc}" -eq 0 && -n "${selectedIdx}" ]]; then
            printf "%s" "${presets[$((selectedIdx - 1))]}"
            return 0
        fi
        return 1
    else
        initAnsiColors
        printf "\n${cCyan}=== %s ===${cReset}\n" "${title}" >&2
        local idx=1
        for p in "${presets[@]}"; do
            printf "  ${cYellow}[%d]${cReset} %s\n" "${idx}" "${p}" >&2
            idx=$((idx + 1))
        done
        printf "${cBold}Choose preset number (or Enter to cancel):${cReset} " >&2
        local choice=""
        read -r choice
        if [[ "${choice}" =~ ^[0-9]+$ ]] && [[ "${choice}" -ge 1 && "${choice}" -le "${#presets[@]}" ]]; then
            printf "%s" "${presets[$((choice - 1))]}"
            return 0
        fi
        return 1
    fi
}

renderLanguageSelectorView() {
    local -a langs=("$@")
    local tuiEngine
    tuiEngine=$(detectTuiEngine)
    local title
    title=$(i18nGet "toolbar.language" "Language")

    if [[ -n "${tuiEngine}" ]]; then
        local -a menuItems=()
        for lang in "${langs[@]}"; do
            menuItems+=("${lang}" "UI Language: ${lang}")
        done

        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "${title}" \
            --menu "Select UI language:" 14 72 5 \
            "${menuItems[@]}" \
            3>&1 1>&2 2>&3 </dev/tty)
        local rc=$?
        set -e

        if [[ "${rc}" -eq 0 && -n "${chosen}" ]]; then
            printf "%s" "${chosen}"
            return 0
        fi
        return 1
    else
        initAnsiColors
        printf "\n${cCyan}=== %s (%s) ===${cReset}\n" "${title}" "${langs[*]}" >&2
        printf "${cBold}Enter language code (or Enter to cancel):${cReset} " >&2
        local choice=""
        read -r choice
        if [[ -n "${choice}" ]]; then
            printf "%s" "${choice}"
            return 0
        fi
        return 1
    fi
}

renderSkeletonTabPlaceholder() {
    local tabTitle="$1"
    renderMessageModal "${tabTitle}" "Tab view '${tabTitle}' is ready for Step 3/4 field bindings."
}
