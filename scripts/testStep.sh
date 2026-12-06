#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later OR Commercial
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt) <hehtec.de@gmail.com>
#
# RootCraft — Diagnostic Integration & Regression Test Suite (Step 0–6)

set -u

scriptDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repoRoot="$(cd "${scriptDir}/.." && pwd)"
cd "${repoRoot}" || {
    printf '[FATAL] Unable to change directory to repoRoot: %s\n' "${repoRoot}" >&2
    exit 1
}

passCount=0
failCount=0
skipCount=0
tempDir="$(mktemp -d "${TMPDIR:-/tmp}/rootcraftTest.XXXXXX")"

cleanup() {
    rm -rf "${tempDir}"
}
trap cleanup EXIT

printSection() {
    printf '\n========================================================================\n'
    printf ' %s\n' "$1"
    printf '========================================================================\n'
}

passTest() {
    passCount=$((passCount + 1))
    printf '[PASS] %s\n' "$1"
}

failTest() {
    failCount=$((failCount + 1))
    printf '[FAIL] %s\n' "$1" >&2
    if [ -n "${2:-}" ]; then
        printf '       Detail: %s\n' "$2" >&2
    fi
}

skipTest() {
    skipCount=$((skipCount + 1))
    printf '[SKIP] %s\n' "$1"
    if [ -n "${2:-}" ]; then
        printf '       Reason: %s\n' "$2"
    fi
}

assertFileExists() {
    local relPath="$1"
    if [ -f "${repoRoot}/${relPath}" ]; then
        passTest "File exists: ${relPath}"
    else
        failTest "Missing required file: ${relPath}" "Expected at ${repoRoot}/${relPath}"
    fi
}

assertExecutable() {
    local relPath="$1"
    if [ -x "${repoRoot}/${relPath}" ]; then
        passTest "Executable bit set: ${relPath}"
    else
        failTest "File not executable: ${relPath}" "Run: chmod +x ${relPath}"
    fi
}

# =============================================================================
# 1. Repository Structure, Shell Syntax & Environment Validator
# =============================================================================
printSection "1. Shell Syntax & scripts/checkEnv.sh --check"

requiredShellFiles=(
    "rootcraft.sh"
    "scripts/checkEnv.sh"
    "scripts/testStep.sh"
    "sh/utility/ansiColor.sh"
    "sh/model/jsonIo.sh"
    "sh/model/i18nIo.sh"
    "sh/controller/mainController.sh"
    "sh/view/mainWindow.sh"
    "sh/view/targetTabView.sh"
    "sh/view/kernelTabView.sh"
    "sh/view/securityTabView.sh"
    "sh/view/networkTabView.sh"
    "sh/view/servicesTabView.sh"
    "sh/view/ideTabView.sh"
    "sh/view/buildTabView.sh"
    "sh/tasks/taskCommon.sh"
    "sh/tasks/00FetchSources.sh"
    "sh/tasks/01ApplyImage.sh"
    "sh/tasks/01bMenuconfig.sh"
    "sh/tasks/02GenSsl.sh"
    "sh/tasks/03ApplyWifiSsh.sh"
    "sh/tasks/04ApplyServices.sh"
    "sh/tasks/05GenIde.sh"
    "sh/tasks/06BuildImage.sh"
    "sh/tasks/07RunQemu.sh"
)

for relFile in "${requiredShellFiles[@]}"; do
    if [ ! -f "${repoRoot}/${relFile}" ]; then
        failTest "Shell file missing: ${relFile}"
        continue
    fi
    if bash -n "${repoRoot}/${relFile}" 2>"${tempDir}/syntax.err"; then
        passTest "Bash syntax valid: ${relFile}"
    else
        failTest "Bash syntax error in: ${relFile}" "$(tr '\n' ' ' < "${tempDir}/syntax.err")"
    fi
done

