#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Main Window View (Python / Tkinter, 7 Tabs + Wizard Nav + i18n)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import re
import tkinter as tk
from tkinter import ttk
from typing import Any, Callable, Dict, List, Tuple

from py.model.i18nModel import I18nModel


TAB_KEYS = (
    ("target", "tab.target"),
    ("kernel", "tab.kernel"),
    ("security", "tab.security"),
    ("network", "tab.network"),
    ("services", "tab.services"),
    ("ide", "tab.ide"),
    ("build", "tab.build"),
)

ANSI_COLOR_TAGS: Dict[str, tuple[str, str]] = {
    "30": ("ansiBlack", "#666666"),
    "31": ("ansiRed", "#f44747"),
    "32": ("ansiGreen", "#6a9955"),
    "33": ("ansiYellow", "#dcdcaa"),
    "34": ("ansiBlue", "#569cd6"),
    "35": ("ansiMagenta", "#c586c0"),
    "36": ("ansiCyan", "#4ec9b0"),
    "37": ("ansiWhite", "#e0e0e0"),
    "91": ("ansiBrightRed", "#ff6b6b"),
    "92": ("ansiBrightGreen", "#89d185"),
    "93": ("ansiBrightYellow", "#ffe58f"),
    "96": ("ansiBrightCyan", "#73daca"),
}

ANSI_PATTERN = re.compile(r"\x1b\[([0-9;]*)m")


