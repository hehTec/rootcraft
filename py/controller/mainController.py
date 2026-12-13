#!/usr/bin/env python3
# ==============================================================================
# RootCraft — Main Controller (Python)
# Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
# SPDX-License-Identifier: AGPL-3.0-or-later
# ==============================================================================

import os
import re
import shlex
import shutil
import subprocess
import threading
import time
import tkinter as tk
from pathlib import Path
from typing import Any, List, Optional, Tuple

from py.model.configModel import ConfigModel
from py.model.i18nModel import I18nModel
from py.view.buildTabView import BuildTabView
from py.view.ideTabView import IdeTabView
from py.view.kernelTabView import KernelTabView
from py.view.mainWindow import MainWindow
from py.view.networkTabView import NetworkTabView
from py.view.securityTabView import SecurityTabView
from py.view.servicesTabView import ServicesTabView
from py.view.targetTabView import TargetTabView

C_RESET = "\033[0m"
C_BOLD = "\033[1m"
C_RED = "\033[91m"
C_GREEN = "\033[92m"
C_YELLOW = "\033[93m"
C_BLUE = "\033[34m"
C_CYAN = "\033[96m"

ANSI_STRIP_RE = re.compile(r"\x1b\[[0-9;]*[mK]")
MISSING_PKG_RE = re.compile(r"\[(MISS|OPT)\]\s+(\S+)\s+->\s+pkg:\s+(.+)")
INTERACTIVE_TERMINAL_STEPS = {"01bMenuconfig", "06BuildImage", "07RunQemu"}


