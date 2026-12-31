#!/usr/bin/env python3
"""Cross-platform validator for win-clean configuration, safety guardrails, and PowerShell structure."""

from __future__ import annotations

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CONFIG_PATH = REPO_ROOT / "config" / "tweaks.json"

REQUIRED_FILES = [
    "README.md",
    "CHANGELOG.md",
    "LICENSE",
    "CONTRIBUTING.md",
    "SECURITY.md",
    ".gitignore",
    "win-clean.bat",
    "assets/banner.svg",
    "assets/workflow.svg",
    "config/tweaks.json",
    "src/WinClean.Common.psm1",
    "src/Invoke-WinClean.ps1",
    "src/Restore-Defaults.ps1",
    ".github/workflows/ci.yml",
    ".github/PULL_REQUEST_TEMPLATE.md",
    ".github/ISSUE_TEMPLATE/bug_report.yml",
    ".github/ISSUE_TEMPLATE/tweak_request.yml",
    ".github/ISSUE_TEMPLATE/config.yml",
]

VALID_PROFILES = {"safe", "balanced", "performance"}
VALID_REG_TYPES = {"DWord", "String", "QWord", "ExpandString"}
VALID_STARTUP_TYPES = {"Disabled", "Manual", "Automatic"}
VALID_RISKS = {"low", "medium"}

FORBIDDEN_SERVICES = {
    "windefend",
    "msmpeng",
    "sense",
    "securityhealthservice",
    "wscsvc",
    "mpssvc",
    "bfe",
    "wuauserv",
    "cryptsvc",
    "bits",
    "audiosrv",
    "dhcp",
    "dnscache",
}

FORBIDDEN_APPX = {
    "microsoft.windowsstore",
    "microsoft.desktopappinstaller",
    "microsoft.vclibs",
    "microsoft.ui.xaml",
    "microsoft.windowsterminal",
    "microsoft.secHealthui",
}


def fail(msg: str, errors: list[str]) -> None:
    errors.append(msg)


def validate_required_files(errors: list[str]) -> None:
    for rel in REQUIRED_FILES:
        if not (REPO_ROOT / rel).is_file():
            fail(f"Missing required file: {rel}", errors)


def validate_config(errors: list[str]) -> None:
    if not CONFIG_PATH.is_file():
        return

    try:
        data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        fail(f"Invalid JSON in config/tweaks.json: {exc}", errors)
        return

    for key in ("version", "profiles", "registry", "services", "scheduledTasks", "appxPackages"):
        if key not in data:
            fail(f"config/tweaks.json missing top-level key: {key}", errors)

    seen_ids: set[str] = set()

    def check_id(entry: dict, section: str) -> None:
        entry_id = entry.get("id")
        if not entry_id or not isinstance(entry_id, str):
            fail(f"{section}: entry missing string 'id'", errors)
            return
        if entry_id in seen_ids:
            fail(f"Duplicate tweak id: {entry_id}", errors)
        seen_ids.add(entry_id)

    def check_profiles(entry: dict, section: str) -> None:
        profiles = entry.get("profiles")
        if not isinstance(profiles, list) or not profiles:
            fail(f"{section}/{entry.get('id')}: 'profiles' must be a non-empty list", errors)
            return
        unknown = set(profiles) - VALID_PROFILES
        if unknown:
            fail(f"{section}/{entry.get('id')}: invalid profiles {sorted(unknown)}", errors)

    # Registry
    for entry in data.get("registry", []):
        check_id(entry, "registry")
        check_profiles(entry, "registry")
        path = entry.get("path", "")
        if not (path.startswith("HKLM:\\") or path.startswith("HKCU:\\")):
            fail(f"registry/{entry.get('id')}: path must start with HKLM:\\ or HKCU:\\ (got {path!r})", errors)
        if "Windows Defender" in path or "Security Center" in path:
            fail(f"SAFETY VIOLATION: registry/{entry.get('id')} touches security path {path!r}", errors)
        if not entry.get("name"):
            fail(f"registry/{entry.get('id')}: missing 'name'", errors)
        reg_type = entry.get("type")
        if reg_type not in VALID_REG_TYPES:
            fail(f"registry/{entry.get('id')}: invalid type {reg_type!r}", errors)
        if "value" not in entry:
            fail(f"registry/{entry.get('id')}: missing 'value'", errors)
        elif reg_type in {"DWord", "QWord"} and not isinstance(entry["value"], int):
            fail(f"registry/{entry.get('id')}: {reg_type} value must be an integer", errors)
        elif reg_type in {"String", "ExpandString"} and not isinstance(entry["value"], str):
            fail(f"registry/{entry.get('id')}: {reg_type} value must be a string", errors)
        if entry.get("risk") not in VALID_RISKS:
            fail(f"registry/{entry.get('id')}: invalid risk {entry.get('risk')!r}", errors)

    # Services
    for entry in data.get("services", []):
        check_id(entry, "services")
        check_profiles(entry, "services")
        svc_name = entry.get("name", "")
        if not svc_name:
            fail(f"services/{entry.get('id')}: missing 'name'", errors)
        if svc_name.lower() in FORBIDDEN_SERVICES:
            fail(f"SAFETY VIOLATION: services/{entry.get('id')} targets critical service {svc_name!r}", errors)
        if entry.get("startupType") not in VALID_STARTUP_TYPES:
            fail(f"services/{entry.get('id')}: invalid startupType {entry.get('startupType')!r}", errors)
        if entry.get("risk") not in VALID_RISKS:
            fail(f"services/{entry.get('id')}: invalid risk {entry.get('risk')!r}", errors)

    # Scheduled tasks
    for entry in data.get("scheduledTasks", []):
        check_id(entry, "scheduledTasks")
        check_profiles(entry, "scheduledTasks")
        task_path = entry.get("path", "")
        if not (task_path.startswith("\\") and task_path.endswith("\\")):
            fail(f"scheduledTasks/{entry.get('id')}: path must start and end with '\\' (got {task_path!r})", errors)
        if not entry.get("name"):
            fail(f"scheduledTasks/{entry.get('id')}: missing 'name'", errors)
        if "Windows Defender" in task_path:
            fail(f"SAFETY VIOLATION: scheduledTasks/{entry.get('id')} touches Defender task path", errors)
        if entry.get("risk") not in VALID_RISKS:
            fail(f"scheduledTasks/{entry.get('id')}: invalid risk {entry.get('risk')!r}", errors)

    # Optional AppX packages
    for entry in data.get("appxPackages", []):
        check_id(entry, "appxPackages")
        pattern = entry.get("pattern", "")
        if not pattern:
            fail(f"appxPackages/{entry.get('id')}: missing 'pattern'", errors)
        lower = pattern.lower()
        if any(f.lower() in lower for f in FORBIDDEN_APPX):
            fail(f"SAFETY VIOLATION: appxPackages/{entry.get('id')} targets protected package {pattern!r}", errors)