assertExecutable "rootcraft.sh"
assertExecutable "rootcraft.py"
assertExecutable "scripts/checkEnv.sh"
assertExecutable "sh/tasks/00FetchSources.sh"
assertExecutable "sh/tasks/01ApplyImage.sh"
assertExecutable "sh/tasks/01bMenuconfig.sh"
assertExecutable "sh/tasks/02GenSsl.sh"
assertExecutable "sh/tasks/03ApplyWifiSsh.sh"
assertExecutable "sh/tasks/04ApplyServices.sh"
assertExecutable "sh/tasks/05GenIde.sh"
assertExecutable "sh/tasks/06BuildImage.sh"
assertExecutable "sh/tasks/07RunQemu.sh"

if [ -f "${repoRoot}/scripts/checkEnv.sh" ]; then
    checkEnvOut="${tempDir}/checkEnv.out"
    bash "${repoRoot}/scripts/checkEnv.sh" --check >"${checkEnvOut}" 2>&1
    checkEnvRc=$?
    if [ "${checkEnvRc}" -eq 0 ] || [ "${checkEnvRc}" -eq 1 ]; then
        passTest "scripts/checkEnv.sh --check executed cleanly (exit code: ${checkEnvRc})"
    else
        failTest "scripts/checkEnv.sh --check crashed (exit code: ${checkEnvRc})" \
                 "$(tail -n 5 "${checkEnvOut}" | tr '\n' ' ')"
    fi
fi

# =============================================================================
# 2. Localization Assets, Python Models & All 7 Symmetric Tab Views (Step 4)
# =============================================================================
printSection "2. i18n Dictionaries, Python Models & Step 4 Symmetric Views"

assertFileExists "i18n/en.json"
assertFileExists "i18n/de.json"
assertFileExists "presets/public/defaultAarch64.json"
assertFileExists "presets/public/defaultX86_64.json"
assertFileExists "py/model/i18nModel.py"
assertFileExists "py/model/configModel.py"
assertFileExists "py/view/targetTabView.py"
assertFileExists "py/view/kernelTabView.py"
assertFileExists "py/view/securityTabView.py"
assertFileExists "py/view/networkTabView.py"
assertFileExists "py/view/servicesTabView.py"
assertFileExists "py/view/ideTabView.py"
assertFileExists "py/view/buildTabView.py"

if command -v python3 >/dev/null 2>&1; then
    pyDiagOut="${tempDir}/pyModel.out"
    if PYTHONPATH="${repoRoot}" ROOTCRAFT_TEST_TMP="${tempDir}" python3 - <<'PYEOF' >"${pyDiagOut}" 2>&1
import json
import os
from pathlib import Path

repoRoot = Path.cwd()
testTmp = Path(os.environ["ROOTCRAFT_TEST_TMP"])

enData = json.loads((repoRoot / "i18n" / "en.json").read_text(encoding="utf-8"))
deData = json.loads((repoRoot / "i18n" / "de.json").read_text(encoding="utf-8"))

assert isinstance(enData, dict) and len(enData) > 0, "i18n/en.json is empty"
assert isinstance(deData, dict) and len(deData) > 0, "i18n/de.json is empty"

missingInDe = sorted(set(enData.keys()) - set(deData.keys()))
missingInEn = sorted(set(deData.keys()) - set(enData.keys()))
assert not missingInDe, f"Keys in en.json missing from de.json: {missingInDe}"
assert not missingInEn, f"Keys in de.json missing from en.json: {missingInEn}"

requiredKeys = [
    "toolbar.check_env",
    "toolbar.language",
    "tab.target",
    "tab.kernel",
    "tab.security",
    "tab.network",
    "tab.services",
    "tab.ide",
    "tab.build",
    "field.build_dir",
]
for reqKey in requiredKeys:
    assert reqKey in enData, f"Required i18n key missing in en.json: {reqKey}"
    assert reqKey in deData, f"Required i18n key missing in de.json: {reqKey}"

from py.model.i18nModel import I18nModel
from py.model.configModel import ConfigModel
import py.view.targetTabView as targetViewMod
import py.view.kernelTabView as kernelViewMod
import py.view.securityTabView as securityViewMod
import py.view.networkTabView as networkViewMod
import py.view.servicesTabView as servicesViewMod
import py.view.ideTabView as ideViewMod
import py.view.buildTabView as buildViewMod

