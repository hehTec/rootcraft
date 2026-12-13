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

sanitizeCaSlug() {
    local rawCn="$1"
    local slug
    slug=$(printf "%s" "${rawCn}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')
    if [[ -z "${slug}" ]]; then
        printf "rootcraft-ca"
    else
        printf "%s" "${slug}"
    fi
}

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

formatSubjectDn() {
    local orgName="$1"
    local commonName="$2"
    if [[ -n "${orgName}" ]]; then
        printf "/O=%s/CN=%s" "${orgName}" "${commonName}"
    else
        printf "/CN=%s" "${commonName}"
    fi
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

    local orgName deviceName caCn caBasicConstraints sanDns sanIp certDays hostname caSlug
    hostname=$(jsonGet "target.hostname" "rootcraft-target")
    orgName=$(jsonGet "security.orgName" "RootCraft Local Organization")
    deviceName=$(jsonGet "security.deviceName" "")
    [[ -z "${deviceName}" ]] && deviceName="${hostname}"
    caCn=$(jsonGet "security.caCn" "RootCraft Local Root CA")
    caBasicConstraints=$(jsonGet "security.caBasicConstraints" "CA:TRUE,pathlen:0")
    [[ -z "${caBasicConstraints}" ]] && caBasicConstraints="CA:TRUE"
    sanDns=$(jsonGet "security.certSanDns" "rootcraft.local,localhost")
    sanIp=$(jsonGet "security.certSanIp" "127.0.0.1")
    certDays=$(jsonGet "security.certDays" "825")
    caSlug=$(sanitizeCaSlug "${caCn}")

    local effectiveDays="${certDays}"
    if [[ "${certDays}" =~ ^-?[0-9]+$ ]] && [[ "${certDays}" -le 0 ]]; then
        effectiveDays="365000"
        taskLogInfo "Certificate validity set to 0 (open-ended / maximum duration: ${effectiveDays} days)."
    fi

    local pkiDir="${absBuildDir}/pki"
    local overlaySslDir="${absOverlayDir}/etc/ssl/rootcraft"
    local overlayCaDir="${absOverlayDir}/usr/local/share/ca-certificates"
    mkdir -p "${pkiDir}" "${overlaySslDir}" "${overlayCaDir}"

    local caKey="${pkiDir}/${caSlug}.key"
    local caCert="${pkiDir}/${caSlug}.crt"
    local caMetaFile="${pkiDir}/${caSlug}.meta"
    local caReqConf="${pkiDir}/caReq.cnf"
    local devKey="${pkiDir}/device.key"
    local devCsr="${pkiDir}/device.csr"
    local devCert="${pkiDir}/device.crt"
    local sanExtFile="${pkiDir}/deviceSan.ext"

    local caSubject devSubject
    caSubject=$(formatSubjectDn "${orgName}" "${caCn}")
    devSubject=$(formatSubjectDn "${orgName}" "${deviceName}")
    local desiredMeta="${caSubject}|${caBasicConstraints}|${effectiveDays}"

    cat > "${caReqConf}" <<EOF
[ req ]
distinguished_name = req_distinguished_name
x509_extensions = v3_ca
prompt = no

[ req_distinguished_name ]
CN = ${caCn}

[ v3_ca ]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, ${caBasicConstraints}
keyUsage = critical, digitalSignature, cRLSign, keyCertSign
EOF

    local currentMeta=""
    [[ -f "${caMetaFile}" ]] && currentMeta=$(cat "${caMetaFile}" 2>/dev/null || true)

    if [[ ! -f "${caKey}" || ! -f "${caCert}" || "${currentMeta}" != "${desiredMeta}" ]]; then
        taskLogInfo "Generating ECDSA P-256 Root CA (${caSubject}, ${caBasicConstraints})..."
        openssl ecparam -name prime256v1 -genkey -noout -out "${caKey}"
        chmod 600 "${caKey}"
        openssl req -x509 -new -nodes -key "${caKey}" -sha256 -days "${effectiveDays}" \
            -subj "${caSubject}" \
            -config "${caReqConf}" -extensions v3_ca \
            -out "${caCert}"
        printf "%s\n" "${desiredMeta}" > "${caMetaFile}"
        taskLogOk "Created Root CA: ${caCert}"
    else
        taskLogInfo "Reusing existing Root CA: ${caCert}"
    fi

    if [[ "${caCert}" != "${pkiDir}/rootcraftCa.crt" ]]; then
        install -m 0644 "${caCert}" "${pkiDir}/rootcraftCa.crt"
        install -m 0600 "${caKey}" "${pkiDir}/rootcraftCa.key"
    fi

    local sanLine
    sanLine=$(buildSanExtensionLine "${sanDns}" "${sanIp}")
    taskLogInfo "Generating device ECDSA P-256 key & SAN cert (${devSubject} | ${sanLine}, ${effectiveDays} days)..."

    openssl ecparam -name prime256v1 -genkey -noout -out "${devKey}"
    chmod 600 "${devKey}"

    openssl req -new -key "${devKey}" \
        -subj "${devSubject}" \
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
        -out "${devCert}" -days "${effectiveDays}" -sha256 \
        -extfile "${sanExtFile}"

    install -m 0644 "${devCert}" "${overlaySslDir}/device.crt"
    install -m 0600 "${devKey}" "${overlaySslDir}/device.key"
    install -m 0644 "${caCert}" "${overlaySslDir}/${caSlug}.crt"
    install -m 0644 "${caCert}" "${overlaySslDir}/rootcraftCa.crt"
    install -m 0644 "${caCert}" "${overlayCaDir}/${caSlug}.crt"
    cat "${devCert}" "${devKey}" > "${overlaySslDir}/lighttpd.pem"
    chmod 0600 "${overlaySslDir}/lighttpd.pem"

    taskLogOk "Staged TLS certificates into ${overlaySslDir}/ (CA: ${caSlug}.crt)"
}

main "$@"
