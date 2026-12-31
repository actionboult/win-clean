# win-clean

A transparent, **reversible** Windows 10/11 utility that reduces Microsoft telemetry, ads, background bloat, and temporary junk files to keep your laptop lighter and faster — without breaking Windows Security, Windows Update, or the Microsoft Store.

> **Why another debloat repo?**
> Many "speedup" scripts blindly delete system components, disable Windows Defender, or run obfuscated binaries. `win-clean` keeps every tweak **declarative** in [`config/tweaks.json`](config/tweaks.json), **backs up original state before every edit**, supports **dry-run previews**, and includes a one-command **restore**.

## Features

- **Three risk-tiered profiles** (`safe`, `balanced`, `performance`)
- **Telemetry & ad reduction** (DiagTrack, CEIP, Feedback prompts, Advertising ID, Tailored Experiences, Activity History, Consumer Features, lock screen/Start suggestions)
- **Background & AI extras control** (optional `balanced`/`performance` policies for Edge startup boost & background mode, Bing Start search, Widgets, Copilot, and Recall)
- **Safe cache & temp cleanup** (`%TEMP%`, `C:\Windows\Temp`, optional Windows Update download cache, Delivery Optimization cache, DNS flush)
- **Opt-in AppX bloat removal** (never removes apps unless you explicitly choose it)
- **Read-only startup app audit & status checker**
- **Automatic rollback backup** (`backups/backup-*.json`) + optional **System Restore Point**

## What `win-clean` Intentionally Does NOT Touch

- Windows Defender / Microsoft Security (`WinDefend`, `MsMpEng`, `SecurityHealthService`)
- Windows Firewall (`mpssvc`)
- Core Windows Update service (`wuauserv` is only briefly paused/restarted if you pass `-ClearUpdateCache`)
- Networking & audio services (`Dhcp`, `Dnscache`, `Audiosrv`)
- Microsoft Store, `winget` (`DesktopAppInstaller`), Terminal, VC++/UI runtimes

## Quick Start

### Option 1: Double-click launcher (Interactive Menu)

1. Download or clone this repository.
2. Double-click **`win-clean.bat`** (it will prompt for Administrator privileges).
3. Start with **`[1] Preview Safe cleanup (Dry Run)`**, then run **`[2] Apply Safe profile + temp cleanup`**.

### Option 2: PowerShell CLI

Open PowerShell as Administrator in the repository folder:

```powershell
# 1. Preview changes without modifying anything (safe to run without Admin)
.\src\Invoke-WinClean.ps1 -Profile safe -DryRun -CleanTemp

# 2. Check current tracker/privacy status (read-only)
.\src\Invoke-WinClean.ps1 -Status -Profile balanced

# 3. Audit startup apps slowing boot (read-only)
.\src\Invoke-WinClean.ps1 -StartupAudit

# 4. Apply Safe profile + temp cleanup (Recommended)
.\src\Invoke-WinClean.ps1 -Profile safe -CleanTemp

# 5. Apply Balanced profile + temp cleanup (adds Edge/Bing/Widgets/Copilot/Recall policies)
.\src\Invoke-WinClean.ps1 -Profile balanced -CleanTemp

# 6. Apply Performance profile + deeper cleanup (includes SysMain -> Manual, UI timings)
.\src\Invoke-WinClean.ps1 -Profile performance -CleanTemp -ClearUpdateCache

# 7. Optionally remove promotional Microsoft AppX bloat apps
.\src\Invoke-WinClean.ps1 -RemoveBloatApps
```

> **Note:** If PowerShell blocks script execution, run:
> `powershell -ExecutionPolicy Bypass -File .\src\Invoke-WinClean.ps1 -Profile safe -DryRun`

## Profiles

| Profile | What it changes | Risk |
| --- | --- | --- |
| `safe` | Telemetry/feedback/ad-tracking registry policies, Consumer Features & Explorer ads, `DiagTrack`/`dmwappushservice`/`RetailDemo` disabled, core CEIP/Compatibility Appraiser tasks disabled, Edge diagnostic reporting off. | Low |
| `balanced` | Everything in `safe`, plus Edge startup boost & background mode off, Bing web search & Start suggestions off, Widgets/Copilot/Recall policies off, Delivery Optimization P2P upload off, `WerSvc` -> `Manual`, `MapsBroker`/`Fax` disabled. | Low |
| `performance` | Everything in `balanced`, plus `MenuShowDelay` tuned to 100ms, Explorer startup delay removed, legacy UWP background apps restricted, `SysMain` -> `Manual` (recommended primarily for SSD laptops; revert on HDDs). | Low–Medium |

## Undoing Changes (Restore)

Every run that modifies settings creates a JSON backup under `backups/`. To revert the latest backup:

```powershell
.\src\Restore-Defaults.ps1
```

Or restore a specific backup file:

```powershell
.\src\Restore-Defaults.ps1 -BackupFile .\backups\backup-20261231-120000.json
```

You can also use Windows **System Restore** (`rstrui.exe`) and select the `win-clean backup` restore point created before running.

## Repository Layout

```text
win-clean/
├── win-clean.bat                 # Double-click launcher with UAC prompt
├── config/
│   └── tweaks.json               # Declarative list of all tweaks & optional AppX apps
├── src/
│   ├── Invoke-WinClean.ps1       # Interactive menu & CLI entry point
│   ├── WinClean.Common.psm1      # Core module (backups, registry, services, tasks, cleanup)
│   └── Restore-Defaults.ps1      # One-command rollback wrapper
├── tests/
│   └── validate_repo.py          # Config schema & Defender/Store safety guardrail checks
├── .github/workflows/
│   └── ci.yml                    # GitHub Actions validation + PowerShell lint
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE                       # MIT
```

## Notes & Honest Caveats

- On **Windows 10/11 Home and Pro**, Microsoft enforces a minimum diagnostic level (`1` / Required diagnostic data) even when `AllowTelemetry` is set to `0`. Setting `0` ensures the lowest permitted level.
- Major Windows feature updates may reset some registry keys or scheduled tasks — re-run `-Status` or `-Profile safe` after major upgrades.
- Restart your laptop after applying or restoring changes for all policies to take full effect.

## Verification

Run the cross-platform config and safety validator locally:

```bash
python3 tests/validate_repo.py
```

## License

[MIT](LICENSE)