assert hasattr(targetViewMod, "TargetTabView"), "TargetTabView class missing"
assert hasattr(kernelViewMod, "KernelTabView"), "KernelTabView class missing"
assert hasattr(securityViewMod, "SecurityTabView"), "SecurityTabView class missing"
assert hasattr(networkViewMod, "NetworkTabView"), "NetworkTabView class missing"
assert hasattr(servicesViewMod, "ServicesTabView"), "ServicesTabView class missing"
assert hasattr(ideViewMod, "IdeTabView"), "IdeTabView class missing"
assert hasattr(buildViewMod, "BuildTabView"), "BuildTabView class missing"

i18nObj = I18nModel(repoRoot)
i18nObj.setLanguage("en")
enVal = i18nObj.t("tab.target")
assert enVal == enData["tab.target"], f"Expected EN '{enData['tab.target']}', got '{enVal}'"

i18nObj.setLanguage("de")
deVal = i18nObj.t("tab.target")
assert deVal == deData["tab.target"], f"Expected DE '{deData['tab.target']}', got '{deVal}'"
assert enVal != deVal, "EN and DE translations for 'tab.target' should differ"

cfgObj = ConfigModel(repoRoot)
cfgObj.activeConfigPath = testTmp / "customActive.json"

presetFile = repoRoot / "presets" / "public" / "defaultAarch64.json"
cfgObj.loadPreset(presetFile)
assert cfgObj.getValue("target.buildDir") == "build/aarch64", "Missing default target.buildDir"

cfgObj.setValue("target.buildDir", "build/customTarget")
cfgObj.setValue("kernel.components.preemptRt", True)
cfgObj.setValue("security.certDays", 365)
cfgObj.setValue("network.sshPort", 2222)
cfgObj.setValue("services.monitWatchdog", False)
cfgObj.setValue("ide.cppStandard", "c++23")
cfgObj.setValue("qemu.memoryMb", 2048)
cfgObj.saveActiveConfig()
assert cfgObj.validate() == [], f"Unexpected validation errors: {cfgObj.validate()}"

cfgObj.setValue("target.buildDir", "")
assert cfgObj.validate(), "Expected validation error for empty target.buildDir"

print("Python I18nModel, ConfigModel & all 7 Step 4 TabViews verified.")
PYEOF
    then
        passTest "Python I18nModel, ConfigModel & all 7 TabViews verified (EN/DE, schema R/W)"
    else
        failTest "Python Step 4 verification failed" "$(tr '\n' ' ' < "${pyDiagOut}")"
    fi
else
    failTest "python3 interpreter not found in PATH"
fi

# =============================================================================
# 3. Step 5 & Step 6 Backend Worker Scripts + QEMU Smoke-Boot Verification
# =============================================================================
printSection "3. Step 5 & 6 Backend Pipeline Workers + QEMU Smoke-Boot"

