#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Lightweight i18n Localization Loader (Shell)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

i18nDir="${rootCraftDir}/i18n"
activeLang="en"

listAvailableLanguages() {
    if [[ ! -d "${i18nDir}" ]]; then
        printf "en\n"
        return
    fi
    find "${i18nDir}" -maxdepth 1 -type f -name "*.json" -printf "%f\n" | sed 's/\.json$//' | sort
}

detectSystemLanguage() {
    local rawLocale="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
    local shortCode="${rawLocale%%.*}"
    shortCode="${shortCode%%_*}"
    shortCode="${shortCode,,}"

    if [[ -f "${i18nDir}/${shortCode}.json" ]]; then
        printf "%s" "${shortCode}"
    else
        printf "en"
    fi
}

initUiLanguage() {
    local savedLang
    savedLang=$(jsonGet "meta.uiLanguage" "")
    if [[ -n "${savedLang}" && -f "${i18nDir}/${savedLang}.json" ]]; then
        activeLang="${savedLang}"
    else
        activeLang=$(detectSystemLanguage)
        jsonSetString "meta.uiLanguage" "${activeLang}"
    fi
}

setUiLanguage() {
    local langCode="$1"
    if [[ -f "${i18nDir}/${langCode}.json" ]]; then
        activeLang="${langCode}"
        jsonSetString "meta.uiLanguage" "${activeLang}"
    fi
}

i18nGet() {
    local key="$1"
    local fallback="${2:-${key}}"
    local langFile="${i18nDir}/${activeLang}.json"
    local enFile="${i18nDir}/en.json"

    local val=""
    if [[ -f "${langFile}" ]]; then
        val=$(jq -r --arg k "${key}" '.[$k] // empty' "${langFile}")
    fi
    if [[ -z "${val}" && -f "${enFile}" ]]; then
        val=$(jq -r --arg k "${key}" '.[$k] // empty' "${enFile}")
    fi

    printf "%s" "${val:-${fallback}}"
}
