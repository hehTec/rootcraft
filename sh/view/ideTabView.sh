#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Tab 6 View: Eclipse CDT4 IDE (Shell TUI & Colored CLI)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

# shellcheck source=../utility/ansiColor.sh
source "${rootCraftDir}/sh/utility/ansiColor.sh"

promptCppStandardSelector() {
    local currentStd="$1"
    local title="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "${title}" \
            --menu "Current: ${currentStd}" 14 56 4 \
            "c++17" "ISO C++17 Standard" \
            "c++20" "ISO C++20 Standard (Recommended)" \
            "c++23" "ISO C++23 Standard" \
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
        printf "\n${cCyan}=== %s (current: %s) ===${cReset}\n" "${title}" "${currentStd}" >&2
        printf "  ${cYellow}[1]${cReset} c++17\n" >&2
        printf "  ${cYellow}[2]${cReset} c++20\n" >&2
        printf "  ${cYellow}[3]${cReset} c++23\n" >&2
        printf "${cBold}Select C++ standard [1-3] or Enter to keep:${cReset} " >&2
        local pick=""
        read -r pick
        case "${pick}" in
            1|c++17|C++17) printf "c++17"; return 0 ;;
            2|c++20|C++20) printf "c++20"; return 0 ;;
            3|c++23|C++23) printf "c++23"; return 0 ;;
            *) return 1 ;;
        esac
    fi
}

promptGeneratorSelector() {
    local currentGen="$1"
    local title="$2"
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    if [[ -n "${tuiEngine}" ]]; then
        local chosen=""
        set +e
        chosen=$("${tuiEngine}" --title "${title}" \
            --menu "Current: ${currentGen}" 15 66 5 \
            "Eclipse CDT4 - Ninja"          "Eclipse CDT4 project with Ninja build" \
            "Eclipse CDT4 - Unix Makefiles" "Eclipse CDT4 project with GNU Make" \
            "Ninja"                         "Plain Ninja build files" \
            "Unix Makefiles"                "Plain GNU Makefiles" \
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
        printf "\n${cCyan}=== %s (current: %s) ===${cReset}\n" "${title}" "${currentGen}" >&2
        printf "  ${cYellow}[1]${cReset} Eclipse CDT4 - Ninja\n" >&2
        printf "  ${cYellow}[2]${cReset} Eclipse CDT4 - Unix Makefiles\n" >&2
        printf "  ${cYellow}[3]${cReset} Ninja\n" >&2
        printf "  ${cYellow}[4]${cReset} Unix Makefiles\n" >&2
        printf "${cBold}Select generator [1-4] or Enter to keep:${cReset} " >&2
        local pick=""
        read -r pick
        case "${pick}" in
            1) printf "Eclipse CDT4 - Ninja"; return 0 ;;
            2) printf "Eclipse CDT4 - Unix Makefiles"; return 0 ;;
            3) printf "Ninja"; return 0 ;;
            4) printf "Unix Makefiles"; return 0 ;;
            *) return 1 ;;
        esac
    fi
}

renderIdeTabView() {
    local tuiEngine
    tuiEngine=$(detectTuiEngine)

    while true; do
        local tabTitle secIde
        local lblWsDir lblProjName lblCppStd lblGenerator lblToolchain

        tabTitle=$(i18nGet "tab.ide" "Eclipse CDT4 IDE")
        secIde=$(i18nGet "section.ide" "Eclipse CDT4 + Ninja Cross-Project")

        lblWsDir=$(i18nGet "field.workspace_dir" "C++ Project Directory")
        lblProjName=$(i18nGet "field.project_name" "CMake / Eclipse Project Name")
        lblCppStd=$(i18nGet "field.cpp_standard" "C++ Standard")
        lblGenerator=$(i18nGet "field.generator" "CMake Generator")
        lblToolchain=$(i18nGet "field.toolchain_prefix" "Cross-Toolchain Prefix")

        local valWsDir valProjName valCppStd valGenerator valToolchain
        valWsDir=$(jsonGet "ide.workspaceDir" "build/eclipse-aarch64")
        valProjName=$(jsonGet "ide.projectName" "rootcraft-aarch64-app")
        valCppStd=$(jsonGet "ide.cppStandard" "c++20")
        valGenerator=$(jsonGet "ide.generator" "Eclipse CDT4 - Ninja")
        valToolchain=$(jsonGet "ide.toolchainPrefix" "")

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
                --menu "${secIde}" \
                "${boxHeight}" "${boxWidth}" "${listHeight}" \
                "1" "${lblWsDir}: [${valWsDir}]" \
                "2" "${lblProjName}: [${valProjName}]" \
                "3" "${lblCppStd}: [${valCppStd}]" \
                "4" "${lblGenerator}: [${valGenerator}]" \
                "5" "${lblToolchain}: [${valToolchain:-<native>}]" \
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
            printf "  ${cDim}-- %s --${cReset}\n" "${secIde}" >&2
            printf "  ${cYellow}[1]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblWsDir}" "${valWsDir}" >&2
            printf "  ${cYellow}[2]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblProjName}" "${valProjName}" >&2
            printf "  ${cYellow}[3]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblCppStd}" "${valCppStd}" >&2
            printf "  ${cYellow}[4]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblGenerator}" "${valGenerator}" >&2
            printf "  ${cYellow}[5]${cReset} %-34s : ${cGreen}%s${cReset}\n" "${lblToolchain}" "${valToolchain:-<native>}" >&2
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
                if newVal=$(promptTextField "${tabTitle}" "${lblWsDir}" "${valWsDir}"); then
                    jsonSetString "ide.workspaceDir" "${newVal}"
                fi
                ;;
            "2")
                if newVal=$(promptTextField "${tabTitle}" "${lblProjName}" "${valProjName}"); then
                    jsonSetString "ide.projectName" "${newVal}"
                fi
                ;;
            "3")
                if newVal=$(promptCppStandardSelector "${valCppStd}" "${lblCppStd}"); then
                    jsonSetString "ide.cppStandard" "${newVal}"
                fi
                ;;
            "4")
                if newVal=$(promptGeneratorSelector "${valGenerator}" "${lblGenerator}"); then
                    jsonSetString "ide.generator" "${newVal}"
                fi
                ;;
            "5")
                if newVal=$(promptTextField "${tabTitle}" "${lblToolchain}" "${valToolchain}"); then
                    jsonSetString "ide.toolchainPrefix" "${newVal}"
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
