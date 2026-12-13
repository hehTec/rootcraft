#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Symmetric MVC Configuration Model (Python)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import copy
import json
import os
import tempfile
from pathlib import Path
from typing import Any, Dict, List, Optional


SUPPORTED_ARCHS = ("aarch64", "armv7", "x86_64", "riscv64")
SUPPORTED_SOURCE_TYPES = ("git", "tarball", "local")
SUPPORTED_CPP_STANDARDS = ("c++17", "c++20", "c++23")


DEFAULT_CONFIG_TEMPLATE: Dict[str, Any] = {
    "meta": {
        "presetName": "Custom Active Configuration",
        "presetId": "customActive",
        "schemaVersion": "1.0.0",
        "author": "Local User",
        "isPublic": False,
        "uiLanguage": "",
    },
    "target": {
        "arch": "aarch64",
        "defconfig": "qemu_aarch64_virt_defconfig",
        "dtb": "",
        "qemuMachine": "virt",
        "hostname": "rootcraft-arm64",
        "buildDir": "build/aarch64",
        "imageName": "rootcraft-aarch64.img",
        "buildJobs": 1,
    },
    "kernel": {
        "sourceType": "tarball",
        "sourceUrl": "https://kernel.org",
        "branchOrTag": "6.6.63",
        "localPath": "",
        "bootargsExtra": "console=ttyAMA0 root=/dev/vda rw",
        "components": {
            "preemptRt": False,
            "cpusets": True,
            "noHzFull": False,
            "i2c": True,
            "spi": True,
            "gpioChardev": True,
            "pwm": True,
            "canSocketcan": False,
            "oneWire": False,
            "nftables": True,
            "wireguard": False,
            "vlan8021q": True,
            "usbRndisGadget": False,
            "wifiMac80211": True,
            "squashfsZstd": True,
            "overlayfs": True,
            "ext4": True,
            "f2fs": False,
            "nfsClient": False,
        },
    },
    "security": {
        "generateLocalCa": True,
        "orgName": "RootCraft Local Organization",
        "deviceName": "rootcraft-arm64",
        "caCn": "RootCraft Local Root CA",
        "caBasicConstraints": "CA:TRUE,pathlen:0",
        "certSanDns": "rootcraft-arm64.local,localhost",
        "certSanIp": "127.0.0.1,192.168.4.1",
        "certDays": 825,
    },
    "network": {
        "wifiApSsid": "RootCraft-AP",
        "wifiApPsk": "ChangeMe1234!",
        "wifiCountry": "DE",
        "enableDropbear": True,
        "sshPort": 22,
        "rootPassword": "",
        "authorizedKeysPath": "~/.ssh/id_ed25519.pub",
        "motdLogoPng": "",
    },
    "services": {
        "lighttpdTls": True,
        "avahiMdns": True,
        "monitWatchdog": True,
        "firewallNftables": True,
        "gdbserverDev": True,
    },
    "ide": {
        "workspaceDir": "build/eclipse-aarch64",
        "projectName": "rootcraft-aarch64-app",
        "cppStandard": "c++20",
        "generator": "Eclipse CDT4 - Ninja",
        "toolchainPrefix": "aarch64-linux-gnu-",
    },
    "qemu": {
        "binary": "qemu-system-aarch64",
        "cpu": "cortex-a53",
        "smpCores": 2,
        "memoryMb": 1024,
        "sshForwardPort": 2222,
        "httpsForwardPort": 8443,
        "extraArgs": "-nographic",
    },
}