class MainController:
    """Coordinates ConfigModel, I18nModel, CheckEnv, and all 7 MainWindow tabs."""

    def __init__(self, projectRoot: Optional[Path] = None) -> None:
        self.model = ConfigModel(projectRoot=projectRoot)
        self.i18n = I18nModel(projectRoot=self.model.projectRoot)
        self.root = tk.Tk()

        callbacks = {
            "onLoadPreset": self.handleLoadPreset,
            "onSaveConfig": self.handleSaveConfig,
            "onCheckEnv": self.handleCheckEnv,
            "onLanguageChange": self.handleLanguageChange,
        }
        self.view = MainWindow(self.root, i18n=self.i18n, callbacks=callbacks)

        self.targetTab = TargetTabView(
            parent=self.view.tabFrames["target"],
            i18n=self.i18n,
            onApplyArchDefaults=self.handleApplyArchDefaults,
        )
        self.kernelTab = KernelTabView(
            parent=self.view.tabFrames["kernel"],
            i18n=self.i18n,
        )
        self.securityTab = SecurityTabView(
            parent=self.view.tabFrames["security"],
            i18n=self.i18n,
        )
        self.networkTab = NetworkTabView(
            parent=self.view.tabFrames["network"],
            i18n=self.i18n,
        )
        self.servicesTab = ServicesTabView(
            parent=self.view.tabFrames["services"],
            i18n=self.i18n,
        )
        self.ideTab = IdeTabView(
            parent=self.view.tabFrames["ide"],
            i18n=self.i18n,
        )
        self.buildTab = BuildTabView(
            parent=self.view.tabFrames["build"],
            i18n=self.i18n,
            onRunPipelineStep=self.handleRunPipelineStep,
        )

        self.allTabViews: List[Any] = [
            self.targetTab,
            self.kernelTab,
            self.securityTab,
            self.networkTab,
            self.servicesTab,
            self.ideTab,
            self.buildTab,
        ]
        for tabView in self.allTabViews:
            self.view.registerTranslatableView(tabView)

        self._initializeState()

    def _populateAllTabs(self, cfg: dict) -> None:
        for tabView in self.allTabViews:
            tabView.populateFromConfig(cfg)

    def _initializeState(self) -> None:
        cfg = self.model.loadActiveConfig()

        savedLang = self.model.getValue("meta.uiLanguage", "")
        if savedLang:
            self.i18n.setLanguage(savedLang)
        else:
            self.model.setValue("meta.uiLanguage", self.i18n.currentLang)
            self.model.saveActiveConfig()

        self._populateAllTabs(cfg)
        self.view.applyTranslations()

        presets = [p.name for p in self.model.listPublicPresets()]
        self.view.setPublicPresets(presets)

        presetName = cfg.get("meta", {}).get("presetName", "Unknown")
        arch = cfg.get("target", {}).get("arch", "unknown")
        self.view.setStatus(
            f"{self.i18n.t('toolbar.status_ready')} | {presetName} ({arch}) | Lang: {self.i18n.currentLang}"
        )
        self.view.appendLog(
            f"{C_CYAN}[INIT]{C_RESET} Loaded {self.model.activeConfigPath} (UI Language: {C_BOLD}{self.i18n.currentLang}{C_RESET})"
        )

    def _syncViewsToModel(self) -> None:
        """Collect all 7 active tab widget values into ConfigModel."""
        for tabView in self.allTabViews:
            for dotPath, value in tabView.collectToUpdates().items():
                self.model.setValue(dotPath, value)

    def handleApplyArchDefaults(self, arch: str) -> None:
        self._syncViewsToModel()
        self.view.appendLog(
            f"{C_CYAN}[TARGET]{C_RESET} Applied architecture defaults for '{C_BOLD}{arch}{C_RESET}'."
        )

    def handleLanguageChange(self, langCode: str) -> None:
        self._syncViewsToModel()
        applied = self.i18n.setLanguage(langCode)
        self.model.setValue("meta.uiLanguage", applied)
        self.model.saveActiveConfig()
        self.view.applyTranslations()

        arch = self.model.getValue("target.arch", "unknown")
        presetName = self.model.getValue("meta.presetName", "Custom Active")
        self.view.setStatus(
            f"{self.i18n.t('toolbar.status_ready')} | {presetName} ({arch}) | Lang: {applied}"
        )
        self.view.appendLog(f"{C_CYAN}[I18N]{C_RESET} Switched UI language to '{C_BOLD}{applied}{C_RESET}'.")

    def handleLoadPreset(self, presetFilename: str) -> None:
        presetPath = self.model.publicPresetsDir / presetFilename
        if not presetPath.is_file():
            self.view.appendLog(f"{C_RED}[ERROR]{C_RESET} Preset not found: {presetFilename}")
            return

        cfg = self.model.loadPreset(presetPath)
        self.model.saveActiveConfig()
        self._populateAllTabs(cfg)

        arch = cfg.get("target", {}).get("arch", "unknown")
        self.view.setStatus(f"Loaded preset: {presetFilename} ({arch})")
        self.view.appendLog(f"{C_GREEN}[PRESET]{C_RESET} Applied '{presetFilename}' -> presets/customActive.json")

    def handleSaveConfig(self) -> bool:
        self._syncViewsToModel()
        errors = self.model.validate()
        if errors:
            for err in errors:
                self.view.appendLog(f"{C_RED}[VALIDATION ERROR]{C_RESET} {err}")
            self.view.setStatus("Save aborted: validation errors detected.")
            return False

        savedPath = self.model.saveActiveConfig()
        arch = self.model.getValue("target.arch", "unknown")
        presetName = self.model.getValue("meta.presetName", "Custom Active")
        self.view.setStatus(
            f"{self.i18n.t('toolbar.status_saved')} | {presetName} ({arch}) | Lang: {self.i18n.currentLang}"
        )
        self.view.appendLog(f"{C_GREEN}[SAVE]{C_RESET} Configuration written to {savedPath}")
        return True
    @staticmethod
    def _buildTerminalCommand(shellCommand: str, windowTitle: str) -> Optional[List[str]]:
        """Return argument vector to run shellCommand inside a focused desktop terminal."""
        candidates: List[Tuple[str, List[str]]] = [
            ("xfce4-terminal", ["--title", windowTitle, "-x", "bash", "-lc", shellCommand]),
            ("gnome-terminal", ["--window", "--title", windowTitle, "--", "bash", "-lc", shellCommand]),
            ("konsole", ["-p", f"tabtitle={windowTitle}", "-e", "bash", "-lc", shellCommand]),
            ("mate-terminal", ["--window", "--title", windowTitle, "-x", "bash", "-lc", shellCommand]),
            ("lxterminal", ["-t", windowTitle, "-e", "bash", "-lc", shellCommand]),
            ("tilix", ["-t", windowTitle, "-e", "bash", "-lc", shellCommand]),
            ("x-terminal-emulator", ["-T", windowTitle, "-e", "bash", "-lc", shellCommand]),
            ("xterm", ["-T", windowTitle, "-e", "bash", "-lc", shellCommand]),
        ]
        for binaryName, args in candidates:
            resolved = shutil.which(binaryName)
            if resolved:
                return [resolved, *args]
        return None

    def _focusTerminalWindow(self, windowTitle: str) -> None:
        """Bring the terminal window to the foreground on X11/Wayland desktops."""
        time.sleep(0.30)
        if shutil.which("wmctrl"):
            subprocess.run(["wmctrl", "-a", windowTitle], capture_output=True)
        elif shutil.which("xdotool"):
            res = subprocess.run(
                ["xdotool", "search", "--name", windowTitle],
                capture_output=True,
                text=True,
            )
            winIds = [w.strip() for w in res.stdout.splitlines() if w.strip()]
            if winIds:
                subprocess.run(["xdotool", "windowactivate", "--sync", winIds[-1]], capture_output=True)
            else:
                self.root.after(0, self.root.lower)
        else:
            self.root.after(0, self.root.lower)

    def _runPipelineStepInTerminal(self, stepId: str, taskScript: Path) -> None:
        quotedRoot = shlex.quote(str(self.model.projectRoot))
        quotedScript = shlex.quote(str(taskScript))
        envPrefix = "ROOTCRAFT_AUTO_FETCH=1 " if stepId == "06BuildImage" else ""
        windowTitle = f"RootCraft — {stepId}"

        wrappedCmd = (
            f"printf '\\033]0;{windowTitle}\\007'; "
            f"cd {quotedRoot} && "
            f"{envPrefix}bash {quotedScript}; "
            f"exitCode=$?; "
            f"echo ''; "
            f"if [ $exitCode -eq 0 ]; then "
            f"  printf '\\033[92m[OK] {stepId} finished successfully.\\033[0m\\n'; "
            f"else "
            f"  printf '\\033[91m[FAIL] {stepId} exited with code %s.\\033[0m\\n' \"$exitCode\"; "
            f"fi; "
            f"read -r -p 'Press Enter to close this terminal...'"
        )

        termCmd = self._buildTerminalCommand(wrappedCmd, windowTitle)
        if not termCmd:
            self.view.appendLog(
                f"{C_RED}[ERROR]{C_RESET} No desktop terminal emulator found (install xterm or xfce4-terminal), "
                f"or run manually: {C_YELLOW}{envPrefix}bash sh/tasks/{stepId}.sh{C_RESET}"
            )
            self.view.setStatus(f"No terminal emulator found for {stepId}")
            return

        self.view.setStatus(f"Opened external terminal for: {stepId} ...")
        self.view.appendLog(
            f"\n{C_CYAN}[TERMINAL]{C_RESET} Launched interactive terminal for {C_BOLD}sh/tasks/{stepId}.sh{C_RESET}"
        )

        def monitorTerminal() -> None:
            threading.Thread(
                target=self._focusTerminalWindow,
                args=(windowTitle,),
                daemon=True,
            ).start()
            proc = subprocess.run(termCmd, cwd=str(self.model.projectRoot))

            def onTerminalClosed() -> None:
                if proc.returncode == 0:
                    self.view.appendLog(f"{C_GREEN}[OK]{C_RESET} Interactive terminal session for '{stepId}' closed.")
                    self.view.setStatus(f"Terminal session closed: {stepId}")
                else:
                    self.view.appendLog(
                        f"{C_YELLOW}[INFO]{C_RESET} Terminal process for '{stepId}' exited (code {proc.returncode})."
                    )
                    self.view.setStatus(f"Terminal closed: {stepId}")

            self.root.after(0, onTerminalClosed)

        threading.Thread(target=monitorTerminal, daemon=True).start()
    def handleRunPipelineStep(self, stepId: str) -> None:
        if not self.handleSaveConfig():
            return

        taskScript = self.model.projectRoot / "sh" / "tasks" / f"{stepId}.sh"
        if not taskScript.is_file():
            self.view.appendLog(
                f"{C_YELLOW}[PIPELINE]{C_RESET} Worker script 'sh/tasks/{stepId}.sh' is scheduled for Step 5. "
                f"Active configuration validated and saved."
            )
            self.view.setStatus(f"Pipeline step {stepId} ready (Step 5 worker pending)")
            return

        if stepId in INTERACTIVE_TERMINAL_STEPS:
            self._runPipelineStepInTerminal(stepId, taskScript)
            return

        self.view.setStatus(f"Running pipeline step: {stepId} ...")
        self.view.appendLog(f"\n{C_BLUE}[PIPELINE]{C_RESET} Executing sh/tasks/{stepId}.sh ...")

        def worker() -> None:
            env = os.environ.copy()
            env["FORCE_COLOR"] = "1"
            proc = subprocess.run(
                ["bash", str(taskScript)],
                cwd=str(self.model.projectRoot),
                capture_output=True,
                text=True,
                env=env,
            )
            output = (proc.stdout + proc.stderr).strip()

            def onDone() -> None:
                if output:
                    for line in output.splitlines():
                        self.view.appendLog(line)
                if proc.returncode == 0:
                    self.view.appendLog(f"{C_GREEN}[OK]{C_RESET} Pipeline step '{stepId}' completed.")
                    self.view.setStatus(f"Completed: {stepId}")
                else:
                    self.view.appendLog(
                        f"{C_RED}[FAIL]{C_RESET} Pipeline step '{stepId}' exited with code {proc.returncode}."
                    )
                    self.view.setStatus(f"Failed: {stepId} (exit {proc.returncode})")

            self.root.after(0, onDone)

        threading.Thread(target=worker, daemon=True).start()

    @staticmethod
    def _parseMissingPackages(rawOutput: str) -> List[Tuple[str, str, bool]]:
        plain = ANSI_STRIP_RE.sub("", rawOutput)
        seen = set()
        packages: List[Tuple[str, str, bool]] = []

        for line in plain.splitlines():
            match = MISSING_PKG_RE.search(line)
            if not match:
                continue
            tag, toolName, pkgTokens = match.groups()
            isReq = tag == "MISS"
            statusLabel = f"REQUIRED for {toolName}" if isReq else f"OPTIONAL for {toolName}"
            for singlePkg in pkgTokens.strip().split():
                if singlePkg not in seen:
                    seen.add(singlePkg)
                    packages.append((singlePkg, statusLabel, isReq))

        return packages

    def _installSelectedPackages(self, packages: List[str]) -> None:
        pkgListStr = " ".join(packages)
        self.view.setStatus(f"Installing packages: {pkgListStr} ...")
        self.view.appendLog(f"\n{C_CYAN}[APT]{C_RESET} Installing selected packages: {C_BOLD}{pkgListStr}{C_RESET}")

        def installWorker() -> None:
            if shutil.which("pkexec"):
                cmd = ["pkexec", "apt-get", "install", "-y", *packages]
            elif os.geteuid() == 0:
                cmd = ["apt-get", "install", "-y", *packages]
            else:
                cmd = ["sudo", "-n", "apt-get", "install", "-y", *packages]

            proc = subprocess.run(cmd, capture_output=True, text=True)
            output = (proc.stdout + proc.stderr).strip()

            def onFinished() -> None:
                if output:
                    for line in output.splitlines():
                        self.view.appendLog(line)
                if proc.returncode == 0:
                    self.view.appendLog(f"{C_GREEN}[OK]{C_RESET} Package installation completed.")
                    self.view.setStatus("Packages installed. Re-checking environment...")
                    self.handleCheckEnv(promptInstall=False)
                else:
                    self.view.appendLog(
                        f"{C_RED}[FAIL]{C_RESET} Installation exited with code {proc.returncode}. "
                        f"You can also run: {C_YELLOW}sudo apt-get install -y {pkgListStr}{C_RESET}"
                    )
                    self.view.setStatus("Package installation failed or canceled.")

            self.root.after(0, onFinished)

        threading.Thread(target=installWorker, daemon=True).start()

    def handleCheckEnv(self, promptInstall: bool = True) -> None:
        checkScript = self.model.projectRoot / "scripts" / "checkEnv.sh"
        if not checkScript.is_file():
            self.view.appendLog(f"{C_RED}[ERROR]{C_RESET} Missing environment script: {checkScript}")
            return

        self.view.setStatus("Running scripts/checkEnv.sh --check ...")
        self.view.appendLog(f"\n{C_BLUE}[CHECK ENV]{C_RESET} Running Debian host environment check...")

        def worker() -> None:
            env = os.environ.copy()
            env["FORCE_COLOR"] = "1"
            proc = subprocess.run(
                ["bash", str(checkScript), "--check"],
                cwd=str(self.model.projectRoot),
                capture_output=True,
                text=True,
                env=env,
            )
            rawOut = proc.stdout + proc.stderr

            def onComplete() -> None:
                for line in rawOut.splitlines():
                    self.view.appendLog(line)

                missingPkgs = self._parseMissingPackages(rawOut)
                if proc.returncode == 0 and not missingPkgs:
                    self.view.setStatus("Host Environment: READY (All required & optional packages installed)")
                elif proc.returncode == 0:
                    self.view.setStatus(f"Host Environment: READY ({len(missingPkgs)} optional packages available)")
                else:
                    self.view.setStatus("Host Environment: Missing required packages")

                if promptInstall and missingPkgs:
                    selected = self.view.showPackageChecklistDialog(missingPkgs)
                    if selected:
                        self._installSelectedPackages(selected)
                    else:
                        self.view.appendLog(f"{C_YELLOW}[INFO]{C_RESET} Package installation skipped.")

            self.root.after(0, onComplete)

        threading.Thread(target=worker, daemon=True).start()

    def run(self) -> None:
        self.root.mainloop()
