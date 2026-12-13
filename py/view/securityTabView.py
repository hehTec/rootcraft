#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 3 View: TLS & Root CA (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import tkinter as tk
from tkinter import ttk
from typing import Any, Dict, List

from py.model.i18nModel import I18nModel


class SecurityTabView:
    """Renders and binds Tab 3 (TLS & Root CA) fields to security.* JSON keys."""

    def __init__(self, parent: ttk.Frame, i18n: I18nModel) -> None:
        self.parent = parent
        self.i18n = i18n

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)

        self._initVariables()
        self._buildTlsGroup()
        self.applyTranslations()
        self._updateFieldStates()

    def _initVariables(self) -> None:
        self.generateLocalCaVar = tk.BooleanVar(value=True)
        self.orgNameVar = tk.StringVar(value="RootCraft Local Organization")
        self.deviceNameVar = tk.StringVar(value="rootcraft-arm64")
        self.caCnVar = tk.StringVar(value="RootCraft Local Root CA")
        self.caBasicConstraintsVar = tk.StringVar(value="CA:TRUE,pathlen:0")
        self.certSanDnsVar = tk.StringVar(value="rootcraft-arm64.local,localhost")
        self.certSanIpVar = tk.StringVar(value="127.0.0.1,192.168.4.1")
        self.certDaysVar = tk.StringVar(value="825")

    def _buildTlsGroup(self) -> None:
        self.tlsGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.tls"),
            padding=14,
        )
        self.tlsGroup.grid(row=0, column=0, sticky="nsew", pady=(0, 8))
        self.tlsGroup.columnconfigure(1, weight=1)

        self.generateCaCheck = ttk.Checkbutton(
            self.tlsGroup,
            text=self.i18n.t("field.generate_local_ca"),
            variable=self.generateLocalCaVar,
            command=self._updateFieldStates,
        )
        self.generateCaCheck.grid(row=0, column=0, columnspan=2, sticky="w", pady=(0, 8))

        self.orgNameLabel = ttk.Label(self.tlsGroup, text="")
        self.orgNameLabel.grid(row=1, column=0, sticky="w", pady=4, padx=(0, 10))
        self.orgNameEntry = ttk.Entry(self.tlsGroup, textvariable=self.orgNameVar)
        self.orgNameEntry.grid(row=1, column=1, sticky="ew", pady=4)

        self.deviceNameLabel = ttk.Label(self.tlsGroup, text="")
        self.deviceNameLabel.grid(row=2, column=0, sticky="w", pady=4, padx=(0, 10))
        self.deviceNameEntry = ttk.Entry(self.tlsGroup, textvariable=self.deviceNameVar)
        self.deviceNameEntry.grid(row=2, column=1, sticky="ew", pady=4)

        self.caCnLabel = ttk.Label(self.tlsGroup, text="")
        self.caCnLabel.grid(row=3, column=0, sticky="w", pady=4, padx=(0, 10))
        self.caCnEntry = ttk.Entry(self.tlsGroup, textvariable=self.caCnVar)
        self.caCnEntry.grid(row=3, column=1, sticky="ew", pady=4)

        self.caBasicConstraintsLabel = ttk.Label(self.tlsGroup, text="")
        self.caBasicConstraintsLabel.grid(row=4, column=0, sticky="w", pady=4, padx=(0, 10))
        self.caBasicConstraintsEntry = ttk.Entry(
            self.tlsGroup, textvariable=self.caBasicConstraintsVar
        )
        self.caBasicConstraintsEntry.grid(row=4, column=1, sticky="ew", pady=4)

        self.certSanDnsLabel = ttk.Label(self.tlsGroup, text="")
        self.certSanDnsLabel.grid(row=5, column=0, sticky="w", pady=4, padx=(0, 10))
        self.certSanDnsEntry = ttk.Entry(self.tlsGroup, textvariable=self.certSanDnsVar)
        self.certSanDnsEntry.grid(row=5, column=1, sticky="ew", pady=4)

        self.certSanIpLabel = ttk.Label(self.tlsGroup, text="")
        self.certSanIpLabel.grid(row=6, column=0, sticky="w", pady=4, padx=(0, 10))
        self.certSanIpEntry = ttk.Entry(self.tlsGroup, textvariable=self.certSanIpVar)
        self.certSanIpEntry.grid(row=6, column=1, sticky="ew", pady=4)

        self.certDaysLabel = ttk.Label(self.tlsGroup, text="")
        self.certDaysLabel.grid(row=7, column=0, sticky="w", pady=4, padx=(0, 10))
        self.certDaysSpin = ttk.Spinbox(
            self.tlsGroup,
            from_=0,
            to=36500,
            textvariable=self.certDaysVar,
            width=10,
        )
        self.certDaysSpin.grid(row=7, column=1, sticky="w", pady=4)

        self._dependentWidgets: List[tk.Widget] = [
            self.orgNameEntry,
            self.deviceNameEntry,
            self.caCnEntry,
            self.caBasicConstraintsEntry,
            self.certSanDnsEntry,
            self.certSanIpEntry,
            self.certDaysSpin,
        ]

    def _updateFieldStates(self) -> None:
        state = "normal" if self.generateLocalCaVar.get() else "disabled"
        for widget in self._dependentWidgets:
            widget.configure(state=state)

    def applyTranslations(self) -> None:
        """Update all section and field labels to active i18n language."""
        self.tlsGroup.configure(text=self.i18n.t("section.tls"))
        self.generateCaCheck.configure(text=self.i18n.t("field.generate_local_ca"))
        self.orgNameLabel.configure(text=f"{self.i18n.t('field.org_name')}:")
        self.deviceNameLabel.configure(text=f"{self.i18n.t('field.device_name')}:")
        self.caCnLabel.configure(text=f"{self.i18n.t('field.ca_cn')}:")
        self.caBasicConstraintsLabel.configure(
            text=f"{self.i18n.t('field.ca_basic_constraints')}:"
        )
        self.certSanDnsLabel.configure(text=f"{self.i18n.t('field.cert_san_dns')}:")
        self.certSanIpLabel.configure(text=f"{self.i18n.t('field.cert_san_ip')}:")
        self.certDaysLabel.configure(text=f"{self.i18n.t('field.cert_days')}:")

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 3 widgets from active configuration dictionary."""
        sec = configData.get("security", {})
        tgt = configData.get("target", {})
        self.generateLocalCaVar.set(bool(sec.get("generateLocalCa", True)))
        self.orgNameVar.set(str(sec.get("orgName", "RootCraft Local Organization")))
        self.deviceNameVar.set(
            str(sec.get("deviceName") or tgt.get("hostname", "rootcraft-target"))
        )
        self.caCnVar.set(str(sec.get("caCn", "RootCraft Local Root CA")))
        self.caBasicConstraintsVar.set(
            str(sec.get("caBasicConstraints", "CA:TRUE,pathlen:0"))
        )
        self.certSanDnsVar.set(str(sec.get("certSanDns", "")))
        self.certSanIpVar.set(str(sec.get("certSanIp", "")))
        self.certDaysVar.set(str(sec.get("certDays", 825)))
        self._updateFieldStates()

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for security.* fields with integer parsing."""
        rawDays = self.certDaysVar.get().strip()
        try:
            parsedDays: Any = int(rawDays)
        except ValueError:
            parsedDays = rawDays

        return {
            "security.generateLocalCa": bool(self.generateLocalCaVar.get()),
            "security.orgName": self.orgNameVar.get().strip(),
            "security.deviceName": self.deviceNameVar.get().strip(),
            "security.caCn": self.caCnVar.get().strip(),
            "security.caBasicConstraints": self.caBasicConstraintsVar.get().strip(),
            "security.certSanDns": self.certSanDnsVar.get().strip(),
            "security.certSanIp": self.certSanIpVar.get().strip(),
            "security.certDays": parsedDays,
        }
