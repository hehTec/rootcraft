#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later OR Commercial
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt) <hehtec.de@gmail.com>
#
# RootCraft — Diagnostic Integration & Regression Test Suite (Step 0–2)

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
    "sh/model/jsonIo.sh"
    "sh/model/i18nIo.sh"
    "sh/controller/mainController.sh"
    "sh/view/mainWindow.sh"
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
# 2. Localization Assets & Python Models (I18nModel & ConfigModel)
# =============================================================================
printSection "2. i18n Dictionaries & Python Models (I18nModel & ConfigModel)"

assertFileExists "i18n/en.json"
assertFileExists "i18n/de.json"
assertFileExists "presets/public/defaultAarch64.json"
assertFileExists "presets/public/defaultX86_64.json"
assertFileExists "py/model/i18nModel.py"
assertFileExists "py/model/configModel.py"

if command -v python3 >/dev/null 2>&1; then
    pyDiagOut="${tempDir}/pyModel.out"
    if PYTHONPATH="${repoRoot}" ROOTCRAFT_TEST_TMP="${tempDir}" python3 - <<'PYEOF' >"${pyDiagOut}" 2>&1
import inspect
import json
import os
from pathlib import Path

repoRoot = Path.cwd()
testTmp = Path(os.environ["ROOTCRAFT_TEST_TMP"])

enData = json.loads((repoRoot / "i18n" / "en.json").read_text(encoding="utf-8"))
deData = json.loads((repoRoot / "i18n" / "de.json").read_text(encoding="utf-8"))

assert isinstance(enData, dict) and len(enData) > 0, "i18n/en.json is empty or not an object"
assert isinstance(deData, dict) and len(deData) > 0, "i18n/de.json is empty or not an object"

missingInDe = sorted(set(enData.keys()) - set(deData.keys()))
missingInEn = sorted(set(deData.keys()) - set(enData.keys()))
assert not missingInDe, f"Keys in en.json missing from de.json: {missingInDe}"
assert not missingInEn, f"Keys in de.json missing from en.json: {missingInEn}"

requiredKeys = ["toolbar.check_env", "toolbar.language", "tab.target", "tab.build"]
for reqKey in requiredKeys:
    assert reqKey in enData, f"Required i18n key missing in en.json: {reqKey}"
    assert reqKey in deData, f"Required i18n key missing in de.json: {reqKey}"

from py.model import i18nModel as i18nMod

I18nCls = getattr(i18nMod, "I18nModel", None)
assert I18nCls is not None, "Class I18nModel not found in py/model/i18nModel.py"

sig = inspect.signature(I18nCls.__init__)
initKwargs = {}
for paramName, param in sig.parameters.items():
    if paramName == "self":
        continue
    if paramName in ("projectRoot", "repoRoot", "baseDir"):
        initKwargs[paramName] = repoRoot if param.annotation is Path else str(repoRoot)
    elif paramName in ("i18nDir", "localesDir"):
        initKwargs[paramName] = (repoRoot / "i18n") if param.annotation is Path else str(repoRoot / "i18n")
    elif paramName in ("lang", "locale", "defaultLang", "initialLang"):
        initKwargs[paramName] = "en"

try:
    i18nObj = I18nCls(**initKwargs)
except TypeError:
    i18nObj = I18nCls(repoRoot)

trFn = None
for cand in ("t", "translate", "getText", "get"):
    if hasattr(i18nObj, cand) and callable(getattr(i18nObj, cand)):
        trFn = getattr(i18nObj, cand)
        break
assert trFn is not None, f"No translation lookup method found on I18nModel (dir: {dir(i18nObj)})"

setLangFn = None
for cand in ("setLanguage", "setLocale", "loadLanguage", "switchLanguage", "setLang"):
    if hasattr(i18nObj, cand) and callable(getattr(i18nObj, cand)):
        setLangFn = getattr(i18nObj, cand)
        break
assert setLangFn is not None, f"No language switch method found on I18nModel (dir: {dir(i18nObj)})"

setLangFn("en")
enVal = trFn("tab.target")
assert enVal == enData["tab.target"], f"Expected EN '{enData['tab.target']}', got '{enVal}'"

setLangFn("de")
deVal = trFn("tab.target")
assert deVal == deData["tab.target"], f"Expected DE '{deData['tab.target']}', got '{deVal}'"
assert enVal != deVal, "EN and DE translations for 'tab.target' should differ"

from py.model import configModel as cfgMod

CfgCls = getattr(cfgMod, "ConfigModel", None)
assert CfgCls is not None, "Class ConfigModel not found in py/model/configModel.py"

isolatedActivePath = testTmp / "customActive.json"
cfgSig = inspect.signature(CfgCls.__init__)
cfgKwargs = {}
for paramName, param in cfgSig.parameters.items():
    if paramName == "self":
        continue
    if paramName in ("projectRoot", "repoRoot", "baseDir"):
        cfgKwargs[paramName] = repoRoot if param.annotation is Path else str(repoRoot)
    elif paramName in ("activePath", "configPath", "statePath"):
        cfgKwargs[paramName] = isolatedActivePath if param.annotation is Path else str(isolatedActivePath)
    elif paramName in ("presetsDir", "presetDir"):
        cfgKwargs[paramName] = (repoRoot / "presets" / "public") if param.annotation is Path else str(repoRoot / "presets" / "public")

try:
    cfgObj = CfgCls(**cfgKwargs)
except TypeError:
    cfgObj = CfgCls(repoRoot)

# Redirect activePath to temp dir if attribute exists so repo presets/customActive.json stays untouched
for attrName in ("activePath", "activeConfigPath", "configPath"):
    if hasattr(cfgObj, attrName):
        curVal = getattr(cfgObj, attrName)
        setattr(cfgObj, attrName, isolatedActivePath if isinstance(curVal, Path) else str(isolatedActivePath))

presetFile = repoRoot / "presets" / "public" / "defaultAarch64.json"
if hasattr(cfgObj, "loadPreset"):
    try:
        cfgObj.loadPreset(presetFile)
    except TypeError:
        try:
            cfgObj.loadPreset(str(presetFile))
        except Exception:
            cfgObj.loadPreset("defaultAarch64")

assert hasattr(cfgObj, "getValue") and hasattr(cfgObj, "setValue"), \
    "ConfigModel must expose camelCase getValue() and setValue()"

cfgObj.setValue("testProbe.nestedKey", "rootcraftOk")
readBack = cfgObj.getValue("testProbe.nestedKey")
assert readBack == "rootcraftOk", f"ConfigModel getValue mismatch: expected 'rootcraftOk', got {readBack!r}"

print("Python I18nModel & ConfigModel assertions passed successfully.")
PYEOF
    then
        passTest "Python I18nModel & ConfigModel verified (EN/DE parity, switching, dot-path R/W)"
    else
        failTest "Python I18nModel / ConfigModel verification failed" \
                 "$(tr '\n' ' ' < "${pyDiagOut}")"
    fi
else
    failTest "python3 interpreter not found in PATH"
fi
