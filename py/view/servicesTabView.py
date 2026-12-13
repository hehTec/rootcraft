#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Tab 5 View: Services & Watchdog (Python / Tkinter)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import tkinter as tk
from tkinter import ttk
from typing import Any, Dict, List, Tuple

from py.model.i18nModel import I18nModel

SERVICE_FIELDS: Tuple[Tuple[str, str], ...] = (
    ("lighttpdTls", "field.lighttpd_tls"),
    ("avahiMdns", "field.avahi_mdns"),
    ("monitWatchdog", "field.monit_watchdog"),
    ("firewallNftables", "field.firewall_nftables"),
    ("gdbserverDev", "field.gdbserver_dev"),
)


class ServicesTabView:
    """Renders and binds Tab 5 (Services & Watchdog) fields to services.* JSON keys."""

    def __init__(self, parent: ttk.Frame, i18n: I18nModel) -> None:
        self.parent = parent
        self.i18n = i18n

        for child in self.parent.winfo_children():
            child.destroy()

        self.parent.columnconfigure(0, weight=1)

        self._initVariables()
        self._buildServicesGroup()
        self.applyTranslations()

    def _initVariables(self) -> None:
        self.serviceVars: Dict[str, tk.BooleanVar] = {}
        self.serviceChecks: List[Tuple[str, ttk.Checkbutton]] = []

        for serviceKey, _ in SERVICE_FIELDS:
            self.serviceVars[serviceKey] = tk.BooleanVar(value=True)

    def _buildServicesGroup(self) -> None:
        self.servicesGroup = ttk.LabelFrame(
            self.parent,
            text=self.i18n.t("section.services"),
            padding=14,
        )
        self.servicesGroup.grid(row=0, column=0, sticky="nsew", pady=(0, 8))
        self.servicesGroup.columnconfigure(0, weight=1)

        for rowIdx, (serviceKey, i18nKey) in enumerate(SERVICE_FIELDS):
            cb = ttk.Checkbutton(
                self.servicesGroup,
                text=self.i18n.t(i18nKey),
                variable=self.serviceVars[serviceKey],
            )
            cb.grid(row=rowIdx, column=0, sticky="w", pady=5)
            self.serviceChecks.append((i18nKey, cb))

    def applyTranslations(self) -> None:
        """Update section and service checkbox labels to active i18n language."""
        self.servicesGroup.configure(text=self.i18n.t("section.services"))
        for i18nKey, checkWidget in self.serviceChecks:
            checkWidget.configure(text=self.i18n.t(i18nKey))

    def populateFromConfig(self, configData: Dict[str, Any]) -> None:
        """Populate Tab 5 widgets from active configuration dictionary."""
        services = configData.get("services", {})
        for serviceKey, var in self.serviceVars.items():
            var.set(bool(services.get(serviceKey, True)))

    def collectToUpdates(self) -> Dict[str, Any]:
        """Return dot-path updates for services.* boolean fields."""
        return {
            f"services.{serviceKey}": bool(var.get())
            for serviceKey, var in self.serviceVars.items()
        }
