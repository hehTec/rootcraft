#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later OR Commercial
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt) <hehtec.de@gmail.com>
#
# RootCraft — Diagnostic Integration & Regression Test Suite (Step 0–3)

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
# 2. Localization Assets, Python Models & Step 3 Target Schema
# =============================================================================
printSection "2. i18n Dictionaries, Python Models & Step 3 Target View"

assertFileExists "i18n/en.json"
assertFileExists "i18n/de.json"
assertFileExists "presets/public/defaultAarch64.json"
assertFileExists "presets/public/defaultX86_64.json"
assertFileExists "py/model/i18nModel.py"
assertFileExists "py/model/configModel.py"
assertFileExists "py/view/targetTabView.py"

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
    "tab.build",
    "field.build_dir",
]
for reqKey in requiredKeys:
    assert reqKey in enData, f"Required i18n key missing in en.json: {reqKey}"
    assert reqKey in deData, f"Required i18n key missing in de.json: {reqKey}"

from py.model.i18nModel import I18nModel
from py.model.configModel import ConfigModel
import py.view.targetTabView as targetViewMod

assert hasattr(targetViewMod, "TargetTabView"), "TargetTabView class missing"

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
cfgObj.saveActiveConfig()
assert cfgObj.validate() == [], f"Unexpected validation errors: {cfgObj.validate()}"

cfgObj.setValue("target.buildDir", "")
assert cfgObj.validate(), "Expected validation error for empty target.buildDir"

print("Python I18nModel, ConfigModel & Step 3 TargetTabView checks passed.")
PYEOF
    then
        passTest "Python I18nModel, ConfigModel & TargetTabView verified (EN/DE, target.buildDir, R/W)"
    else
        failTest "Python Step 3 verification failed" "$(tr '\n' ' ' < "${pyDiagOut}")"
    fi
else
    failTest "python3 interpreter not found in PATH"
fi

# =============================================================================
# Summary
# =============================================================================
printSection "Regression Summary"
printf 'Passed: %d | Failed: %d | Skipped: %d\n' "${passCount}" "${failCount}" "${skipCount}"
[ "${failCount}" -eq 0 ]
