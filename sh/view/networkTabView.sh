#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 4 View: Wi-Fi & SSH (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

renderNetworkTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secWifi
        local lblSsid lblPsk lblCountry lblDropbear lblSshPort lblRootPass lblAuthKeys lblMotdLogo

        tabTitle=$(i18nGet "tab.network" "Wi-Fi & SSH")
        secWifi=$(i18nGet "section.wifi" "Wi-Fi Access Point & Dropbear SSH")

        lblSsid=$(i18nGet "field.wifi_ap_ssid" "Fallback AP SSID")
        lblPsk=$(i18nGet "field.wifi_ap_psk" "Fallback AP Passphrase")
        lblCountry=$(i18nGet "field.wifi_country" "Wi-Fi Regulatory Country (ISO)")
        lblDropbear=$(i18nGet "field.enable_dropbear" "Enable Dropbear SSH Server")
        lblSshPort=$(i18nGet "field.ssh_port" "SSH Listen Port")
        lblRootPass=$(i18nGet "field.root_password" "Root Password (empty = blank login)")
        lblAuthKeys=$(i18nGet "field.authorized_keys_path" "Authorized Public Key Path")
        lblMotdLogo=$(i18nGet "field.motd_logo_png" "PNG-to-ASCII /etc/motd Logo")

        local valSsid valPsk valCountry valDropbear valSshPort valRootPass valAuthKeys valMotdLogo
        valSsid=$(jsonGet "network.wifiApSsid" "RootCraft-AP")
        valPsk=$(jsonGet "network.wifiApPsk" "")
        valCountry=$(jsonGet "network.wifiCountry" "DE")
        valDropbear=$(jsonGet "network.enableDropbear" "false")
        valSshPort=$(jsonGet "network.sshPort" "22")
        valRootPass=$(jsonGet "network.rootPassword" "")
        valAuthKeys=$(jsonGet "network.authorizedKeysPath" "")
        valMotdLogo=$(jsonGet "network.motdLogoPng" "")

        local dropbearBadge="OFF"
        [[ "${valDropbear}" == "true" ]] && dropbearBadge="ON"

        local passMask="<empty>"
        [[ -n "${valRootPass}" ]] && passMask="********"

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
            [[ "${listHeight}" -lt 10 ]] && listHeight=10

            set +e
            choice=$("${tuiEngine}" --title "${tabTitle}" \
                --menu "${secWifi}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "1" "${lblSsid}: [${valSsid}]" \
                "2" "${lblPsk}: [${valPsk}]" \
                "3" "${lblCountry}: [${valCountry}]" \
                "4" "${lblDropbear}: [${dropbearBadge}]" \
                "5" "${lblSshPort}: [${valSshPort}]" \
                "6" "${lblRootPass}: [${passMask}]" \
                "7" "${lblAuthKeys}: [${valAuthKeys:-<none>}]" \
                "8" "${lblMotdLogo}: [${valMotdLogo:-<none>}]" \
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
            printf "  ${cDim}-- %s --${cReset}\n" "${secWifi}" >&2
            printf "  ${cYellow}[1]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblSsid}" "${valSsid}" >&2
            printf "  ${cYellow}[2]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblPsk}" "${valPsk}" >&2
            printf "  ${cYellow}[3]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblCountry}" "${valCountry}" >&2
            printf "  ${cYellow}[4]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblDropbear}" "${dropbearBadge}" >&2
            printf "  ${cYellow}[5]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblSshPort}" "${valSshPort}" >&2
            printf "  ${cYellow}[6]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblRootPass}" "${passMask}" >&2
            printf "  ${cYellow}[7]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblAuthKeys}" "${valAuthKeys:-<none>}" >&2
            printf "  ${cYellow}[8]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblMotdLogo}" "${valMotdLogo:-<none>}" >&2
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
                if newVal=$(promptTextField "${tabTitle}" "${lblSsid}" "${valSsid}"); then
                    jsonSetString "network.wifiApSsid" "${newVal}"
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "${lblPsk}" "${valPsk}"); then
                    jsonSetString "network.wifiApPsk" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptTextField "${tabTitle}" "${lblCountry}" "${valCountry}"); then
                    jsonSetString "network.wifiCountry" "${newVal^^}"
                fi
                ;;
            "4")
                if [[ "${valDropbear}" == "true" ]]; then
                    jsonSetRaw "network.enableDropbear" "false"
                else
                    jsonSetRaw "network.enableDropbear" "true"
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "${lblSshPort}" "${valSshPort}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]] && [[ "${newVal}" -ge 1 && "${newVal}" -le 65535 ]]; then
                        jsonSetRaw "network.sshPort" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "${lblSshPort} must be between 1 and 65535."
                    fi
                fi
                ;;
            "6")
                if newVal=$(promptTextField "${tabTitle}" "${lblRootPass}" "${valRootPass}"); then
                    jsonSetString "network.rootPassword" "${newVal}"
                fi
                ;;
            "7")
                if newVal=$(promptTextField "${tabTitle}" "${lblAuthKeys}" "${valAuthKeys}"); then
                    jsonSetString "network.authorizedKeysPath" "${newVal}"
                fi
                ;;
            "8")
                if newVal=$(promptTextField "${tabTitle}" "${lblMotdLogo}" "${valMotdLogo}"); then
                    jsonSetString "network.motdLogoPng" "${newVal}"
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
