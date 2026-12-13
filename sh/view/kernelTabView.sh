#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 2 View: Kernel & Modules (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

KERNEL_COMPONENT_DEFS=(
    "preemptRt:comp.preempt_rt"
    "cpusets:comp.cpusets"
    "noHzFull:comp.no_hz_full"
    "i2c:comp.i2c"
    "spi:comp.spi"
    "gpioChardev:comp.gpio_chardev"
    "pwm:comp.pwm"
    "canSocketcan:comp.can_socketcan"
    "oneWire:comp.one_wire"
    "nftables:comp.nftables"
    "wireguard:comp.wireguard"
    "vlan8021q:comp.vlan_8021q"
    "usbRndisGadget:comp.usb_rndis_gadget"
    "wifiMac80211:comp.wifi_mac80211"
    "squashfsZstd:comp.squashfs_zstd"
    "overlayfs:comp.overlayfs"
    "ext4:comp.ext4"
    "f2fs:comp.f2fs"
    "nfsClient:comp.nfs_client"
)

promptKernelSourceTypeSelector() {
    local currentType="$1"
    local title="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "${title}" \
            --menu "Current: ${currentType}" 14 60 4 \
            "tarball" "Official kernel.org release tarball" \
            "git"     "Clone Linux kernel Git repository" \
            "local"   "Use pre-extracted local kernel directory" \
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
        printf "\n${cCyan}=== %s (current: %s) ===${cReset}\n" "${title}" "${currentType}" >&2
        printf "  ${cYellow}[1]${cReset} tarball\n" >&2
        printf "  ${cYellow}[2]${cReset} git\n" >&2
        printf "  ${cYellow}[3]${cReset} local\n" >&2
        printf "${cBold}Select source type [1-3] or Enter to keep:${cReset} " >&2
        local pick=""
        read -r pick
        case "${pick}" in
            1|tarball) printf "tarball"; return 0 ;;
            2|git)     printf "git"; return 0 ;;
            3|local)   printf "local"; return 0 ;;
            *) return 1 ;;
        esac
    fi
}

