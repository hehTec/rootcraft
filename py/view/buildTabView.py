#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 7 View: Build & QEMU (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import tkinter as tk
from tkinter import ttk
from typing import Any, Callable, Dict, List, Optional, Tuple

from py.model.i18nModel import I18nModel

PIPELINE_ACTIONS: Tuple[Tuple[str, str], ...] = (
    ("01ApplyImage", "btn.apply_image"),
    ("01bMenuconfig", "btn.launch_menuconfig"),
    ("02GenSsl", "btn.gen_ssl"),
    ("03ApplyWifiSsh", "btn.apply_wifi_ssh"),
    ("04ApplyServices", "btn.apply_services"),
    ("05GenIde", "btn.gen_ide"),
    ("06BuildImage", "btn.build_image"),
    ("07RunQemu", "btn.run_qemu"),
)


class BuildTabView:
    """Renders and binds Tab 7 (Build & QEMU) fields to qemu.* keys and pipeline actions."""

    def __init__(
        self,
        parent: ttk.Frame,
        i18n: I18nModel,
        onRunPipelineStep: Optional[Callable[[str], None]] = None,
    ) -> None:
        self.parent = parent
        self.i18n = i18n
        self.onRunPipelineStep = onRunPipelineStep

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)
        self.parent.columnconfigure(1, weight=1)

        self._initVariables()
        self._buildQemuGroup()
        self._buildActionsGroup()
        self.applyTranslations()

    def _initVariables(self) -> None:
        self.binaryVar = tk.StringVar(value="qemu-system-aarch64")
        self.cpuVar = tk.StringVar(value="cortex-a53")
        self.smpCoresVar = tk.StringVar(value="2")
        self.memoryMbVar = tk.StringVar(value="1024")
        self.sshForwardPortVar = tk.StringVar(value="2222")
        self.httpsForwardPortVar = tk.StringVar(value="8443")
        self.extraArgsVar = tk.StringVar(value="-nographic")
        self.actionButtons: List[Tuple[str, ttk.Button]] = []

    def _buildQemuGroup(self) -> None:
        self.qemuGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("tab.build"),
            padding=12,
        )
        self.qemuGroup.grid(row=0, column=0, sticky="nsew", padx=(0, 8), pady=(0, 8))
        self.qemuGroup.columnconfigure(1, weight=1)

        ttk.Label(self.qemuGroup, text="QEMU Binary:").grid(
            row=0, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Entry(self.qemuGroup, textvariable=self.binaryVar).grid(
            row=0, column=1, sticky="ew", pady=3
        )

        ttk.Label(self.qemuGroup, text="CPU Model:").grid(
            row=1, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Entry(self.qemuGroup, textvariable=self.cpuVar).grid(
            row=1, column=1, sticky="ew", pady=3
        )

        ttk.Label(self.qemuGroup, text="SMP Cores:").grid(
            row=2, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Spinbox(
            self.qemuGroup,
            from_=1,
            to=32,
            textvariable=self.smpCoresVar,
            width=8,
        ).grid(row=2, column=1, sticky="w", pady=3)

        ttk.Label(self.qemuGroup, text="RAM (MB):").grid(
            row=3, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Spinbox(
            self.qemuGroup,
            from_=64,
            to=65536,
            increment=128,
            textvariable=self.memoryMbVar,
            width=10,
        ).grid(row=3, column=1, sticky="w", pady=3)

        ttk.Label(self.qemuGroup, text="Host SSH Forward Port:").grid(
            row=4, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Spinbox(
            self.qemuGroup,
            from_=1024,
            to=65535,
            textvariable=self.sshForwardPortVar,
            width=10,
        ).grid(row=4, column=1, sticky="w", pady=3)

        ttk.Label(self.qemuGroup, text="Host HTTPS Forward Port:").grid(
            row=5, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Spinbox(
            self.qemuGroup,
            from_=1024,
            to=65535,
            textvariable=self.httpsForwardPortVar,
            width=10,
        ).grid(row=5, column=1, sticky="w", pady=3)

        ttk.Label(self.qemuGroup, text="Extra QEMU Args:").grid(
            row=6, column=0, sticky="w", pady=3, padx=(0, 8)
        )
        ttk.Entry(self.qemuGroup, textvariable=self.extraArgsVar).grid(
            row=6, column=1, sticky="ew", pady=3
        )

    def _buildActionsGroup(self) -> None:
        self.actionsGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.actions"),
            padding=12,
        )
        self.actionsGroup.grid(row=0, column=1, sticky="nsew", padx=(8, 0), pady=(0, 8))
        self.actionsGroup.columnconfigure(0, weight=1)

        for rowIdx, (stepId, i18nKey) in enumerate(PIPELINE_ACTIONS):
            btn = ttk.Button(
                self.actionsGroup,
                text=self.i18n.t(i18nKey),
                command=lambda sid=stepId: self._triggerAction(sid),
            )
            btn.grid(row=rowIdx, column=0, sticky="ew", pady=2)
            self.actionButtons.append((i18nKey, btn))

    def _triggerAction(self, stepId: str) -> None:
        if callable(self.onRunPipelineStep):
            self.onRunPipelineStep(stepId)

    def applyTranslations(self) -> None:
        """Update section and action button labels to active i18n language."""
        self.qemuGroup.configure(text=self.i18n.t("tab.build"))
        self.actionsGroup.configure(text=self.i18n.t("section.actions"))
        for i18nKey, btn in self.actionButtons:
            btn.configure(text=self.i18n.t(i18nKey))

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 7 widgets from active configuration dictionary."""
        qemu = configData.get("qemu", {})
        self.binaryVar.set(str(qemu.get("binary", "qemu-system-aarch64")))
        self.cpuVar.set(str(qemu.get("cpu", "cortex-a53")))
        self.smpCoresVar.set(str(qemu.get("smpCores", 2)))
        self.memoryMbVar.set(str(qemu.get("memoryMb", 1024)))
        self.sshForwardPortVar.set(str(qemu.get("sshForwardPort", 2222)))
        self.httpsForwardPortVar.set(str(qemu.get("httpsForwardPort", 8443)))
        self.extraArgsVar.set(str(qemu.get("extraArgs", "-nographic")))

    @staticmethod
    def _parseIntOrRaw(rawStr: str) -> Any:
        try:
            return int(rawStr.strip())
        except ValueError:
            return rawStr.strip()

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for qemu.* fields with clean integer parsing."""
        return {
            "qemu.binary": self.binaryVar.get().strip(),
            "qemu.cpu": self.cpuVar.get().strip(),
            "qemu.smpCores": self._parseIntOrRaw(self.smpCoresVar.get()),
            "qemu.memoryMb": self._parseIntOrRaw(self.memoryMbVar.get()),
            "qemu.sshForwardPort": self._parseIntOrRaw(self.sshForwardPortVar.get()),
            "qemu.httpsForwardPort": self._parseIntOrRaw(self.httpsForwardPortVar.get()),
            "qemu.extraArgs": self.extraArgsVar.get().strip(),
        }
