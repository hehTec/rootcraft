#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 2 View: Kernel & Modules (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

from pathlib import Path
import tkinter as tk
from tkinter import filedialog, ttk
from typing import Any, Dict, List, Tuple

from py.model.configModel import SUPPORTED_SOURCE_TYPES
from py.model.i18nModel import I18nModel

RT_COMPONENTS: Tuple[Tuple[str, str], ...] = (
    ("preemptRt", "comp.preempt_rt"),
    ("cpusets", "comp.cpusets"),
    ("noHzFull", "comp.no_hz_full"),
)

BUS_COMPONENTS: Tuple[Tuple[str, str], ...] = (
    ("i2c", "comp.i2c"),
    ("spi", "comp.spi"),
    ("gpioChardev", "comp.gpio_chardev"),
    ("pwm", "comp.pwm"),
    ("canSocketcan", "comp.can_socketcan"),
    ("oneWire", "comp.one_wire"),
)

NET_COMPONENTS: Tuple[Tuple[str, str], ...] = (
    ("nftables", "comp.nftables"),
    ("wireguard", "comp.wireguard"),
    ("vlan8021q", "comp.vlan_8021q"),
    ("usbRndisGadget", "comp.usb_rndis_gadget"),
    ("wifiMac80211", "comp.wifi_mac80211"),
)

FS_COMPONENTS: Tuple[Tuple[str, str], ...] = (
    ("squashfsZstd", "comp.squashfs_zstd"),
    ("overlayfs", "comp.overlayfs"),
    ("ext4", "comp.ext4"),
    ("f2fs", "comp.f2fs"),
    ("nfsClient", "comp.nfs_client"),
)


