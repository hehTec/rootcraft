#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 1 View: Target & Image (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import tkinter as tk
from tkinter import ttk
from typing import Any, Callable, Dict

from py.model.configModel import (
    SUPPORTED_ARCHS,
    SUPPORTED_BUILD_SYSTEMS,
    SUPPORTED_ROOTFS_FORMATS,
)

ARCH_DEFAULTS: Dict[str, Dict[str, str]] = {
    "aarch64": {
        "boardName": "qemu-aarch64-virt",
        "cpuModel": "cortex-a53",
        "crossCompilePrefix": "aarch64-linux-gnu-",
        "defconfig": "qemu_aarch64_virt_defconfig",
        "outputDir": "output/aarch64",
    },
    "armv7": {
        "boardName": "qemu-arm-vexpress",
        "cpuModel": "cortex-a9",
        "crossCompilePrefix": "arm-linux-gnueabihf-",
        "defconfig": "qemu_arm_vexpress_defconfig",
        "outputDir": "output/armv7",
    },
    "x86_64": {
        "boardName": "qemu-x86_64-pc",
        "cpuModel": "qemu64",
        "crossCompilePrefix": "",
        "defconfig": "qemu_x86_64_defconfig",
        "outputDir": "output/x86_64",
    },
    "riscv64": {
        "boardName": "qemu-riscv64-virt",
        "cpuModel": "rv64",
        "crossCompilePrefix": "riscv64-linux-gnu-",
        "defconfig": "qemu_riscv64_virt_defconfig",
        "outputDir": "output/riscv64",
    },
}


