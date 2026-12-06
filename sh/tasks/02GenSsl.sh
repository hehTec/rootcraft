#!/usr/bin/env bash
# ==============================================================================
# RootCraft — Task 02: Generate Local ECDSA P-256 Root CA & SAN TLS Certificate
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

set -euo pipefail

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rootCraftDir="${rootCraftDir:-$(cd "${scriptDir}/../.." && pwd)}"

# shellcheck source=taskCommon.sh
source "${scriptDir}/taskCommon.sh"

buildSanExtensionLine() {
    local sanDnsCsv="$1"
    local sanIpCsv="$2"
    local -a entries=()

    local IFS=','
    local item trimmed
    for item in ${sanDnsCsv}; do
        trimmed="${item#"${item%%[![:space:]]*}"}"
        trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
        [[ -n "${trimmed}" ]] && entries+=("DNS:${trimmed}")
    done

    for item in ${sanIpCsv}; do
        trimmed="${item#"${item%%[![:space:]]*}"}"
        trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
        [[ -n "${trimmed}" ]] && entries+=("IP:${trimmed}")
    done

    if [[ "${#entries[@]}" -eq 0 ]]; then
        entries+=("DNS:localhost" "IP:127.0.0.1")
    fi

    local joined=""
    local idx
    for (( idx=0; idx<${#entries[@]}; idx++ )); do
        if [[ "${idx}" -eq 0 ]]; then
            joined="${entries[${idx}]}"
        else
            joined="${joined},${entries[${idx}]}"
        fi
    done
    printf "%s" "${joined}"
}

main() {
    initTaskWorkspace

    local genCa
    genCa=$(jsonGet "security.generateLocalCa" "true")

    taskLogStep "Task 02: Local Root CA & ECDSA P-256 TLS Certificate Generation"

    if [[ "${genCa}" != "true" ]]; then
        taskLogInfo "security.generateLocalCa is disabled; skipping certificate generation."
        exit 0
    fi

    if ! command -v openssl >/dev/null 2>&1; then
        taskLogError "'openssl' is not installed on host. Install package 'openssl' first."
        exit 1
    fi

    local caCn sanDns sanIp certDays hostname
    caCn=$(jsonGet "security.caCn" "RootCraft Local Root CA")
    sanDns=$(jsonGet "security.certSanDns" "rootcraft.local,localhost")
    sanIp=$(jsonGet "security.certSanIp" "127.0.0.1")
    certDays=$(jsonGet "security.certDays" "825")
    hostname=$(jsonGet "target.hostname" "rootcraft-target")

    local pkiDir="${absBuildDir}/pki"
    local overlaySslDir="${absOverlayDir}/etc/ssl/rootcraft"
    local overlayCaDir="${absOverlayDir}/usr/local/share/ca-certificates"
    mkdir -p "${pkiDir}" "${overlaySslDir}" "${overlayCaDir}"

    local caKey="${pkiDir}/rootcraftCa.key"
    local caCert="${pkiDir}/rootcraftCa.crt"
    local devKey="${pkiDir}/device.key"
    local devCsr="${pkiDir}/device.csr"
    local devCert="${pkiDir}/device.crt"
    local sanExtFile="${pkiDir}/deviceSan.ext"

    if [[ ! -f "${caKey}" || ! -f "${caCert}" ]]; then
        taskLogInfo "Generating ECDSA P-256 Root CA (${caCn})..."
        openssl ecparam -name prime256v1 -genkey -noout -out "${caKey}"
        chmod 600 "${caKey}"
        openssl req -x509 -new -nodes -key "${caKey}" -sha256 -days 3650 \
            -subj "/O=Heh Tec UG/CN=${caCn}" \
            -out "${caCert}"
        taskLogOk "Created Root CA: ${caCert}"
    else
        taskLogInfo "Reusing existing Root CA: ${caCert}"
    fi

    local sanLine
    sanLine=$(buildSanExtensionLine "${sanDns}" "${sanIp}")
    taskLogInfo "Generating device ECDSA P-256 key & SAN cert (${sanLine}, ${certDays} days)..."

    openssl ecparam -name prime256v1 -genkey -noout -out "${devKey}"
    chmod 600 "${devKey}"

    openssl req -new -key "${devKey}" \
        -subj "/O=RootCraft Device/CN=${hostname}" \
        -out "${devCsr}"

    cat > "${sanExtFile}" <<EOF
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth, clientAuth
subjectAltName = ${sanLine}
EOF

    openssl x509 -req -in "${devCsr}" \
        -CA "${caCert}" -CAkey "${caKey}" -CAcreateserial \
        -out "${devCert}" -days "${certDays}" -sha256 \
        -extfile "${sanExtFile}"

    install -m 0644 "${devCert}" "${overlaySslDir}/device.crt"
    install -m 0600 "${devKey}" "${overlaySslDir}/device.key"
    install -m 0644 "${caCert}" "${overlaySslDir}/rootcraftCa.crt"
    install -m 0644 "${caCert}" "${overlayCaDir}/rootcraft-ca.crt"
    cat "${devCert}" "${devKey}" > "${overlaySslDir}/lighttpd.pem"
    chmod 0600 "${overlaySslDir}/lighttpd.pem"

    taskLogOk "Staged TLS certificates into ${overlaySslDir}/"
}

main "$@"
