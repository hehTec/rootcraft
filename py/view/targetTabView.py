#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 1 View: Target & Image (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

from pathlib import Path
import tkinter as tk
from tkinter import filedialog, ttk
from typing import Any, Callable, Dict, Optional

from py.model.configModel import SUPPORTED_ARCHS
from py.model.i18nModel import I18nModel

ARCH_DEFAULTS: Dict[str, Dict[str, str]] = {
    "aarch64": {
        "defconfig": "qemu_aarch64_virt_defconfig",
        "dtb": "",
        "qemuMachine": "virt",
        "hostname": "rootcraft-arm64",
        "buildDir": "build/aarch64",
        "imageName": "rootcraft-aarch64.img",
    },
    "armv7": {
        "defconfig": "qemu_arm_vexpress_defconfig",
        "dtb": "vexpress-v2p-ca9.dtb",
        "qemuMachine": "vexpress-a9",
        "hostname": "rootcraft-armv7",
        "buildDir": "build/armv7",
        "imageName": "rootcraft-armv7.img",
    },
    "x86_64": {
        "defconfig": "qemu_x86_64_defconfig",
        "dtb": "",
        "qemuMachine": "q35",
        "hostname": "rootcraft-x86",
        "buildDir": "build/x86_64",
        "imageName": "rootcraft-x86_64.img",
    },
    "riscv64": {
        "defconfig": "qemu_riscv64_virt_defconfig",
        "dtb": "",
        "qemuMachine": "virt",
        "hostname": "rootcraft-riscv64",
        "buildDir": "build/riscv64",
        "imageName": "rootcraft-riscv64.img",
    },
}


