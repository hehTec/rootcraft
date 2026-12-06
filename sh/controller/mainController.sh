#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Main Controller (Shell)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../model/jsonIo.sh
source "${rootCraftDir}/sh/model/jsonIo.sh"
# shellcheck source=../model/i18nIo.sh
source "${rootCraftDir}/sh/model/i18nIo.sh"
# shellcheck source=../view/mainWindow.sh
source "${rootCraftDir}/sh/view/mainWindow.sh"
# shellcheck source=../view/targetTabView.sh
source "${rootCraftDir}/sh/view/targetTabView.sh"

handleSelectPublicPreset() {
    local -a presets=()
    mapfile -t presets < <(listPublicPresets)

    local selectedPreset=""
    if selectedPreset=$(renderPresetSelectorView "${presets[@]}"); then
        if [[ -n "${selectedPreset}" ]]; then
            if loadPublicPreset "${selectedPreset}"; then
                renderMessageModal "Preset Loaded" "Applied '${selectedPreset}' to presets/customActive.json."
            else
                renderMessageModal "Error" "Failed to load preset '${selectedPreset}'."
            fi
        fi
    fi
}

handleValidateConfig() {
    local errOutput=""
    if errOutput=$(validateActiveConfig 2>&1); then
        local savedMsg
        savedMsg=$(i18nGet "toolbar.status_saved" "Configuration saved")
        renderMessageModal "OK" "${savedMsg} (presets/customActive.json)"
    else
        renderMessageModal "Validation Failed" "${errOutput}"
    fi
}

handleCheckEnv() {
    local checkScript="${rootCraftDir}/scripts/checkEnv.sh"
    if [[ ! -f "${checkScript}" ]]; then
        renderMessageModal "Error" "Missing ${checkScript}"
        return 1
    fi

    local title
    title=$(i18nGet "toolbar.check_env" "Check Env")

    local checkOut=""
    local rc=0
    set +e
    checkOut=$(FORCE_COLOR=1 bash "${checkScript}" --check 2>&1)
    rc=$?
    set -e

    renderTextModal "${title} (scripts/checkEnv.sh)" "${checkOut}"

    local plainOut
    plainOut=$(printf "%s" "${checkOut}" | stripAnsiColors)

    if [[ "${rc}" -ne 0 ]] || printf "%s" "${plainOut}" | grep -Eq '\[(MISS|OPT)\]'; then
        clear
        if bash "${checkScript}" --checklist; then
            printf "\n${cGreen}Press [ENTER] to return to RootCraft...${cReset}"
            read -r _
        fi
    fi
}

handleChangeLanguage() {
    local -a langs=()
    mapfile -t langs < <(listAvailableLanguages)

    local chosen=""
    if chosen=$(renderLanguageSelectorView "${langs[@]}"); then
        if [[ -n "${chosen}" ]]; then
            setUiLanguage "${chosen}"
        fi
    fi
}

runMainController() {
    ensureActiveConfig || return 1
    initUiLanguage

    while true; do
        local presetName targetArch selection
        presetName=$(jsonGet "meta.presetName" "Custom Active")
        targetArch=$(jsonGet "target.arch" "aarch64")

        selection=$(renderMainMenuView "${presetName}" "${targetArch}")

        case "${selection^^}" in
            "I") renderTargetTabView ;;
            "K") renderSkeletonTabPlaceholder "$(i18nGet 'tab.kernel')" ;;
            "T") renderSkeletonTabPlaceholder "$(i18nGet 'tab.security')" ;;
            "N") renderSkeletonTabPlaceholder "$(i18nGet 'tab.network')" ;;
            "W") renderSkeletonTabPlaceholder "$(i18nGet 'tab.services')" ;;
            "C") renderSkeletonTabPlaceholder "$(i18nGet 'tab.ide')" ;;
            "B") renderSkeletonTabPlaceholder "$(i18nGet 'tab.build')" ;;
            "P") handleSelectPublicPreset ;;
            "S") handleValidateConfig ;;
            "E") handleCheckEnv ;;
            "L") handleChangeLanguage ;;
            "Q"|"") break ;;
            *) renderMessageModal "Invalid Option" "Unknown menu choice: '${selection}'" ;;
        esac
    done
}