renderKernelComponentsChecklist() {
    local tabTitle="$1"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local -a checklistArgs=()
        local entry compKey i18nKey label stateVal
        for entry in "${KERNEL_COMPONENT_DEFS[@]}"; do
            compKey="${entry%%:*}"
            i18nKey="${entry#*:}"
            label=$(i18nGet "${i18nKey}" "${compKey}")
            stateVal=$(jsonGet "kernel.components.${compKey}" "false")
            if [[ "${stateVal}" == "true" ]]; then
                checklistArgs+=("${compKey}" "${label}" "ON")
            else
                checklistArgs+=("${compKey}" "${label}" "OFF")
            fi
        done

        local termLines termCols boxHeight boxWidth listHeight
        termLines=$(tput lines 2>/dev/null || echo 24)
        termCols=$(tput cols 2>/dev/null || echo 80)

        boxHeight=$(( termLines - 1 ))
        [[ "${boxHeight}" -gt 24 ]] && boxHeight=24
        [[ "${boxHeight}" -lt 20 ]] && boxHeight=20

        boxWidth=$(( termCols - 4 ))
        [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
        [[ "${boxWidth}" -lt 64 ]] && boxWidth=64

        listHeight=$(( boxHeight - 8 ))
        [[ "${listHeight}" -lt 11 ]] && listHeight=11

        local selectedRaw=""
        set +e
        selectedRaw=$("${tuiEngine}" --title "${tabTitle} — Components" \
            --checklist "Toggle kernel subsystems & modules (SPACE to toggle, ENTER to save):" \
            "${boxHeight}" "${boxWidth}" "${listHeight}" \
            "${checklistArgs[@]}" \
            3>&1 1>&2 2>&3)
        local rc=$?
        set -e

        if [[ "${rc}" -ne 0 ]]; then
            return 0
        fi

        local cleanedSelected=" ${selectedRaw//\"/} "
        for entry in "${KERNEL_COMPONENT_DEFS[@]}"; do
            compKey="${entry%%:*}"
            if [[ "${cleanedSelected}" == *" ${compKey} "* ]]; then
                jsonSetRaw "kernel.components.${compKey}" "true"
            else
                jsonSetRaw "kernel.components.${compKey}" "false"
            fi
        done
    else
        while true; do
            initAnsiColors
            printf "\n${cCyan}=== %s — Kernel Modules & Subsystems ===${cReset}\n" "${tabTitle}" >&2
            local idx=1
            local entry compKey i18nKey label stateVal badge
            for entry in "${KERNEL_COMPONENT_DEFS[@]}"; do
                compKey="${entry%%:*}"
                i18nKey="${entry#*:}"
                label=$(i18nGet "${i18nKey}" "${compKey}")
                stateVal=$(jsonGet "kernel.components.${compKey}" "false")
                if [[ "${stateVal}" == "true" ]]; then
                    badge="${cGreen}[ON ]${cReset}"
                else
                    badge="${cDim}[OFF]${cReset}"
                fi
                printf "  ${cYellow}[%2d]${cReset} %b %s\n" "${idx}" "${badge}" "${label}" >&2
                idx=$((idx + 1))
            done
            printf "${cBold}Enter number [1-%d] to toggle, or [B] to go back:${cReset} " "${#KERNEL_COMPONENT_DEFS[@]}" >&2
            local pick=""
            read -r pick
            if [[ "${pick^^}" == "B" || "${pick^^}" == "Q" || -z "${pick}" ]]; then
                break
            elif [[ "${pick}" =~ ^[0-9]+$ ]] && [[ "${pick}" -ge 1 && "${pick}" -le "${#KERNEL_COMPONENT_DEFS[@]}" ]]; then
                entry="${KERNEL_COMPONENT_DEFS[$((pick - 1))]}"
                compKey="${entry%%:*}"
                stateVal=$(jsonGet "kernel.components.${compKey}" "false")
                if [[ "${stateVal}" == "true" ]]; then
                    jsonSetRaw "kernel.components.${compKey}" "false"
                else
                    jsonSetRaw "kernel.components.${compKey}" "true"
                fi
            fi
        done
    fi
}

renderKernelTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secSrc
        local lblSrcType lblSrcUrl lblBranch lblLocalPath lblBootargs

        tabTitle=$(i18nGet "tab.kernel" "Kernel & Modules")
        secSrc=$(i18nGet "section.kernel_src" "Kernel Source")

        lblSrcType=$(i18nGet "field.source_type" "Kernel Source Type")
        lblSrcUrl=$(i18nGet "field.source_url" "Kernel Git / Tarball URL")
        lblBranch=$(i18nGet "field.branch_or_tag" "Branch / Tag / Version")
        lblLocalPath=$(i18nGet "field.local_path" "Local Kernel Directory")
        lblBootargs=$(i18nGet "field.bootargs_extra" "Extra Kernel Bootargs")

        local valSrcType valSrcUrl valBranch valLocalPath valBootargs
        valSrcType=$(jsonGet "kernel.sourceType" "tarball")
        valSrcUrl=$(jsonGet "kernel.sourceUrl" "")
        valBranch=$(jsonGet "kernel.branchOrTag" "")
        valLocalPath=$(jsonGet "kernel.localPath" "")
        valBootargs=$(jsonGet "kernel.bootargsExtra" "")

        local enabledCount=0
        local entry compKey stateVal
        for entry in "${KERNEL_COMPONENT_DEFS[@]}"; do
            compKey="${entry%%:*}"
            stateVal=$(jsonGet "kernel.components.${compKey}" "false")
            [[ "${stateVal}" == "true" ]] && enabledCount=$((enabledCount + 1))
        done

        local choice=""

        if [[ -n "${tuiEngine}" ]]; then
            local termLines termCols boxHeight boxWidth listHeight
            termLines=$(tput lines 2>/dev/null || echo 24)
            termCols=$(tput cols 2>/dev/null || echo 80)

            boxHeight=$(( termLines - 2 ))
            [[ "${boxHeight}" -gt 22 ]] && boxHeight=22
            [[ "${boxHeight}" -lt 18 ]] && boxHeight=18

            boxWidth=$(( termCols - 4 ))
            [[ "${boxWidth}" -gt 78 ]] && boxWidth=78
            [[ "${boxWidth}" -lt 62 ]] && boxWidth=62

            listHeight=$(( boxHeight - 8 ))
            [[ "${listHeight}" -lt 9 ]] && listHeight=9

            set +e
            choice=$("${tuiEngine}" --title "${tabTitle}" \
                --menu "${secSrc}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "1" "${lblSrcType}: [${valSrcType}]" \
                "2" "${lblSrcUrl}: [${valSrcUrl}]" \
                "3" "${lblBranch}: [${valBranch}]" \
                "4" "${lblLocalPath}: [${valLocalPath:-<none>}]" \
                "5" "${lblBootargs}: [${valBootargs}]" \
                "6" "Kernel Modules & Subsystems (${enabledCount}/${#KERNEL_COMPONENT_DEFS[@]} enabled)" \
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
            printf "  ${cDim}-- %s --${cReset}\n" "${secSrc}" >&2
            printf "  ${cYellow}[1]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblSrcType}" "${valSrcType}" >&2
            printf "  ${cYellow}[2]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblSrcUrl}" "${valSrcUrl}" >&2
            printf "  ${cYellow}[3]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblBranch}" "${valBranch}" >&2
            printf "  ${cYellow}[4]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblLocalPath}" "${valLocalPath:-<none>}" >&2
            printf "  ${cYellow}[5]${cReset} %-32s : ${cGreen}%s${cReset}\n" "${lblBootargs}" "${valBootargs}" >&2
            printf "  ${cYellow}[6]${cReset} %-32s : ${cGreen}%d / %d enabled${cReset}\n" "Kernel Modules & Subsystems" "${enabledCount}" "${#KERNEL_COMPONENT_DEFS[@]}" >&2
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
                if newVal=$(promptKernelSourceTypeSelector "${valSrcType}" "${lblSrcType}"); then
                    jsonSetString "kernel.sourceType" "${newVal}"
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "${lblSrcUrl}" "${valSrcUrl}"); then
                    jsonSetString "kernel.sourceUrl" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptTextField "${tabTitle}" "${lblBranch}" "${valBranch}"); then
                    jsonSetString "kernel.branchOrTag" "${newVal}"
                fi
                ;;
            "4")
                if newVal=$(promptTextField "${tabTitle}" "${lblLocalPath}" "${valLocalPath}"); then
                    jsonSetString "kernel.localPath" "${newVal}"
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "${lblBootargs}" "${valBootargs}"); then
                    jsonSetString "kernel.bootargsExtra" "${newVal}"
                fi
                ;;
            "6")
                renderKernelComponentsChecklist "${tabTitle}"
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
