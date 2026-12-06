#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 3 View: TLS & Root CA (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

renderSecurityTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secTls
        local lblGenCa lblCaCn lblSanDns lblSanIp lblCertDays

        tabTitle=$(i18nGet "tab.security" "TLS & Root CA")
        secTls=$(i18nGet "section.tls" "Local Root CA & ECDSA P-256 SAN Certificate")

        lblGenCa=$(i18nGet "field.generate_local_ca" "Generate Local Root CA + SAN Cert")
        lblCaCn=$(i18nGet "field.ca_cn" "Root CA Common Name")
        lblSanDns=$(i18nGet "field.cert_san_dns" "SAN DNS Names (comma-separated)")
        lblSanIp=$(i18nGet "field.cert_san_ip" "SAN IP Addresses (comma-separated)")
        lblCertDays=$(i18nGet "field.cert_days" "Certificate Validity (Days)")

        local valGenCa valCaCn valSanDns valSanIp valCertDays
        valGenCa=$(jsonGet "security.generateLocalCa" "false")
        valCaCn=$(jsonGet "security.caCn" "RootCraft Local Root CA")
        valSanDns=$(jsonGet "security.certSanDns" "")
        valSanIp=$(jsonGet "security.certSanIp" "")
        valCertDays=$(jsonGet "security.certDays" "825")

        local genCaBadge="OFF"
        [[ "${valGenCa}" == "true" ]] && genCaBadge="ON"

        local choice=""

        if [[ -n "${tuiEngine}" ]]; then
            local termLines termCols boxHeight boxWidth listHeight
            termLines=$(tput lines 2>/dev/null || echo 24)
            termCols=$(tput cols 2>/dev/null || echo 80)

            boxHeight=$(( termLines - 2 ))
            [[ "${boxHeight}" -gt 21 ]] && boxHeight=21
            [[ "${boxHeight}" -lt 17 ]] && boxHeight=17

            boxWidth=$(( termCols - 4 ))
            [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
            [[ "${boxWidth}" -lt 62 ]] && boxWidth=62

            listHeight=$(( boxHeight - 8 ))
            [[ "${listHeight}" -lt 8 ]] && listHeight=8

            set +e
            choice=$("${tuiEngine}" --title "${tabTitle}" \
                --menu "${secTls}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "1" "${lblGenCa}: [${genCaBadge}]" \
                "2" "${lblCaCn}: [${valCaCn}]" \
                "3" "${lblSanDns}: [${valSanDns}]" \
                "4" "${lblSanIp}: [${valSanIp}]" \
                "5" "${lblCertDays}: [${valCertDays}]" \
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
            printf "  ${cDim}-- %s --${cReset}\n" "${secTls}" >&2
            printf "  ${cYellow}[1]${cReset} %-36s : ${cGreen}%s${cReset}\n" "${lblGenCa}" "${genCaBadge}" >&2
            printf "  ${cYellow}[2]${cReset} %-36s : ${cGreen}%s${cReset}\n" "${lblCaCn}" "${valCaCn}" >&2
            printf "  ${cYellow}[3]${cReset} %-36s : ${cGreen}%s${cReset}\n" "${lblSanDns}" "${valSanDns}" >&2
            printf "  ${cYellow}[4]${cReset} %-36s : ${cGreen}%s${cReset}\n" "${lblSanIp}" "${valSanIp}" >&2
            printf "  ${cYellow}[5]${cReset} %-36s : ${cGreen}%s${cReset}\n" "${lblCertDays}" "${valCertDays}" >&2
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
                if [[ "${valGenCa}" == "true" ]]; then
                    jsonSetRaw "security.generateLocalCa" "false"
                else
                    jsonSetRaw "security.generateLocalCa" "true"
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "${lblCaCn}" "${valCaCn}"); then
                    jsonSetString "security.caCn" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptTextField "${tabTitle}" "${lblSanDns}" "${valSanDns}"); then
                    jsonSetString "security.certSanDns" "${newVal}"
                fi
                ;;
            "4")
                if newVal=$(promptTextField "${tabTitle}" "${lblSanIp}" "${valSanIp}"); then
                    jsonSetString "security.certSanIp" "${newVal}"
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "${lblCertDays}" "${valCertDays}"); then
                    if [[ "${newVal}" =~ ^[1-9][0-9]*$ ]]; then
                        jsonSetRaw "security.certDays" "${newVal}"
                    else
                        renderMessageModal "Validation Error" "${lblCertDays} must be an integer >= 1."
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
