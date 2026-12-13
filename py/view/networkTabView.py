#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 4 View: Wi-Fi & SSH (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

from pathlib import Path
import tkinter as tk
from tkinter import filedialog, ttk
from typing import Any, Dict

from py.model.i18nModel import I18nModel


class NetworkTabView:
    """Renders and binds Tab 4 (Wi-Fi & SSH) fields to network.* JSON keys."""

    def __init__(self, parent: ttk.Frame, i18n: I18nModel) -> None:
        self.parent = parent
        self.i18n = i18n
        self.projectRoot = Path(__file__).resolve().parents[2]

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)

        self._initVariables()
        self._buildNetworkGroup()
        self.applyTranslations()
        self._updateSshFieldStates()

    def _initVariables(self) -> None:
        self.wifiApSsidVar = tk.StringVar(value="RootCraft-AP")
        self.wifiApPskVar = tk.StringVar(value="ChangeMe1234!")
        self.wifiCountryVar = tk.StringVar(value="DE")
        self.enableDropbearVar = tk.BooleanVar(value=True)
        self.sshPortVar = tk.StringVar(value="22")
        self.rootPasswordVar = tk.StringVar(value="")
        self.authorizedKeysPathVar = tk.StringVar(value="~/.ssh/id_ed25519.pub")
        self.motdLogoPngVar = tk.StringVar(value="")

    def _buildNetworkGroup(self) -> None:
        self.wifiGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.wifi"),
            padding=14,
        )
        self.wifiGroup.grid(row=0, column=0, sticky="nsew", pady=(0, 8))
        self.wifiGroup.columnconfigure(1, weight=1)

        self.wifiApSsidLabel = ttk.Label(self.wifiGroup, text="")
        self.wifiApSsidLabel.grid(row=0, column=0, sticky="w", pady=4, padx=(0, 10))
        ttk.Entry(self.wifiGroup, textvariable=self.wifiApSsidVar).grid(
            row=0, column=1, sticky="ew", pady=4
        )

        self.wifiApPskLabel = ttk.Label(self.wifiGroup, text="")
        self.wifiApPskLabel.grid(row=1, column=0, sticky="w", pady=4, padx=(0, 10))
        ttk.Entry(self.wifiGroup, textvariable=self.wifiApPskVar).grid(
            row=1, column=1, sticky="ew", pady=4
        )

        self.wifiCountryLabel = ttk.Label(self.wifiGroup, text="")
        self.wifiCountryLabel.grid(row=2, column=0, sticky="w", pady=4, padx=(0, 10))
        ttk.Entry(self.wifiGroup, textvariable=self.wifiCountryVar, width=8).grid(
            row=2, column=1, sticky="w", pady=4
        )

        ttk.Separator(self.wifiGroup, orient="horizontal").grid(
            row=3, column=0, columnspan=2, sticky="ew", pady=8
        )

        self.enableDropbearCheck = ttk.Checkbutton(
            self.wifiGroup,
            text=self.i18n.t("field.enable_dropbear"),
            variable=self.enableDropbearVar,
            command=self._updateSshFieldStates,
        )
        self.enableDropbearCheck.grid(row=4, column=0, columnspan=2, sticky="w", pady=(0, 6))

        self.sshPortLabel = ttk.Label(self.wifiGroup, text="")
        self.sshPortLabel.grid(row=5, column=0, sticky="w", pady=4, padx=(0, 10))
        self.sshPortSpin = ttk.Spinbox(
            self.wifiGroup,
            from_=1,
            to=65535,
            textvariable=self.sshPortVar,
            width=10,
        )
        self.sshPortSpin.grid(row=5, column=1, sticky="w", pady=4)

        self.rootPasswordLabel = ttk.Label(self.wifiGroup, text="")
        self.rootPasswordLabel.grid(row=6, column=0, sticky="w", pady=4, padx=(0, 10))
        self.rootPasswordEntry = ttk.Entry(
            self.wifiGroup, textvariable=self.rootPasswordVar, show="*"
        )
        self.rootPasswordEntry.grid(row=6, column=1, sticky="ew", pady=4)

        self.authKeysLabel = ttk.Label(self.wifiGroup, text="")
        self.authKeysLabel.grid(row=7, column=0, sticky="w", pady=4, padx=(0, 10))

        authRow = ttk.Frame(self.wifiGroup)
        authRow.grid(row=7, column=1, sticky="ew", pady=4)
        authRow.columnconfigure(0, weight=1)
        self.authKeysEntry = ttk.Entry(authRow, textvariable=self.authorizedKeysPathVar)
        self.authKeysEntry.grid(row=0, column=0, sticky="ew")
        self.browseKeysBtn = ttk.Button(
            authRow,
            text="Browse...",
            command=self._handleBrowseAuthorizedKeys,
        )
        self.browseKeysBtn.grid(row=0, column=1, padx=(6, 0))

        self.motdLogoLabel = ttk.Label(self.wifiGroup, text="")
        self.motdLogoLabel.grid(row=8, column=0, sticky="w", pady=4, padx=(0, 10))

        motdRow = ttk.Frame(self.wifiGroup)
        motdRow.grid(row=8, column=1, sticky="ew", pady=4)
        motdRow.columnconfigure(0, weight=1)
        ttk.Entry(motdRow, textvariable=self.motdLogoPngVar).grid(
            row=0, column=0, sticky="ew"
        )
        ttk.Button(
            motdRow,
            text="Browse...",
            command=self._handleBrowseMotdPng,
        ).grid(row=0, column=1, padx=(6, 0))

    def _updateSshFieldStates(self) -> None:
        state = "normal" if self.enableDropbearVar.get() else "disabled"
        self.sshPortSpin.configure(state=state)
        self.rootPasswordEntry.configure(state=state)
        self.authKeysEntry.configure(state=state)
        self.browseKeysBtn.configure(state=state)

    def _handleBrowseAuthorizedKeys(self) -> None:
        sshDir = Path.home() / ".ssh"
        initialDir = str(sshDir if sshDir.is_dir() else Path.home())
        selectedFile = filedialog.askopenfilename(
            parent=self.parent,
            title=self.i18n.t("field.authorized_keys_path"),
            initialdir=initialDir,
            filetypes=[("Public Keys", "*.pub"), ("All Files", "*.*")],
        )
        if selectedFile:
            self.authorizedKeysPathVar.set(selectedFile)

    def _handleBrowseMotdPng(self) -> None:
        selectedFile = filedialog.askopenfilename(
            parent=self.parent,
            title=self.i18n.t("field.motd_logo_png"),
            initialdir=str(self.projectRoot),
            filetypes=[("PNG Images", "*.png"), ("All Files", "*.*")],
        )
        if selectedFile:
            selectedPath = Path(selectedFile)
            try:
                relPath = selectedPath.relative_to(self.projectRoot)
                self.motdLogoPngVar.set(relPath.as_posix())
            except ValueError:
                self.motdLogoPngVar.set(str(selectedPath))

    def applyTranslations(self) -> None:
        """Update all section and field labels to active i18n language."""
        self.wifiGroup.configure(text=self.i18n.t("section.wifi"))
        self.wifiApSsidLabel.configure(text=f"{self.i18n.t('field.wifi_ap_ssid')}:")
        self.wifiApPskLabel.configure(text=f"{self.i18n.t('field.wifi_ap_psk')}:")
        self.wifiCountryLabel.configure(text=f"{self.i18n.t('field.wifi_country')}:")
        self.enableDropbearCheck.configure(text=self.i18n.t("field.enable_dropbear"))
        self.sshPortLabel.configure(text=f"{self.i18n.t('field.ssh_port')}:")
        self.rootPasswordLabel.configure(text=f"{self.i18n.t('field.root_password')}:")
        self.authKeysLabel.configure(text=f"{self.i18n.t('field.authorized_keys_path')}:")
        self.motdLogoLabel.configure(text=f"{self.i18n.t('field.motd_logo_png')}:")

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 4 widgets from active configuration dictionary."""
        net = configData.get("network", {})
        self.wifiApSsidVar.set(str(net.get("wifiApSsid", "RootCraft-AP")))
        self.wifiApPskVar.set(str(net.get("wifiApPsk", "")))
        self.wifiCountryVar.set(str(net.get("wifiCountry", "DE")))
        self.enableDropbearVar.set(bool(net.get("enableDropbear", True)))
        self.sshPortVar.set(str(net.get("sshPort", 22)))
        self.rootPasswordVar.set(str(net.get("rootPassword", "")))
        self.authorizedKeysPathVar.set(str(net.get("authorizedKeysPath", "")))
        self.motdLogoPngVar.set(str(net.get("motdLogoPng", "")))
        self._updateSshFieldStates()

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for network.* fields with integer parsing."""
        rawPort = self.sshPortVar.get().strip()
        try:
            parsedPort: Any = int(rawPort)
        except ValueError:
            parsedPort = rawPort

        return {
            "network.wifiApSsid": self.wifiApSsidVar.get().strip(),
            "network.wifiApPsk": self.wifiApPskVar.get().strip(),
            "network.wifiCountry": self.wifiCountryVar.get().strip().upper(),
            "network.enableDropbear": bool(self.enableDropbearVar.get()),
            "network.sshPort": parsedPort,
            "network.rootPassword": self.rootPasswordVar.get(),
            "network.authorizedKeysPath": self.authorizedKeysPathVar.get().strip(),
            "network.motdLogoPng": self.motdLogoPngVar.get().strip(),
        }