if command -v jq >/dev/null 2>&1; then
    sandboxRoot="${tempDir}/sandboxRepo"
    mkdir -p "${sandboxRoot}/presets/public" "${sandboxRoot}/sh" "${sandboxRoot}/.cache/sources"
    cp -r "${repoRoot}/presets/public/"* "${sandboxRoot}/presets/public/"
    cp -r "${repoRoot}/sh/"* "${sandboxRoot}/sh/"

    testBuildDir="${tempDir}/outBuild"
    testIdeDir="${tempDir}/outIde"

    jq --arg bdir "${testBuildDir}" --arg idir "${testIdeDir}" \
        '.target.buildDir = $bdir | .ide.workspaceDir = $idir | .meta.isPublic = false' \
        "${sandboxRoot}/presets/public/defaultAarch64.json" > "${sandboxRoot}/presets/customActive.json"

    # Stage a mock cached kernel tarball to verify offline extraction & build in 00FetchSources/06BuildImage
    mockTarStage="${tempDir}/mockKernelPkg/linux-6.6.63"
    mkdir -p "${mockTarStage}"
    printf "all defconfig:\n\t@true\n" > "${mockTarStage}/Makefile"
    tar -cJf "${sandboxRoot}/.cache/sources/linux-6.6.63.tar.xz" -C "${tempDir}/mockKernelPkg" "linux-6.6.63"

    taskOut="${tempDir}/tasks.out"
    if (
        export rootCraftDir="${sandboxRoot}"
        export ROOTCRAFT_QEMU_SMOKE_TIMEOUT=2
        bash "${sandboxRoot}/sh/tasks/00FetchSources.sh" --dry-run &&
        bash "${sandboxRoot}/sh/tasks/00FetchSources.sh" &&
        bash "${sandboxRoot}/sh/tasks/01ApplyImage.sh" &&
        bash "${sandboxRoot}/sh/tasks/01bMenuconfig.sh" </dev/null &&
        bash "${sandboxRoot}/sh/tasks/02GenSsl.sh" &&
        bash "${sandboxRoot}/sh/tasks/03ApplyWifiSsh.sh" &&
        bash "${sandboxRoot}/sh/tasks/04ApplyServices.sh" &&
        bash "${sandboxRoot}/sh/tasks/05GenIde.sh" &&
        bash "${sandboxRoot}/sh/tasks/06BuildImage.sh" &&
        bash "${sandboxRoot}/sh/tasks/07RunQemu.sh" --smoke-test
    ) >"${taskOut}" 2>&1; then
        passTest "All Step 5 & 6 task scripts (00..07 + QEMU smoke-boot) executed cleanly"
    else
        failTest "Step 5/6 task pipeline failed" "$(tail -n 12 "${taskOut}" | tr '\n' ' ')"
    fi

    expectedArtifacts=(
        "${testBuildDir}/linux/Makefile"
        "${testBuildDir}/generated/rootcraftKernel.fragment"
        "${testBuildDir}/generated/rootcraftBuildroot.fragment"
        "${testBuildDir}/generated/rootcraftServices.fragment"
        "${testBuildDir}/pki/rootcraftCa.crt"
        "${testBuildDir}/pki/device.crt"
        "${testBuildDir}/rootfsOverlay/etc/ssl/rootcraft/lighttpd.pem"
        "${testBuildDir}/rootfsOverlay/etc/hostapd/hostapd.conf"
        "${testBuildDir}/rootfsOverlay/etc/default/dropbear"
        "${testBuildDir}/rootfsOverlay/etc/motd"
        "${testBuildDir}/rootfsOverlay/etc/lighttpd/lighttpd.conf"
        "${testBuildDir}/rootfsOverlay/etc/avahi/avahi-daemon.conf"
        "${testBuildDir}/rootfsOverlay/etc/monitrc"
        "${testBuildDir}/rootfsOverlay/etc/nftables.conf"
        "${testBuildDir}/launchQemu.sh"
        "${testIdeDir}/CMakeLists.txt"
        "${testIdeDir}/src/main.cpp"
        "${testIdeDir}/toolchain.cmake"
    )

    missingArtifacts=()
    for artifact in "${expectedArtifacts[@]}"; do
        if [ ! -f "${artifact}" ]; then
            missingArtifacts+=("${artifact}")
        fi
    done

    if [ "${#missingArtifacts[@]}" -eq 0 ]; then
        passTest "All 18 Step 5 & 6 generated source, PKI, overlay, IDE & QEMU artifacts verified"
    else
        failTest "Missing expected Step 5/6 artifacts" "${missingArtifacts[*]}"
    fi
else
    skipTest "Step 5/6 worker script test skipped" "jq not installed"
fi

# =============================================================================
# Summary
# =============================================================================
printSection "Regression Summary"
printf 'Passed: %d | Failed: %d | Skipped: %d\n' "${passCount}" "${failCount}" "${skipCount}"
[ "${failCount}" -eq 0 ]