class TargetTabView:
    """Renders and binds Tab 1 (Target & Image) fields to target.* JSON keys."""

    def __init__(
        self,
        parent: ttk.Frame,
        i18n: I18nModel,
        onApplyArchDefaults: Optional[Callable[[str], None]] = None,
    ) -> None:
        self.parent = parent
        self.i18n = i18n
        self.onApplyArchDefaults = onApplyArchDefaults
        self.projectRoot = Path(__file__).resolve().parents[2]

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)
        self.parent.columnconfigure(1, weight=1)

        self._initVariables()
        self._buildBoardGroup()
        self._buildOutputGroup()
        self.applyTranslations()

    def _initVariables(self) -> None:
        self.archVar = tk.StringVar(value="aarch64")
        self.defconfigVar = tk.StringVar()
        self.dtbVar = tk.StringVar()
        self.qemuMachineVar = tk.StringVar()
        self.hostnameVar = tk.StringVar()
        self.buildDirVar = tk.StringVar(value="build/aarch64")
        self.imageNameVar = tk.StringVar()
        self.buildJobsVar = tk.StringVar(value="1")

    def _buildBoardGroup(self) -> None:
        self.boardGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.board"),
            padding=12,
        )
        self.boardGroup.grid(row=0, column=0, sticky="nsew", padx=(0, 8), pady=(0, 8))
        self.boardGroup.columnconfigure(1, weight=1)

        self.archLabel = ttk.Label(self.boardGroup, text="")
        self.archLabel.grid(row=0, column=0, sticky="w", pady=4, padx=(0, 8))

        archRow = ttk.Frame(self.boardGroup)
        archRow.grid(row=0, column=1, sticky="ew", pady=4)
        archRow.columnconfigure(0, weight=1)

        self.archCombo = ttk.Combobox(
            archRow,
            textvariable=self.archVar,
            values=list(SUPPORTED_ARCHS),
            state="readonly",
            width=14,
        )
        self.archCombo.grid(row=0, column=0, sticky="ew")

        self.applyDefaultsBtn = ttk.Button(
            archRow,
            text="Apply Arch Defaults",
            command=self._handleApplyArchDefaults,
        )
        self.applyDefaultsBtn.grid(row=0, column=1, padx=(6, 0))

        self.defconfigLabel = ttk.Label(self.boardGroup, text="")
        self.defconfigLabel.grid(row=1, column=0, sticky="w", pady=4, padx=(0, 8))
        ttk.Entry(self.boardGroup, textvariable=self.defconfigVar).grid(
            row=1, column=1, sticky="ew", pady=4
        )

        self.dtbLabel = ttk.Label(self.boardGroup, text="")
        self.dtbLabel.grid(row=2, column=0, sticky="w", pady=4, padx=(0, 8))
        ttk.Entry(self.boardGroup, textvariable=self.dtbVar).grid(
            row=2, column=1, sticky="ew", pady=4
        )

        self.qemuMachineLabel = ttk.Label(self.boardGroup, text="")
        self.qemuMachineLabel.grid(row=3, column=0, sticky="w", pady=4, padx=(0, 8))
        ttk.Entry(self.boardGroup, textvariable=self.qemuMachineVar).grid(
            row=3, column=1, sticky="ew", pady=4
        )

    def _buildOutputGroup(self) -> None:
        self.outputGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.output"),
            padding=12,
        )
        self.outputGroup.grid(row=0, column=1, sticky="nsew", padx=(8, 0), pady=(0, 8))
        self.outputGroup.columnconfigure(1, weight=1)

        self.hostnameLabel = ttk.Label(self.outputGroup, text="")
        self.hostnameLabel.grid(row=0, column=0, sticky="w", pady=4, padx=(0, 8))
        ttk.Entry(self.outputGroup, textvariable=self.hostnameVar).grid(
            row=0, column=1, sticky="ew", pady=4
        )

        self.buildDirLabel = ttk.Label(self.outputGroup, text="")
        self.buildDirLabel.grid(row=1, column=0, sticky="w", pady=4, padx=(0, 8))

        buildDirRow = ttk.Frame(self.outputGroup)
        buildDirRow.grid(row=1, column=1, sticky="ew", pady=4)
        buildDirRow.columnconfigure(0, weight=1)

        ttk.Entry(buildDirRow, textvariable=self.buildDirVar).grid(
            row=0, column=0, sticky="ew"
        )
        self.browseBuildDirBtn = ttk.Button(
            buildDirRow,
            text="Browse...",
            command=self._handleBrowseBuildDir,
        )
        self.browseBuildDirBtn.grid(row=0, column=1, padx=(6, 0))

        self.imageNameLabel = ttk.Label(self.outputGroup, text="")
        self.imageNameLabel.grid(row=2, column=0, sticky="w", pady=4, padx=(0, 8))
        ttk.Entry(self.outputGroup, textvariable=self.imageNameVar).grid(
            row=2, column=1, sticky="ew", pady=4
        )

        self.buildJobsLabel = ttk.Label(self.outputGroup, text="")
        self.buildJobsLabel.grid(row=3, column=0, sticky="w", pady=4, padx=(0, 8))
        self.buildJobsSpin = ttk.Spinbox(
            self.outputGroup,
            from_=1,
            to=64,
            textvariable=self.buildJobsVar,
            width=8,
        )
        self.buildJobsSpin.grid(row=3, column=1, sticky="w", pady=4)

    def _handleBrowseBuildDir(self) -> None:
        currentStr = self.buildDirVar.get().strip()
        initialPath = Path(currentStr) if currentStr else (self.projectRoot / "build")
        if not initialPath.is_absolute():
            initialPath = self.projectRoot / initialPath
        if not initialPath.exists():
            initialPath = self.projectRoot

        selectedDir = filedialog.askdirectory(
            parent=self.parent,
            title=self.i18n.t("field.build_dir"),
            initialdir=str(initialPath),
        )
        if not selectedDir:
            return

        selectedPath = Path(selectedDir)
        try:
            relPath = selectedPath.relative_to(self.projectRoot)
            self.buildDirVar.set(relPath.as_posix() if str(relPath) != "." else ".")
        except ValueError:
            self.buildDirVar.set(str(selectedPath))

    def applyTranslations(self) -> None:
        """Update all section and field labels to the active i18n language."""
        self.boardGroup.configure(text=self.i18n.t("section.board"))
        self.outputGroup.configure(text=self.i18n.t("section.output"))

        self.archLabel.configure(text=f"{self.i18n.t('field.arch')}:")
        self.defconfigLabel.configure(text=f"{self.i18n.t('field.defconfig')}:")
        self.dtbLabel.configure(text=f"{self.i18n.t('field.dtb')}:")
        self.qemuMachineLabel.configure(text=f"{self.i18n.t('field.qemu_machine')}:")

        self.hostnameLabel.configure(text=f"{self.i18n.t('field.hostname')}:")
        self.buildDirLabel.configure(text=f"{self.i18n.t('field.build_dir')}:")
        self.imageNameLabel.configure(text=f"{self.i18n.t('field.image_name')}:")
        self.buildJobsLabel.configure(text=f"{self.i18n.t('field.build_jobs')}:")

    def _handleApplyArchDefaults(self) -> None:
        arch = self.archVar.get().strip()
        defaults = ARCH_DEFAULTS.get(arch)
        if defaults:
            self.defconfigVar.set(defaults["defconfig"])
            self.dtbVar.set(defaults["dtb"])
            self.qemuMachineVar.set(defaults["qemuMachine"])
            self.hostnameVar.set(defaults["hostname"])
            self.buildDirVar.set(defaults["buildDir"])
            self.imageNameVar.set(defaults["imageName"])
        if callable(self.onApplyArchDefaults):
            self.onApplyArchDefaults(arch)

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 1 widgets from active configuration dictionary."""
        target = configData.get("target", {})
        self.archVar.set(str(target.get("arch", "aarch64")))
        self.defconfigVar.set(str(target.get("defconfig", "")))
        self.dtbVar.set(str(target.get("dtb", "")))
        self.qemuMachineVar.set(str(target.get("qemuMachine", "")))
        self.hostnameVar.set(str(target.get("hostname", "")))
        self.buildDirVar.set(str(target.get("buildDir", "build/aarch64")))
        self.imageNameVar.set(str(target.get("imageName", "")))
        self.buildJobsVar.set(str(target.get("buildJobs", 1)))

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for target.* fields with clean integer parsing."""
        rawJobs = self.buildJobsVar.get().strip()
        try:
            parsedJobs: Any = int(rawJobs)
        except ValueError:
            parsedJobs = rawJobs

        return {
            "target.arch": self.archVar.get().strip(),
            "target.defconfig": self.defconfigVar.get().strip(),
            "target.dtb": self.dtbVar.get().strip(),
            "target.qemuMachine": self.qemuMachineVar.get().strip(),
            "target.hostname": self.hostnameVar.get().strip(),
            "target.buildDir": self.buildDirVar.get().strip(),
            "target.imageName": self.imageNameVar.get().strip(),
            "target.buildJobs": parsedJobs,
        }
