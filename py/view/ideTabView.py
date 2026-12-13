#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 6 View: Eclipse CDT4 IDE (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

from pathlib import Path
import tkinter as tk
from tkinter import filedialog, ttk
from typing import Any, Dict

from py.model.configModel import SUPPORTED_CPP_STANDARDS
from py.model.i18nModel import I18nModel

SUPPORTED_GENERATORS = (
    "Eclipse CDT4 - Ninja",
    "Eclipse CDT4 - Unix Makefiles",
    "Ninja",
    "Unix Makefiles",
)


class IdeTabView:
    """Renders and binds Tab 6 (Eclipse CDT4 IDE) fields to ide.* JSON keys."""

    def __init__(self, parent: ttk.Frame, i18n: I18nModel) -> None:
        self.parent = parent
        self.i18n = i18n
        self.projectRoot = Path(__file__).resolve().parents[2]

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)

        self._initVariables()
        self._buildIdeGroup()
        self.applyTranslations()

    def _initVariables(self) -> None:
        self.workspaceDirVar = tk.StringVar(value="build/eclipse-aarch64")
        self.projectNameVar = tk.StringVar(value="rootcraft-aarch64-app")
        self.cppStandardVar = tk.StringVar(value="c++20")
        self.generatorVar = tk.StringVar(value="Eclipse CDT4 - Ninja")
        self.toolchainPrefixVar = tk.StringVar(value="aarch64-linux-gnu-")

    def _buildIdeGroup(self) -> None:
        self.ideGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.ide"),
            padding=14,
        )
        self.ideGroup.grid(row=0, column=0, sticky="nsew", pady=(0, 8))
        self.ideGroup.columnconfigure(1, weight=1)

        self.workspaceDirLabel = ttk.Label(self.ideGroup, text="")
        self.workspaceDirLabel.grid(row=0, column=0, sticky="w", pady=4, padx=(0, 10))

        wsRow = ttk.Frame(self.ideGroup)
        wsRow.grid(row=0, column=1, sticky="ew", pady=4)
        wsRow.columnconfigure(0, weight=1)
        ttk.Entry(wsRow, textvariable=self.workspaceDirVar).grid(
            row=0, column=0, sticky="ew"
        )
        ttk.Button(
            wsRow,
            text="Browse...",
            command=self._handleBrowseWorkspaceDir,
        ).grid(row=0, column=1, padx=(6, 0))

        self.projectNameLabel = ttk.Label(self.ideGroup, text="")
        self.projectNameLabel.grid(row=1, column=0, sticky="w", pady=4, padx=(0, 10))
        ttk.Entry(self.ideGroup, textvariable=self.projectNameVar).grid(
            row=1, column=1, sticky="ew", pady=4
        )

        self.cppStandardLabel = ttk.Label(self.ideGroup, text="")
        self.cppStandardLabel.grid(row=2, column=0, sticky="w", pady=4, padx=(0, 10))
        self.cppStandardCombo = ttk.Combobox(
            self.ideGroup,
            textvariable=self.cppStandardVar,
            values=list(SUPPORTED_CPP_STANDARDS),
            state="readonly",
            width=14,
        )
        self.cppStandardCombo.grid(row=2, column=1, sticky="w", pady=4)

        self.generatorLabel = ttk.Label(self.ideGroup, text="")
        self.generatorLabel.grid(row=3, column=0, sticky="w", pady=4, padx=(0, 10))
        self.generatorCombo = ttk.Combobox(
            self.ideGroup,
            textvariable=self.generatorVar,
            values=list(SUPPORTED_GENERATORS),
            width=30,
        )
        self.generatorCombo.grid(row=3, column=1, sticky="ew", pady=4)

        self.toolchainPrefixLabel = ttk.Label(self.ideGroup, text="")
        self.toolchainPrefixLabel.grid(row=4, column=0, sticky="w", pady=4, padx=(0, 10))
        ttk.Entry(self.ideGroup, textvariable=self.toolchainPrefixVar).grid(
            row=4, column=1, sticky="ew", pady=4
        )

    def _handleBrowseWorkspaceDir(self) -> None:
        currentStr = self.workspaceDirVar.get().strip()
        initialPath = Path(currentStr) if currentStr else (self.projectRoot / "build")
        if not initialPath.is_absolute():
            initialPath = self.projectRoot / initialPath
        if not initialPath.exists():
            initialPath = self.projectRoot

        selectedDir = filedialog.askdirectory(
            parent=self.parent,
            title=self.i18n.t("field.workspace_dir"),
            initialdir=str(initialPath),
        )
        if not selectedDir:
            return

        selectedPath = Path(selectedDir)
        try:
            relPath = selectedPath.relative_to(self.projectRoot)
            self.workspaceDirVar.set(relPath.as_posix() if str(relPath) != "." else ".")
        except ValueError:
            self.workspaceDirVar.set(str(selectedPath))

    def applyTranslations(self) -> None:
        """Update all section and field labels to active i18n language."""
        self.ideGroup.configure(text=self.i18n.t("section.ide"))
        self.workspaceDirLabel.configure(text=f"{self.i18n.t('field.workspace_dir')}:")
        self.projectNameLabel.configure(text=f"{self.i18n.t('field.project_name')}:")
        self.cppStandardLabel.configure(text=f"{self.i18n.t('field.cpp_standard')}:")
        self.generatorLabel.configure(text=f"{self.i18n.t('field.generator')}:")
        self.toolchainPrefixLabel.configure(text=f"{self.i18n.t('field.toolchain_prefix')}:")

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 6 widgets from active configuration dictionary."""
        ide = configData.get("ide", {})
        self.workspaceDirVar.set(str(ide.get("workspaceDir", "build/eclipse-aarch64")))
        self.projectNameVar.set(str(ide.get("projectName", "rootcraft-aarch64-app")))
        self.cppStandardVar.set(str(ide.get("cppStandard", "c++20")))
        self.generatorVar.set(str(ide.get("generator", "Eclipse CDT4 - Ninja")))
        self.toolchainPrefixVar.set(str(ide.get("toolchainPrefix", "")))

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for ide.* fields."""
        return {
            "ide.workspaceDir": self.workspaceDirVar.get().strip(),
            "ide.projectName": self.projectNameVar.get().strip(),
            "ide.cppStandard": self.cppStandardVar.get().strip(),
            "ide.generator": self.generatorVar.get().strip(),
            "ide.toolchainPrefix": self.toolchainPrefixVar.get().strip(),
        }
