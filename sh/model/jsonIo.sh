#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Symmetric MVC JSON Model & I/O Helper (Shell)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

if [[ -z "${rootCraftDir:-}" ]]; then
    rootCraftDir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fi

presetsDir="${rootCraftDir}/presets"
publicPresetsDir="${presetsDir}/public"
activeConfigFile="${presetsDir}/customActive.json"

ensureJsonTooling() {
    if ! command -v jq >/dev/null 2>&1; then
        printf "[ERROR] 'jq' is required for Shell JSON operations. Run ./scripts/checkEnv.sh\n" >&2
        return 1
    fi
}

ensureActiveConfig() {
    ensureJsonTooling || return 1
    mkdir -p "${publicPresetsDir}"

    if [[ ! -f "${activeConfigFile}" ]]; then
        if [[ -f "${publicPresetsDir}/defaultAarch64.json" ]]; then
            loadPublicPreset "defaultAarch64.json"
        else
            cat > "${activeConfigFile}" <<'EOF'
{
  "meta": {
    "presetName": "Custom Active Configuration",
    "presetId": "customActive",
    "schemaVersion": "1.0.0",
    "author": "Local User",
    "isPublic": false,
    "uiLanguage": ""
  },
  "target": {
    "arch": "aarch64",
    "defconfig": "qemu_aarch64_virt_defconfig",
    "dtb": "",
    "qemuMachine": "virt",
    "hostname": "rootcraft-arm64",
    "buildDir": "build/aarch64",
    "imageName": "rootcraft-aarch64.img",
    "buildJobs": 1
  },
  "kernel": {
    "sourceType": "tarball",
    "sourceUrl": "https://kernel.org",
    "branchOrTag": "6.6.63",
    "localPath": "",
    "bootargsExtra": "console=ttyAMA0 root=/dev/vda rw",
    "components": {
      "preemptRt": false,
      "cpusets": true,
      "noHzFull": false,
      "i2c": true,
      "spi": true,
      "gpioChardev": true,
      "pwm": true,
      "canSocketcan": false,
      "oneWire": false,
      "nftables": true,
      "wireguard": false,
      "vlan8021q": true,
      "usbRndisGadget": false,
      "wifiMac80211": true,
      "squashfsZstd": true,
      "overlayfs": true,
      "ext4": true,
      "f2fs": false,
      "nfsClient": false
    }
  },
  "security": {
    "generateLocalCa": true,
    "caCn": "RootCraft Local Root CA",
    "certSanDns": "rootcraft-arm64.local,localhost",
    "certSanIp": "127.0.0.1,192.168.4.1",
    "certDays": 825
  },
  "network": {
    "wifiApSsid": "RootCraft-AP",
    "wifiApPsk": "ChangeMe1234!",
    "wifiCountry": "DE",
    "enableDropbear": true,
    "sshPort": 22,
    "authorizedKeysPath": "~/.ssh/id_ed25519.pub",
    "motdLogoPng": ""
  },
  "services": {
    "lighttpdTls": true,
    "avahiMdns": true,
    "monitWatchdog": true,
    "firewallNftables": true,
    "gdbserverDev": true
  },
  "ide": {
    "workspaceDir": "build/eclipse-aarch64",
    "projectName": "rootcraft-aarch64-app",
    "cppStandard": "c++20",
    "generator": "Eclipse CDT4 - Ninja",
    "toolchainPrefix": "aarch64-linux-gnu-"
  },
  "qemu": {
    "binary": "qemu-system-aarch64",
    "cpu": "cortex-a53",
    "smpCores": 2,
    "memoryMb": 1024,
    "sshForwardPort": 2222,
    "httpsForwardPort": 8443,
    "extraArgs": "-nographic"
  }
}
EOF
        fi
    fi
}

jsonGet() {
    local dotPath="$1"
    local fallbackVal="${2:-}"
    ensureActiveConfig || return 1

    local result
    result=$(jq -r ".${dotPath} // empty" "${activeConfigFile}")

    if [[ -z "${result}" ]]; then
        printf "%s" "${fallbackVal}"
    else
        printf "%s" "${result}"
    fi
}

jsonSetString() {
    local dotPath="$1"
    local newValue="$2"
    ensureActiveConfig || return 1

    local tmpFile
    tmpFile=$(mktemp "${presetsDir}/.customActive_XXXXXX.tmp")

    if jq --arg path "${dotPath}" --arg val "${newValue}" \
        'setpath($path | split("."); $val) | .meta.isPublic = false' \
        "${activeConfigFile}" > "${tmpFile}"; then
        mv "${tmpFile}" "${activeConfigFile}"
    else
        rm -f "${tmpFile}"
        return 1
    fi
}

jsonSetRaw() {
    local dotPath="$1"
    local rawJsonVal="$2"
    ensureActiveConfig || return 1

    local tmpFile
    tmpFile=$(mktemp "${presetsDir}/.customActive_XXXXXX.tmp")

    if jq --arg path "${dotPath}" --argjson val "${rawJsonVal}" \
        'setpath($path | split("."); $val) | .meta.isPublic = false' \
        "${activeConfigFile}" > "${tmpFile}"; then
        mv "${tmpFile}" "${activeConfigFile}"
    else
        rm -f "${tmpFile}"
        return 1
    fi
}

loadPublicPreset() {
    local presetFilename="$1"
    local sourcePath="${publicPresetsDir}/${presetFilename}"
    ensureJsonTooling || return 1

    if [[ ! -f "${sourcePath}" ]]; then
        printf "[ERROR] Public preset not found: %s\n" "${sourcePath}" >&2
        return 1
    fi

    local prevLang=""
    if [[ -f "${activeConfigFile}" ]]; then
        prevLang=$(jq -r '.meta.uiLanguage // empty' "${activeConfigFile}" 2>/dev/null || true)
    fi

    local tmpFile
    tmpFile=$(mktemp "${presetsDir}/.customActive_XXXXXX.tmp")

    if jq --arg lang "${prevLang}" \
        '.meta.isPublic = false | (if $lang != "" then .meta.uiLanguage = $lang else . end)' \
        "${sourcePath}" > "${tmpFile}"; then
        mv "${tmpFile}" "${activeConfigFile}"
    else
        rm -f "${tmpFile}"
        return 1
    fi
}

listPublicPresets() {
    mkdir -p "${publicPresetsDir}"
    find "${publicPresetsDir}" -maxdepth 1 -type f -name "*.json" -printf "%f\n" | sort
}

validateActiveConfig() {
    ensureActiveConfig || return 1

    if ! jq empty "${activeConfigFile}" >/dev/null 2>&1; then
        printf "[ERROR] Invalid JSON syntax in %s\n" "${activeConfigFile}" >&2
        return 1
    fi

    local arch
    arch=$(jsonGet "target.arch")
    case "${arch}" in
        aarch64|armv7|x86_64|riscv64) ;;
        *)
            printf "[ERROR] Unsupported target.arch: '%s'\n" "${arch}" >&2
            return 1
            ;;
    esac

    local buildDir
    buildDir=$(jsonGet "target.buildDir" "")
    if [[ -z "${buildDir}" ]]; then
        printf "[ERROR] target.buildDir must be a non-empty directory path.\n" >&2
        return 1
    fi

    local memMb
    memMb=$(jsonGet "qemu.memoryMb" "0")
    if ! [[ "${memMb}" =~ ^[0-9]+$ ]] || [[ "${memMb}" -lt 64 ]]; then
        printf "[ERROR] qemu.memoryMb must be an integer >= 64 (got '%s')\n" "${memMb}" >&2
        return 1
    fi

    return 0
}
