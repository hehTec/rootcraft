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
# shellcheck source=../view/kernelTabView.sh
source "${rootCraftDir}/sh/view/kernelTabView.sh"
# shellcheck source=../view/securityTabView.sh
source "${rootCraftDir}/sh/view/securityTabView.sh"
# shellcheck source=../view/networkTabView.sh
source "${rootCraftDir}/sh/view/networkTabView.sh"
# shellcheck source=../view/servicesTabView.sh
source "${rootCraftDir}/sh/view/servicesTabView.sh"
# shellcheck source=../view/ideTabView.sh
source "${rootCraftDir}/sh/view/ideTabView.sh"
# shellcheck source=../view/buildTabView.sh
source "${rootCraftDir}/sh/view/buildTabView.sh"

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
    return 0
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
    return 0
}

handleCheckEnv() {
    local checkScript="${rootCraftDir}/scripts/checkEnv.sh"
    if [[ ! -f "${checkScript}" ]]; then
        renderMessageModal "Error" "Missing ${checkScript}"
        return 0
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
        local installRc=0
        set +e
        bash "${checkScript}" --checklist
        installRc=$?
        set -e

        if [[ "${installRc}" -eq 0 ]]; then
            printf "\n${cGreen}Press [ENTER] to return to RootCraft...${cReset}"
            read -r _
        fi
    fi
    return 0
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
    return 0
}

openWizardStepByIndex() {
    local idx="$1"
    case "${idx}" in
        0) renderTargetTabView ;;
        1) renderKernelTabView ;;
        2) renderSecurityTabView ;;
        3) renderNetworkTabView ;;
        4) renderServicesTabView ;;
        5) renderIdeTabView ;;
        6) renderBuildTabView ;;
    esac
    return 0
}

getWizardStepTitleByIndex() {
    local idx="$1"
    case "${idx}" in
        0) printf "1/7: %s" "$(i18nGet 'tab.target' 'Target & Image')" ;;
        1) printf "2/7: %s" "$(i18nGet 'tab.kernel' 'Kernel & Modules')" ;;
        2) printf "3/7: %s" "$(i18nGet 'tab.security' 'TLS & Root CA')" ;;
        3) printf "4/7: %s" "$(i18nGet 'tab.network' 'Wi-Fi & SSH')" ;;
        4) printf "5/7: %s" "$(i18nGet 'tab.services' 'Services & Watchdog')" ;;
        5) printf "6/7: %s" "$(i18nGet 'tab.ide' 'Eclipse CDT4 IDE')" ;;
        6) printf "7/7: %s" "$(i18nGet 'tab.build' 'Build & QEMU')" ;;
    esac
}

runMainController() {
    ensureActiveConfig || return 1
    initUiLanguage

    local wizardStepIdx=0

    while true; do
        local presetName targetArch prevStepIdx prevStepLabel nextStepLabel selection
        presetName=$(jsonGet "meta.presetName" "Custom Active")
        targetArch=$(jsonGet "target.arch" "aarch64")

        prevStepIdx=$(( wizardStepIdx > 0 ? wizardStepIdx - 1 : 0 ))
        prevStepLabel=$(getWizardStepTitleByIndex "${prevStepIdx}")
        nextStepLabel=$(getWizardStepTitleByIndex "${wizardStepIdx}")

        selection=$(renderMainMenuView "${presetName}" "${targetArch}" "${prevStepLabel}" "${nextStepLabel}")

        case "${selection^^}" in
            "<")
                if [[ "${wizardStepIdx}" -gt 0 ]]; then
                    wizardStepIdx=$((wizardStepIdx - 1))
                fi
                openWizardStepByIndex "${wizardStepIdx}"
                ;;
            ">")
                openWizardStepByIndex "${wizardStepIdx}"
                if [[ "${wizardStepIdx}" -lt 6 ]]; then
                    wizardStepIdx=$((wizardStepIdx + 1))
                fi
                ;;
            "I") renderTargetTabView;   wizardStepIdx=1 ;;
            "K") renderKernelTabView;   wizardStepIdx=2 ;;
            "T") renderSecurityTabView; wizardStepIdx=3 ;;
            "N") renderNetworkTabView;  wizardStepIdx=4 ;;
            "W") renderServicesTabView; wizardStepIdx=5 ;;
            "C") renderIdeTabView;      wizardStepIdx=6 ;;
            "B") renderBuildTabView;    wizardStepIdx=6 ;;
            "P") handleSelectPublicPreset ;;
            "S") handleValidateConfig ;;
            "E") handleCheckEnv ;;
            "L") handleChangeLanguage ;;
            "Q"|"") break ;;
            *) renderMessageModal "Invalid Option" "Unknown menu choice: '${selection}'" ;;
        esac
    done
}