class TabTargetImageView:
    """Renders and binds Tab 1 (Target & Image) fields."""

    def __init__(
        self,
        parent: ttk.Frame,
        onApplyArchDefaults: Callable[[str], None] | None = None,
    ) -> None:
        self.parent = parent
        self.onApplyArchDefaults = onApplyArchDefaults

        # Clear any placeholder widgets from Step 2
        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)
        self.parent.columnconfigure(1, weight=1)

        self._initVariables()
        self._buildTargetGroup()
        self._buildImageGroup()

    def _initVariables(self) -> None:
        self.archVar = tk.StringVar(value="aarch64")
        self.boardNameVar = tk.StringVar()
        self.cpuModelVar = tk.StringVar()
        self.crossCompilePrefixVar = tk.StringVar()
        self.endiannessVar = tk.StringVar(value="little")

        self.buildSystemVar = tk.StringVar(value="buildroot")
        self.buildrootVersionVar = tk.StringVar()
        self.defconfigVar = tk.StringVar()
        self.rootfsFormatVar = tk.StringVar(value="ext4")
        self.rootfsSizeMbVar = tk.StringVar(value="256")
        self.overlayDirVar = tk.StringVar()
        self.outputDirVar = tk.StringVar()

    def _buildTargetGroup(self) -> None:
        group = ttk.LabelFrame(self.parent, text="Target Architecture & Toolchain", padding=12)
        group.grid(row=0, column=0, sticky="nsew", padx=(0, 8), pady=(0, 8))
        group.columnconfigure(1, weight=1)

        # Row 0: Architecture + Auto-fill button
        ttk.Label(group, text="Architecture (target.arch):").grid(row=0, column=0, sticky="w", pady=4)
        archFrame = ttk.Frame(group)
        archFrame.grid(row=0, column=1, sticky="ew", pady=4)
        archFrame.columnconfigure(0, weight=1)

        archCombo = ttk.Combobox(
            archFrame,
            textvariable=self.archVar,
            values=list(SUPPORTED_ARCHS),
            state="readonly",
            width=16,
        )
        archCombo.grid(row=0, column=0, sticky="ew")

        autoBtn = ttk.Button(
            archFrame,
            text="Apply Arch Defaults",
            command=self._handleApplyArchDefaults,
        )
        autoBtn.grid(row=0, column=1, padx=(6, 0))

        # Row 1: Board Name
        ttk.Label(group, text="Board Name:").grid(row=1, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.boardNameVar).grid(row=1, column=1, sticky="ew", pady=4)

        # Row 2: CPU Model
        ttk.Label(group, text="CPU Model:").grid(row=2, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.cpuModelVar).grid(row=2, column=1, sticky="ew", pady=4)

        # Row 3: Cross-Compile Prefix
        ttk.Label(group, text="Cross-Compile Prefix:").grid(row=3, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.crossCompilePrefixVar).grid(row=3, column=1, sticky="ew", pady=4)

        # Row 4: Endianness
        ttk.Label(group, text="Endianness:").grid(row=4, column=0, sticky="w", pady=4)
        ttk.Combobox(
            group,
            textvariable=self.endiannessVar,
            values=["little", "big"],
            state="readonly",
        ).grid(row=4, column=1, sticky="ew", pady=4)

    def _buildImageGroup(self) -> None:
        group = ttk.LabelFrame(self.parent, text="Root Filesystem & Image Builder", padding=12)
        group.grid(row=0, column=1, sticky="nsew", padx=(8, 0), pady=(0, 8))
        group.columnconfigure(1, weight=1)

        # Row 0: Build System
        ttk.Label(group, text="Build System:").grid(row=0, column=0, sticky="w", pady=4)
        ttk.Combobox(
            group,
            textvariable=self.buildSystemVar,
            values=list(SUPPORTED_BUILD_SYSTEMS),
            state="readonly",
        ).grid(row=0, column=1, sticky="ew", pady=4)

        # Row 1: Buildroot Version
        ttk.Label(group, text="Buildroot Version:").grid(row=1, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.buildrootVersionVar).grid(row=1, column=1, sticky="ew", pady=4)

        # Row 2: Defconfig
        ttk.Label(group, text="Image Defconfig:").grid(row=2, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.defconfigVar).grid(row=2, column=1, sticky="ew", pady=4)

        # Row 3: RootFS Format
        ttk.Label(group, text="RootFS Format:").grid(row=3, column=0, sticky="w", pady=4)
        ttk.Combobox(
            group,
            textvariable=self.rootfsFormatVar,
            values=list(SUPPORTED_ROOTFS_FORMATS),
            state="readonly",
        ).grid(row=3, column=1, sticky="ew", pady=4)

        # Row 4: RootFS Size (MB)
        ttk.Label(group, text="RootFS Size (MB):").grid(row=4, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.rootfsSizeMbVar).grid(row=4, column=1, sticky="ew", pady=4)

        # Row 5: Overlay Directory
        ttk.Label(group, text="Overlay Directory:").grid(row=5, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.overlayDirVar).grid(row=5, column=1, sticky="ew", pady=4)

        # Row 6: Output Directory
        ttk.Label(group, text="Output Directory:").grid(row=6, column=0, sticky="w", pady=4)
        ttk.Entry(group, textvariable=self.outputDirVar).grid(row=6, column=1, sticky="ew", pady=4)

    def _handleApplyArchDefaults(self) -> None:
        arch = self.archVar.get()
        defaults = ARCH_DEFAULTS.get(arch)
        if defaults:
            self.boardNameVar.set(defaults["boardName"])
            self.cpuModelVar.set(defaults["cpuModel"])
            self.crossCompilePrefixVar.set(defaults["crossCompilePrefix"])
            self.defconfigVar.set(defaults["defconfig"])
            self.outputDirVar.set(defaults["outputDir"])
        if self.onApplyArchDefaults:
            self.onApplyArchDefaults(arch)

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Load values from active JSON dictionary into Tab 1 form fields."""
        target = configData.get("target", {})
        image = configData.get("image", {})

        self.archVar.set(str(target.get("arch", "aarch64")))
        self.boardNameVar.set(str(target.get("boardName", "")))
        self.cpuModelVar.set(str(target.get("cpuModel", "")))
        self.crossCompilePrefixVar.set(str(target.get("crossCompilePrefix", "")))
        self.endiannessVar.set(str(target.get("endianness", "little")))

        self.buildSystemVar.set(str(image.get("buildSystem", "buildroot")))
        self.buildrootVersionVar.set(str(image.get("buildrootVersion", "")))
        self.defconfigVar.set(str(image.get("defconfig", "")))
        self.rootfsFormatVar.set(str(image.get("rootfsFormat", "ext4")))
        self.rootfsSizeMbVar.set(str(image.get("rootfsSizeMb", 256)))
        self.overlayDirVar.set(str(image.get("overlayDir", "")))
        self.outputDirVar.set(str(image.get("outputDir", "")))

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return a dot-path dictionary of Tab 1 field values (converting integers cleanly)."""
        rawSize = self.rootfsSizeMbVar.get().strip()
        try:
            parsedSize: Any = int(rawSize)
        except ValueError:
            parsedSize = rawSize  # Let ConfigModel.validate() report clear error

        return {
            "target.arch": self.archVar.get().strip(),
            "target.boardName": self.boardNameVar.get().strip(),
            "target.cpuModel": self.cpuModelVar.get().strip(),
            "target.crossCompilePrefix": self.crossCompilePrefixVar.get().strip(),
            "target.endianness": self.endiannessVar.get().strip(),
            "image.buildSystem": self.buildSystemVar.get().strip(),
            "image.buildrootVersion": self.buildrootVersionVar.get().strip(),
            "image.defconfig": self.defconfigVar.get().strip(),
            "image.rootfsFormat": self.rootfsFormatVar.get().strip(),
            "image.rootfsSizeMb": parsedSize,
            "image.overlayDir": self.overlayDirVar.get().strip(),
            "image.outputDir": self.outputDirVar.get().strip(),
        }