class ConfigModel:
    """Manages RootCraft 7-tab JSON presets and active configuration state."""

    def __init__(self, projectRoot: Optional[Path] = None) -> None:
        if projectRoot is None:
            self.projectRoot = Path(__file__).resolve().parents[2]
        else:
            self.projectRoot = Path(projectRoot).resolve()

        self.presetsDir = self.projectRoot / "presets"
        self.publicPresetsDir = self.presetsDir / "public"
        self.activeConfigPath = self.presetsDir / "customActive.json"
        self.data: Dict[str, Any] = copy.deepcopy(DEFAULT_CONFIG_TEMPLATE)

    def ensureDirectories(self) -> None:
        self.publicPresetsDir.mkdir(parents=True, exist_ok=True)

    def _deepMerge(self, base: Dict[str, Any], override: Dict[str, Any]) -> Dict[str, Any]:
        merged = copy.deepcopy(base)
        for key, value in override.items():
            if (
                key in merged
                and isinstance(merged[key], dict)
                and isinstance(value, dict)
            ):
                merged[key] = self._deepMerge(merged[key], value)
            else:
                merged[key] = copy.deepcopy(value)
        return merged

    def loadActiveConfig(self) -> Dict[str, Any]:
        self.ensureDirectories()
        if self.activeConfigPath.is_file():
            with self.activeConfigPath.open("r", encoding="utf-8") as f:
                loaded = json.load(f)
            self.data = self._deepMerge(DEFAULT_CONFIG_TEMPLATE, loaded)
            return self.data

        fallbackPreset = self.publicPresetsDir / "defaultAarch64.json"
        if fallbackPreset.is_file():
            self.loadPreset(fallbackPreset)
        else:
            self.data = copy.deepcopy(DEFAULT_CONFIG_TEMPLATE)

        self.saveActiveConfig()
        return self.data

    def loadPreset(self, presetPath: Path) -> Dict[str, Any]:
        currentLang = self.getValue("meta.uiLanguage", "")
        targetPath = Path(presetPath)
        if not targetPath.is_absolute():
            targetPath = self.projectRoot / targetPath

        with targetPath.open("r", encoding="utf-8") as f:
            loaded = json.load(f)

        self.data = self._deepMerge(DEFAULT_CONFIG_TEMPLATE, loaded)
        self.data["meta"]["isPublic"] = False
        if currentLang:
            self.data["meta"]["uiLanguage"] = currentLang
        return self.data

    def saveActiveConfig(self) -> Path:
        self.ensureDirectories()
        self.data["meta"]["isPublic"] = False

        fd, tmpPath = tempfile.mkstemp(
            prefix=".customActive_",
            suffix=".tmp",
            dir=str(self.presetsDir),
        )
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as tmpFile:
                json.dump(self.data, tmpFile, indent=2)
                tmpFile.write("\n")
            os.replace(tmpPath, self.activeConfigPath)
        except Exception:
            if os.path.exists(tmpPath):
                os.unlink(tmpPath)
            raise

        return self.activeConfigPath

    def listPublicPresets(self) -> List[Path]:
        self.ensureDirectories()
        return sorted(self.publicPresetsDir.glob("*.json"))

    def getValue(self, dotPath: str, default: Any = None) -> Any:
        cursor: Any = self.data
        for part in dotPath.split("."):
            if isinstance(cursor, dict) and part in cursor:
                cursor = cursor[part]
            else:
                return default
        return cursor

    def setValue(self, dotPath: str, value: Any) -> None:
        parts = dotPath.split(".")
        cursor: Dict[str, Any] = self.data
        for part in parts[:-1]:
            if part not in cursor or not isinstance(cursor[part], dict):
                cursor[part] = {}
            cursor = cursor[part]
        cursor[parts[-1]] = value

    def validate(self) -> List[str]:
        errors: List[str] = []

        arch = self.getValue("target.arch")
        if arch not in SUPPORTED_ARCHS:
            errors.append(f"Unsupported target.arch '{arch}'.")

        buildDir = self.getValue("target.buildDir", "")
        if not isinstance(buildDir, str) or not buildDir.strip():
            errors.append("target.buildDir must be a non-empty directory path.")

        buildJobs = self.getValue("target.buildJobs", 0)
        if not isinstance(buildJobs, int) or buildJobs < 1:
            errors.append("target.buildJobs must be an integer >= 1.")

        sourceType = self.getValue("kernel.sourceType")
        if sourceType not in SUPPORTED_SOURCE_TYPES:
            errors.append(f"Unsupported kernel.sourceType '{sourceType}'.")

        certDays = self.getValue("security.certDays", 0)
        if not isinstance(certDays, int) or certDays < 0:
            errors.append("security.certDays must be an integer >= 0 (0 = max/open-ended).")

        sshPort = self.getValue("network.sshPort", 0)
        if not isinstance(sshPort, int) or not (1 <= sshPort <= 65535):
            errors.append("network.sshPort must be between 1 and 65535.")

        memoryMb = self.getValue("qemu.memoryMb", 0)
        if not isinstance(memoryMb, int) or memoryMb < 64:
            errors.append("qemu.memoryMb must be an integer >= 64.")

        return errors