class MainWindow:
    """Tkinter Main Window with 7 tabs, Next/Back wizard buttons, ANSI log console, and live i18n."""

    def __init__(
        self,
        root: tk.Tk,
        i18n: I18nModel,
        callbacks: Dict[str, Callable[..., Any]],
    ) -> None:
        self.root = root
        self.i18n = i18n
        self.callbacks = callbacks
        self.tabFrames: Dict[str, ttk.Frame] = {}
        self.tabPlaceholders: Dict[str, ttk.Label] = {}
        self.translatableViews: List[Any] = []

        self._configureWindow()
        self._buildHeaderAndToolbar()
        self._buildNotebook()
        self._buildWizardNavBar()
        self._buildLogConsole()
        self._buildStatusBar()
        self.applyTranslations()

    def _configureWindow(self) -> None:
        self.root.title(self.i18n.t("app.title"))
        self.root.geometry("1060x750")
        self.root.minsize(880, 600)

        self.root.columnconfigure(0, weight=1)
        self.root.rowconfigure(1, weight=3)
        self.root.rowconfigure(3, weight=1)

    def _buildHeaderAndToolbar(self) -> None:
        topContainer = ttk.Frame(self.root, padding=(10, 8))
        topContainer.grid(row=0, column=0, sticky="ew")
        topContainer.columnconfigure(0, weight=1)

        self.subtitleLabel = ttk.Label(
            topContainer,
            text=self.i18n.t("app.subtitle"),
            foreground="#555555",
            font=("Sans", 9),
        )
        self.subtitleLabel.grid(row=0, column=0, sticky="w", pady=(0, 6))

        toolbar = ttk.Frame(topContainer)
        toolbar.grid(row=1, column=0, sticky="ew")
        toolbar.columnconfigure(3, weight=1)

        self.presetLabel = ttk.Label(toolbar, text=f"{self.i18n.t('field.board_preset')}:")
        self.presetLabel.grid(row=0, column=0, padx=(0, 6))

        self.presetVar = tk.StringVar(value="")
        self.presetCombo = ttk.Combobox(
            toolbar,
            textvariable=self.presetVar,
            state="readonly",
            width=26,
        )
        self.presetCombo.grid(row=0, column=1, padx=(0, 6))

        self.loadPresetBtn = ttk.Button(
            toolbar,
            text=self.i18n.t("toolbar.load_preset"),
            command=self._handleLoadPresetClick,
        )
        self.loadPresetBtn.grid(row=0, column=2, padx=(0, 10))

        self.saveConfigBtn = ttk.Button(
            toolbar,
            text=self.i18n.t("toolbar.save_config"),
            command=self.callbacks.get("onSaveConfig"),
        )
        self.saveConfigBtn.grid(row=0, column=3, sticky="w", padx=(0, 6))

        self.checkEnvBtn = ttk.Button(
            toolbar,
            text=self.i18n.t("toolbar.check_env"),
            command=self.callbacks.get("onCheckEnv"),
        )
        self.checkEnvBtn.grid(row=0, column=4, padx=(0, 12))

        self.langLabel = ttk.Label(toolbar, text=f"{self.i18n.t('toolbar.language')}:")
        self.langLabel.grid(row=0, column=5, padx=(0, 4))

        self.langVar = tk.StringVar(value=self.i18n.currentLang)
        self.langCombo = ttk.Combobox(
            toolbar,
            textvariable=self.langVar,
            values=self.i18n.listAvailableLanguages(),
            state="readonly",
            width=6,
        )
        self.langCombo.grid(row=0, column=6)
        self.langCombo.bind("<<ComboboxSelected>>", self._handleLanguageSelected)

    def _buildNotebook(self) -> None:
        container = ttk.Frame(self.root, padding=(10, 0, 10, 4))
        container.grid(row=1, column=0, sticky="nsew")
        container.columnconfigure(0, weight=1)
        container.rowconfigure(0, weight=1)

        self.notebook = ttk.Notebook(container)
        self.notebook.grid(row=0, column=0, sticky="nsew")
        self.notebook.bind("<<NotebookTabChanged>>", self._updateWizardNavButtons)

        for tabKey, i18nKey in TAB_KEYS:
            frame = ttk.Frame(self.notebook, padding=14)
            frame.columnconfigure(0, weight=1)
            self.notebook.add(frame, text=self.i18n.t(i18nKey))
            self.tabFrames[tabKey] = frame

            placeholder = ttk.Label(
                frame,
                text=f"[{self.i18n.t(i18nKey)}]",
                foreground="#555555",
            )
            placeholder.grid(row=0, column=0, sticky="nw")
            self.tabPlaceholders[tabKey] = placeholder

    def _buildWizardNavBar(self) -> None:
        navBar = ttk.Frame(self.root, padding=(10, 2, 10, 6))
        navBar.grid(row=2, column=0, sticky="ew")
        navBar.columnconfigure(1, weight=1)

        self.prevStepBtn = ttk.Button(
            navBar,
            text="< Back",
            command=self.goToPreviousTab,
        )
        self.prevStepBtn.grid(row=0, column=0, sticky="w")

        self.stepIndicatorVar = tk.StringVar(value="Step 1 / 7")
        ttk.Label(
            navBar,
            textvariable=self.stepIndicatorVar,
            anchor="center",
            foreground="#444444",
        ).grid(row=0, column=1, sticky="ew")

        self.nextStepBtn = ttk.Button(
            navBar,
            text="Next >",
            command=self.goToNextTab,
        )
        self.nextStepBtn.grid(row=0, column=2, sticky="e")

    def _buildLogConsole(self) -> None:
        self.logOuter = ttk.LabelFrame(self.root, text="Studio Log Console", padding=(8, 4))
        self.logOuter.grid(row=3, column=0, sticky="nsew", padx=10, pady=(0, 6))
        self.logOuter.columnconfigure(0, weight=1)
        self.logOuter.rowconfigure(0, weight=1)

        self.logText = tk.Text(
            self.logOuter,
            height=8,
            wrap="word",
            state="disabled",
            font=("Monospace", 9),
            background="#181818",
            foreground="#e0e0e0",
        )
        self.logText.grid(row=0, column=0, sticky="nsew")
        self._configureLogColors()

        scrollbar = ttk.Scrollbar(self.logOuter, orient="vertical", command=self.logText.yview)
        scrollbar.grid(row=0, column=1, sticky="ns")
        self.logText.configure(yscrollcommand=scrollbar.set)

    def _configureLogColors(self) -> None:
        for tagName, hexColor in ANSI_COLOR_TAGS.values():
            self.logText.tag_configure(tagName, foreground=hexColor)
        self.logText.tag_configure("ansiBold", font=("Monospace", 9, "bold"))

    def _buildStatusBar(self) -> None:
        statusFrame = ttk.Frame(self.root, padding=(10, 4))
        statusFrame.grid(row=4, column=0, sticky="ew")
        statusFrame.columnconfigure(0, weight=1)

        self.statusVar = tk.StringVar(value=self.i18n.t("toolbar.status_ready"))
        ttk.Label(statusFrame, textvariable=self.statusVar, relief="sunken", anchor="w").grid(
            row=0, column=0, sticky="ew"
        )

    def goToPreviousTab(self) -> None:
        currentIdx = self.notebook.index(self.notebook.select())
        if currentIdx > 0:
            self.notebook.select(currentIdx - 1)

    def goToNextTab(self) -> None:
        currentIdx = self.notebook.index(self.notebook.select())
        totalTabs = len(TAB_KEYS)
        if currentIdx < totalTabs - 1:
            self.notebook.select(currentIdx + 1)

    def _updateWizardNavButtons(self, _event: Any = None) -> None:
        currentIdx = self.notebook.index(self.notebook.select())
        totalTabs = len(TAB_KEYS)
        _, currentI18nKey = TAB_KEYS[currentIdx]
        self.stepIndicatorVar.set(
            f"Step {currentIdx + 1} / {totalTabs} — {self.i18n.t(currentI18nKey)}"
        )
        self.prevStepBtn.configure(state="normal" if currentIdx > 0 else "disabled")
        self.nextStepBtn.configure(state="normal" if currentIdx < totalTabs - 1 else "disabled")

    def registerTranslatableView(self, viewObj: Any) -> None:
        self.translatableViews.append(viewObj)

    def applyTranslations(self) -> None:
        """Refresh all window, toolbar, tab headers, wizard bar, and child views."""
        self.root.title(self.i18n.t("app.title"))
        self.subtitleLabel.configure(text=self.i18n.t("app.subtitle"))

        self.presetLabel.configure(text=f"{self.i18n.t('field.board_preset')}:")
        self.loadPresetBtn.configure(text=self.i18n.t("toolbar.load_preset"))
        self.saveConfigBtn.configure(text=self.i18n.t("toolbar.save_config"))
        self.checkEnvBtn.configure(text=self.i18n.t("toolbar.check_env"))
        self.langLabel.configure(text=f"{self.i18n.t('toolbar.language')}:")

        self.langCombo.configure(values=self.i18n.listAvailableLanguages())
        self.langVar.set(self.i18n.currentLang)

        for idx, (tabKey, i18nKey) in enumerate(TAB_KEYS):
            translatedTab = self.i18n.t(i18nKey)
            self.notebook.tab(idx, text=translatedTab)

            placeholder = self.tabPlaceholders.get(tabKey)
            if placeholder is not None and placeholder.winfo_exists():
                placeholder.configure(text=f"[{translatedTab}]")

        for childView in self.translatableViews:
            if hasattr(childView, "applyTranslations"):
                childView.applyTranslations()

        self._updateWizardNavButtons()
        self.root.update_idletasks()

    def _handleLoadPresetClick(self) -> None:
        selected = self.presetCombo.get() or self.presetVar.get()
        if not selected:
            self.appendLog("[WARN] No preset selected.")
            return

        onLoadPreset = self.callbacks.get("onLoadPreset")
        if callable(onLoadPreset):
            onLoadPreset(selected)

    def _handleLanguageSelected(self, _event: Any = None) -> None:
        selectedLang = self.langCombo.get() or self.langVar.get()
        onLanguageChange = self.callbacks.get("onLanguageChange")
        if callable(onLanguageChange) and selectedLang:
            onLanguageChange(selectedLang)

    def setPublicPresets(self, presetNames: List[str]) -> None:
        self.presetCombo["values"] = presetNames
        if presetNames and not self.presetVar.get():
            self.presetVar.set(presetNames[0])

    def setStatus(self, message: str) -> None:
        self.statusVar.set(message)

    def appendLog(self, message: str) -> None:
        self.logText.configure(state="normal")

        activeTags: List[str] = []
        lastIndex = 0

        for match in ANSI_PATTERN.finditer(message):
            chunk = message[lastIndex : match.start()]
            if chunk:
                self.logText.insert("end", chunk, tuple(activeTags))

            codes = [c for c in match.group(1).split(";") if c]
            if not codes or "0" in codes:
                activeTags.clear()
            for code in codes:
                if code == "1" and "ansiBold" not in activeTags:
                    activeTags.append("ansiBold")
                elif code in ANSI_COLOR_TAGS:
                    activeTags = [t for t in activeTags if t == "ansiBold"]
                    activeTags.append(ANSI_COLOR_TAGS[code][0])

            lastIndex = match.end()

        remainder = message[lastIndex:]
        if remainder:
            self.logText.insert("end", remainder, tuple(activeTags))

        self.logText.insert("end", "\n")
        self.logText.see("end")
        self.logText.configure(state="disabled")

    def showPackageChecklistDialog(
        self, packages: List[Tuple[str, str, bool]]
    ) -> List[str]:
        """Modal checklist dialog for selecting missing Debian packages to install."""
        dialog = tk.Toplevel(self.root)
        dialog.title("RootCraft — Dependency Installer")
        dialog.transient(self.root)
        dialog.grab_set()
        dialog.resizable(False, False)

        container = ttk.Frame(dialog, padding=14)
        container.grid(row=0, column=0, sticky="nsew")

        ttk.Label(
            container,
            text="Select missing Debian packages to install via APT:",
            font=("Sans", 10, "bold"),
        ).grid(row=0, column=0, sticky="w", pady=(0, 8))

        listFrame = ttk.Frame(container, padding=(4, 4))
        listFrame.grid(row=1, column=0, sticky="ew")

        checkVars: List[Tuple[str, tk.BooleanVar]] = []
        for idx, (pkgName, statusLabel, isRequired) in enumerate(packages):
            var = tk.BooleanVar(value=isRequired)
            checkVars.append((pkgName, var))
            cb = ttk.Checkbutton(
                listFrame,
                text=f"{pkgName}  ({statusLabel})",
                variable=var,
            )
            cb.grid(row=idx, column=0, sticky="w", pady=2)

        selectedResult: List[str] = []

        def onInstall() -> None:
            for pkgName, var in checkVars:
                if var.get():
                    selectedResult.append(pkgName)
            dialog.destroy()

        def onCancel() -> None:
            selectedResult.clear()
            dialog.destroy()

        btnRow = ttk.Frame(container, padding=(0, 12, 0, 0))
        btnRow.grid(row=2, column=0, sticky="e")

        ttk.Button(btnRow, text="Install Selected", command=onInstall).grid(
            row=0, column=0, padx=(0, 8)
        )
        ttk.Button(btnRow, text="Cancel", command=onCancel).grid(row=0, column=1)

        dialog.protocol("WM_DELETE_WINDOW", onCancel)
        self.root.wait_window(dialog)
        return selectedResult
