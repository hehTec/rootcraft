#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 5 View: Services & Watchdog (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

SERVICE_FIELD_DEFS=(
    "lighttpdTls:field.lighttpd_tls"
    "avahiMdns:field.avahi_mdns"
    "monitWatchdog:field.monit_watchdog"
    "firewallNftables:field.firewall_nftables"
    "gdbserverDev:field.gdbserver_dev"
)

renderServicesTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    local tabTitle secServices
    tabTitle=$(i18nGet "tab.services" "Services & Watchdog")
    secServices=$(i18nGet "section.services" "Init Services & Monit Watchdogs")

    if [[ -n "${tuiEngine}" ]]; then
        local -a checklistArgs=()
        local entry svcKey i18nKey label stateVal
        for entry in "${SERVICE_FIELD_DEFS[@]}"; do
            svcKey="${entry%%:*}"
            i18nKey="${entry#*:}"
            label=$(i18nGet "${i18nKey}" "${svcKey}")
            stateVal=$(jsonGet "services.${svcKey}" "false")
            if [[ "${stateVal}" == "true" ]]; then
                checklistArgs+=("${svcKey}" "${label}" "ON")
            else
                checklistArgs+=("${svcKey}" "${label}" "OFF")
            fi
        done

        local termLines termCols boxHeight boxWidth listHeight
        termLines=$(tput lines 2>/dev/null || echo 24)
        termCols=$(tput cols 2>/dev/null || echo 80)

        boxHeight=$(( termLines - 3 ))
        [[ "${boxHeight}" -gt 20 ]] && boxHeight=20
        [[ "${boxHeight}" -lt 16 ]] && boxHeight=16

        boxWidth=$(( termCols - 4 ))
        [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
        [[ "${boxWidth}" -lt 62 ]] && boxWidth=62

        listHeight=$(( boxHeight - 8 ))
        [[ "${listHeight}" -lt 6 ]] && listHeight=6

        local selectedRaw=""
        set +e
        selectedRaw=$("${tuiEngine}" --title "${tabTitle}" \
            --checklist "${secServices} (SPACE to toggle, ENTER to save):" \
            "${boxHeight}" "${boxWidth}" "${listHeight}" \
            "${checklistArgs[@]}" \
            3>&1 1>&2 2>&3)
        local rc=$?
        set -e

        if [[ "${rc}" -ne 0 ]]; then
            return 0
        fi

        local cleanedSelected=" ${selectedRaw//\"/} "
        for entry in "${SERVICE_FIELD_DEFS[@]}"; do
            svcKey="${entry%%:*}"
            if [[ "${cleanedSelected}" == *" ${svcKey} "* ]]; then
                jsonSetRaw "services.${svcKey}" "true"
            else
                jsonSetRaw "services.${svcKey}" "false"
            fi
        done
    else
        while true; do
            initAnsiColors
            printf "\n${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "${cCyan}|${cReset} ${cBold}%-66s${cReset} ${cCyan}|${cReset}\n" "${tabTitle}" >&2
            printf "${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "  ${cDim}-- %s --${cReset}\n" "${secServices}" >&2

            local idx=1
            local entry svcKey i18nKey label stateVal badge
            for entry in "${SERVICE_FIELD_DEFS[@]}"; do
                svcKey="${entry%%:*}"
                i18nKey="${entry#*:}"
                label=$(i18nGet "${i18nKey}" "${svcKey}")
                stateVal=$(jsonGet "services.${svcKey}" "false")
                if [[ "${stateVal}" == "true" ]]; then
                    badge="${cGreen}[ON ]${cReset}"
                else
                    badge="${cDim}[OFF]${cReset}"
                fi
                printf "  ${cYellow}[%d]${cReset} %b %s\n" "${idx}" "${badge}" "${label}" >&2
                idx=$((idx + 1))
            done

            printf "  ${cDim}------------------------------------------------------------------${cReset}\n" >&2
            printf "  ${cYellow}[B]${cReset} Back to Main Menu\n" >&2
            printf "${cCyan}+--------------------------------------------------------------------+${cReset}\n" >&2
            printf "${cBold}Enter number [1-%d] to toggle, or [B] to go back:${cReset} " "${#SERVICE_FIELD_DEFS[@]}" >&2

            local pick=""
            read -r pick
            case "${pick^^}" in
                "B"|"Q"|"")
                    return 0
                    ;;
                *)
                    if [[ "${pick}" =~ ^[0-9]+$ ]] && [[ "${pick}" -ge 1 && "${pick}" -le "${#SERVICE_FIELD_DEFS[@]}" ]]; then
                        entry="${SERVICE_FIELD_DEFS[$((pick - 1))]}"
                        svcKey="${entry%%:*}"
                        stateVal=$(jsonGet "services.${svcKey}" "false")
                        if [[ "${stateVal}" == "true" ]]; then
                            jsonSetRaw "services.${svcKey}" "false"
                        else
                            jsonSetRaw "services.${svcKey}" "true"
                        fi
                    else
                        renderMessageModal "Invalid Option" "Unknown choice: '${pick}'"
                    fi
                    ;;
            esac
        done
    fi
}