class KernelTabView:
    """Renders and binds Tab 2 (Kernel & Modules) fields to kernel.* JSON keys."""

    def __init__(self, parent: ttk.Frame, i18n: I18nModel) -> None:
        self.parent = parent
        self.i18n = i18n
        self.projectRoot = Path(__file__).resolve().parents[2]

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)
        self.parent.columnconfigure(1, weight=1)

        self._initVariables()
        self._buildLeftColumn()
        self._buildRightColumn()
        self.applyTranslations()

    def _initVariables(self) -> None:
        self.sourceTypeVar = tk.StringVar(value="tarball")
        self.sourceUrlVar = tk.StringVar(value="https://kernel.org")
        self.branchOrTagVar = tk.StringVar(value="6.6.63")
        self.localPathVar = tk.StringVar()
        self.bootargsExtraVar = tk.StringVar()

        self.componentVars: Dict[str, tk.BooleanVar] = {}
        self.componentChecks: List[Tuple[str, ttk.Checkbutton]] = []

        allGroups = RT_COMPONENTS + BUS_COMPONENTS + NET_COMPONENTS + FS_COMPONENTS
        for compKey, _ in allGroups:
            self.componentVars[compKey] = tk.BooleanVar(value=False)

    def _populateCheckGroup(
        self,
        groupFrame: ttk.LabelFrame,
        items: Tuple[Tuple[str, str], ...],
    ) -> None:
        for rowIdx, (compKey, i18nKey) in enumerate(items):
            cb = ttk.Checkbutton(
                groupFrame,
                text=self.i18n.t(i18nKey),
                variable=self.componentVars[compKey],
            )
            cb.grid(row=rowIdx, column=0, sticky="w", pady=2)
            self.componentChecks.append((i18nKey, cb))


    def _buildLeftColumn(self) -> None:
        leftCol = ttk.Frame(self.parent)
        leftCol.grid(row=0, column=0, sticky="nsew", padx=(0, 8))
        leftCol.columnconfigure(0, weight=1)

        self.srcGroup = ttk.LabelFrame(
            leftCol,
            text=self.i18n.t("section.kernel_src"),
            padding=10,
        )
        self.srcGroup.grid(row=0, column=0, sticky="ew", pady=(0, 8))
        self.srcGroup.columnconfigure(1, weight=1)

        self.sourceTypeLabel = ttk.Label(self.srcGroup, text="")
        self.sourceTypeLabel.grid(row=0, column=0, sticky="w", pady=3, padx=(0, 8))
        self.sourceTypeCombo = ttk.Combobox(
            self.srcGroup,
            textvariable=self.sourceTypeVar,
            values=list(SUPPORTED_SOURCE_TYPES),
            state="readonly",
            width=16,
        )
        self.sourceTypeCombo.grid(row=0, column=1, sticky="w", pady=3)

        self.sourceUrlLabel = ttk.Label(self.srcGroup, text="")
        self.sourceUrlLabel.grid(row=1, column=0, sticky="w", pady=3, padx=(0, 8))
        ttk.Entry(self.srcGroup, textvariable=self.sourceUrlVar).grid(
            row=1, column=1, sticky="ew", pady=3
        )

        self.branchOrTagLabel = ttk.Label(self.srcGroup, text="")
        self.branchOrTagLabel.grid(row=2, column=0, sticky="w", pady=3, padx=(0, 8))
        ttk.Entry(self.srcGroup, textvariable=self.branchOrTagVar).grid(
            row=2, column=1, sticky="ew", pady=3
        )

        self.localPathLabel = ttk.Label(self.srcGroup, text="")
        self.localPathLabel.grid(row=3, column=0, sticky="w", pady=3, padx=(0, 8))

        localRow = ttk.Frame(self.srcGroup)
        localRow.grid(row=3, column=1, sticky="ew", pady=3)
        localRow.columnconfigure(0, weight=1)
        ttk.Entry(localRow, textvariable=self.localPathVar).grid(
            row=0, column=0, sticky="ew"
        )
        ttk.Button(
            localRow,
            text="Browse...",
            command=self._handleBrowseLocalKernel,
        ).grid(row=0, column=1, padx=(6, 0))

        self.bootargsLabel = ttk.Label(self.srcGroup, text="")
        self.bootargsLabel.grid(row=4, column=0, sticky="w", pady=3, padx=(0, 8))
        ttk.Entry(self.srcGroup, textvariable=self.bootargsExtraVar).grid(
            row=4, column=1, sticky="ew", pady=3
        )

        self.rtGroup = ttk.LabelFrame(
            leftCol,
            text=self.i18n.t("section.kernel_rt"),
            padding=10,
        )
        self.rtGroup.grid(row=1, column=0, sticky="ew", pady=(0, 8))
        self._populateCheckGroup(self.rtGroup, RT_COMPONENTS)

        self.fsGroup = ttk.LabelFrame(
            leftCol,
            text=self.i18n.t("section.kernel_fs"),
            padding=10,
        )
        self.fsGroup.grid(row=2, column=0, sticky="ew")
        self._populateCheckGroup(self.fsGroup, FS_COMPONENTS)

    def _buildRightColumn(self) -> None:
        rightCol = ttk.Frame(self.parent)
        rightCol.grid(row=0, column=1, sticky="nsew", padx=(8, 0))
        rightCol.columnconfigure(0, weight=1)

        self.busGroup = ttk.LabelFrame(
            rightCol,
            text=self.i18n.t("section.kernel_bus"),
            padding=10,
        )
        self.busGroup.grid(row=0, column=0, sticky="ew", pady=(0, 8))
        self._populateCheckGroup(self.busGroup, BUS_COMPONENTS)

        self.netGroup = ttk.LabelFrame(
            rightCol,
            text=self.i18n.t("section.kernel_net"),
            padding=10,
        )
        self.netGroup.grid(row=1, column=0, sticky="ew")
        self._populateCheckGroup(self.netGroup, NET_COMPONENTS)

    def _handleBrowseLocalKernel(self) -> None:
        currentStr = self.localPathVar.get().strip()
        initialPath = Path(currentStr) if currentStr else self.projectRoot
        if not initialPath.is_absolute():
            initialPath = self.projectRoot / initialPath
        if not initialPath.exists():
            initialPath = self.projectRoot

        selectedDir = filedialog.askdirectory(
            parent=self.parent,
            title=self.i18n.t("field.local_path"),
            initialdir=str(initialPath),
        )
        if selectedDir:
            self.localPathVar.set(selectedDir)

    def applyTranslations(self) -> None:
        """Update all section, field, and component labels to active i18n language."""
        self.srcGroup.configure(text=self.i18n.t("section.kernel_src"))
        self.rtGroup.configure(text=self.i18n.t("section.kernel_rt"))
        self.busGroup.configure(text=self.i18n.t("section.kernel_bus"))
        self.netGroup.configure(text=self.i18n.t("section.kernel_net"))
        self.fsGroup.configure(text=self.i18n.t("section.kernel_fs"))

        self.sourceTypeLabel.configure(text=f"{self.i18n.t('field.source_type')}:")
        self.sourceUrlLabel.configure(text=f"{self.i18n.t('field.source_url')}:")
        self.branchOrTagLabel.configure(text=f"{self.i18n.t('field.branch_or_tag')}:")
        self.localPathLabel.configure(text=f"{self.i18n.t('field.local_path')}:")
        self.bootargsLabel.configure(text=f"{self.i18n.t('field.bootargs_extra')}:")

        for i18nKey, checkWidget in self.componentChecks:
            checkWidget.configure(text=self.i18n.t(i18nKey))

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 2 widgets from active configuration dictionary."""
        kernel = configData.get("kernel", {})
        self.sourceTypeVar.set(str(kernel.get("sourceType", "tarball")))
        self.sourceUrlVar.set(str(kernel.get("sourceUrl", "")))
        self.branchOrTagVar.set(str(kernel.get("branchOrTag", "")))
        self.localPathVar.set(str(kernel.get("localPath", "")))
        self.bootargsExtraVar.set(str(kernel.get("bootargsExtra", "")))

        comps = kernel.get("components", {})
        for compKey, var in self.componentVars.items():
            var.set(bool(comps.get(compKey, False)))

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for kernel.* fields."""
        updates: Dict[str, Any] = {
            "kernel.sourceType": self.sourceTypeVar.get().strip(),
            "kernel.sourceUrl": self.sourceUrlVar.get().strip(),
            "kernel.branchOrTag": self.branchOrTagVar.get().strip(),
            "kernel.localPath": self.localPathVar.get().strip(),
            "kernel.bootargsExtra": self.bootargsExtraVar.get().strip(),
        }
        for compKey, var in self.componentVars.items():
            updates[f"kernel.components.{compKey}"] = bool(var.get())
        return updates