def strip_ps_comments_and_strings(text: str) -> str:
    """Lightweight tokenizer to check balanced braces/parens in PowerShell files."""
    # Remove block comments <# ... #>
    text = re.sub(r"<#.*?#>", "", text, flags=re.DOTALL)
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "'":
            i += 1
            while i < n:
                if text[i] == "'":
                    if i + 1 < n and text[i + 1] == "'":
                        i += 2
                        continue
                    i += 1
                    break
                i += 1
            out.append("''")
            continue
        if ch == '"':
            i += 1
            while i < n:
                if text[i] == "`" and i + 1 < n:
                    i += 2
                    continue
                if text[i] == '"':
                    i += 1
                    break
                i += 1
            out.append('""')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def validate_powershell_files(errors: list[str]) -> None:
    ps_files = sorted((REPO_ROOT / "src").glob("*.ps*1"))
    if not ps_files:
        fail("No PowerShell files found in src/", errors)
        return

    for path in ps_files:
        content = path.read_text(encoding="utf-8")
        cleaned = strip_ps_comments_and_strings(content)
        for open_c, close_c, label in [("{", "}", "braces"), ("(", ")", "parentheses")]:
            delta = cleaned.count(open_c) - cleaned.count(close_c)
            if delta != 0:
                fail(f"{path.relative_to(REPO_ROOT)}: unbalanced {label} (diff={delta})", errors)

    # Verify all exported functions in module actually have function definitions
    module_path = REPO_ROOT / "src" / "WinClean.Common.psm1"
    if module_path.is_file():
        mod_text = module_path.read_text(encoding="utf-8")
        defined = set(re.findall(r"^\s*function\s+([A-Za-z0-9\-]+)\s*\{", mod_text, flags=re.MULTILINE))
        export_match = re.search(r"Export-ModuleMember\s+-Function\s+@\((.*?)\)", mod_text, flags=re.DOTALL)
        if not export_match:
            fail("src/WinClean.Common.psm1 missing Export-ModuleMember -Function @(...)", errors)
        else:
            exported = set(re.findall(r"'([A-Za-z0-9\-]+)'", export_match.group(1)))
            missing = exported - defined
            if missing:
                fail(f"Exported functions not defined in module: {sorted(missing)}", errors)


def validate_svgs(errors: list[str]) -> None:
    svg_files = sorted((REPO_ROOT / "assets").glob("*.svg"))
    if not svg_files:
        fail("No SVG assets found in assets/", errors)
        return
    for svg in svg_files:
        try:
            root = ET.fromstring(svg.read_text(encoding="utf-8"))
        except ET.ParseError as exc:
            fail(f"{svg.relative_to(REPO_ROOT)}: invalid XML ({exc})", errors)
            continue
        if not root.tag.endswith("svg"):
            fail(f"{svg.relative_to(REPO_ROOT)}: root element is not <svg>", errors)


def main() -> int:
    errors: list[str] = []
    validate_required_files(errors)
    validate_config(errors)
    validate_powershell_files(errors)
    validate_svgs(errors)

    if errors:
        print("VALIDATION FAILED:")
        for err in errors:
            print(f"  - {err}")
        return 1

    data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    print("VALIDATION PASSED:")
    print(f"  - Registry tweaks:  {len(data['registry'])}")
    print(f"  - Service tweaks:   {len(data['services'])}")
    print(f"  - Scheduled tasks:  {len(data['scheduledTasks'])}")
    print(f"  - Optional AppX:    {len(data['appxPackages'])}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
