#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Lightweight i18n Localization Loader (Python)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import json
import locale
import os
from pathlib import Path
from typing import Dict, List


class I18nModel:
    """Loads i18n/*.json dictionaries with automatic OS locale detection."""

    def __init__(self, projectRoot: Path) -> None:
        self.i18nDir = projectRoot / "i18n"
        self.fallbackLang = "en"
        self.currentLang = self.detectSystemLanguage()
        self.fallbackStrings: Dict[str, str] = self._loadFile(self.fallbackLang)
        self.strings: Dict[str, str] = self._loadFile(self.currentLang)

    def listAvailableLanguages(self) -> List[str]:
        if not self.i18nDir.is_dir():
            return ["en"]
        langs = sorted(p.stem for p in self.i18nDir.glob("*.json"))
        return langs if langs else ["en"]

    def detectSystemLanguage(self) -> str:
        available = self.listAvailableLanguages()
        rawLocale = (
            os.environ.get("LC_ALL")
            or os.environ.get("LC_MESSAGES")
            or os.environ.get("LANG")
            or locale.getdefaultlocale()[0]
            or "en"
        )
        shortCode = rawLocale.split(".")[0].split("_")[0].lower()
        return shortCode if shortCode in available else self.fallbackLang

    def _loadFile(self, langCode: str) -> Dict[str, str]:
        target = self.i18nDir / f"{langCode}.json"
        if not target.is_file():
            return {}
        with target.open("r", encoding="utf-8") as f:
            return json.load(f)

    def setLanguage(self, langCode: str) -> str:
        available = self.listAvailableLanguages()
        chosen = langCode if langCode in available else self.fallbackLang
        self.currentLang = chosen
        self.strings = self._loadFile(chosen)
        return self.currentLang

    def t(self, key: str, default: str | None = None) -> str:
        if key in self.strings:
            return self.strings[key]
        if key in self.fallbackStrings:
            return self.fallbackStrings[key]
        return default if default is not None else key
