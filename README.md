<div align="center">

<img src="assets/banner.svg" alt="win-clean — Strip Windows trackers, ads &amp; bloat, keep everything else safe" width="100%" />

<br />

<p>
  <a href="https://github.com/actionboult/win-clean/releases/latest"><img src="https://img.shields.io/github/v/release/actionboult/win-clean?style=for-the-badge&color=34D399&label=Release" alt="Latest Release" /></a>
  <a href="https://github.com/actionboult/win-clean/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/actionboult/win-clean/ci.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=CI" alt="CI Status" /></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=for-the-badge&logo=windows&logoColor=white" alt="Windows 10 and 11" />
  <img src="https://img.shields.io/badge/PowerShell-5.1%2B-38BDF8?style=for-the-badge&logo=powershell&logoColor=0B1220" alt="PowerShell 5.1+" />
  <img src="https://img.shields.io/badge/Reversible-100%25-10B981?style=for-the-badge" alt="100% Reversible" />
  <img src="https://img.shields.io/badge/License-MIT-1E293B?style=for-the-badge" alt="MIT License" />
</p>

<p>
  <strong>A transparent, auditable, one-command-undo Windows privacy &amp; speedup toolkit.</strong><br />
  No sketchy executables. No broken Defender. No guesswork.
</p>

<p>
  <a href="https://github.com/actionboult/win-clean/releases/latest/download/win-clean-v1.0.0.zip"><img src="https://img.shields.io/badge/%E2%AC%87%20Download%20win--clean-v1.0.0%20(.zip)-0078D4?style=for-the-badge" alt="Download win-clean v1.0.0 ZIP" /></a>
  &nbsp;
  <a href="https://github.com/actionboult/win-clean/releases/latest"><img src="https://img.shields.io/badge/All%20Releases-GitHub-1E293B?style=for-the-badge&logo=github&logoColor=white" alt="View Releases" /></a>
</p>

<p>
  <a href="#download">Download</a> &nbsp;&bull;&nbsp;
  <a href="#how-it-works">How It Works</a> &nbsp;&bull;&nbsp;
  <a href="#profiles">Profiles</a> &nbsp;&bull;&nbsp;
  <a href="#quick-start">Quick Start</a> &nbsp;&bull;&nbsp;
  <a href="#cleaned-vs-protected">Safety</a> &nbsp;&bull;&nbsp;
  <a href="#undo-anytime">Undo</a> &nbsp;&bull;&nbsp;
  <a href="#faq">FAQ</a>
</p>

</div>

---

## Download

Grab the ready-to-run package from [**GitHub Releases**](https://github.com/actionboult/win-clean/releases/latest) — no installation or compiling needed:

| Package | Link | Notes |
| :--- | :--- | :--- |
| **Ready-to-run ZIP (`v1.0.0`)** | [`win-clean-v1.0.0.zip`](https://github.com/actionboult/win-clean/releases/latest/download/win-clean-v1.0.0.zip) | Extract and double-click **`win-clean.bat`** |
| **Latest `main` branch** | [`Source ZIP`](https://github.com/actionboult/win-clean/archive/refs/heads/main.zip) | Always reflects newest commits |

---

## Why `win-clean`?

Most Windows "debloat" scripts bury dozens of destructive commands inside opaque scripts, silently kill Windows Security, or give you no way back if something breaks.

**`win-clean` takes the opposite approach:**

| Principle | How `win-clean` delivers it |
| :--- | :--- |
| **Transparent** | Every single tweak lives in plain, human-readable [`config/tweaks.json`](config/tweaks.json) — zero obfuscation or hidden downloads. |
| **Reversible** | Saves exact pre-change values to `backups/backup-*.json` and attempts a Windows System Restore Point before editing anything. |
| **Preview-first** | Run `-DryRun` (or menu option `[1]`) to see every change before a single byte is touched. |
| **Defender-safe** | Automated CI checks in [`tests/validate_repo.py`](tests/validate_repo.py) hard-block rules touching Defender, Firewall, core Windows Update, or the Microsoft Store. |
| **Zero bloat** | Pure PowerShell (`5.1+` & `7+`) with zero third-party installers or background agents. |

---

## How It Works

<div align="center">
  <img src="assets/workflow.svg" alt="4-step workflow: Safety Net First, Read Declarative Rules, Clean and Optimize, Verify or Rollback" width="100%" />
</div>

---

## Profiles

Pick the level that fits your laptop. Every tier includes everything from the tier above it.

| Capability | `safe` *(Recommended)* | `balanced` | `performance` |
| :--- | :---: | :---: | :---: |
| Stop core Windows telemetry (`AllowTelemetry`, `DiagTrack`, `dmwappushservice`) | :white_check_mark: | :white_check_mark: | :white_check_mark: |
| Disable Advertising ID, tailored experiences, feedback pop-ups & CEIP tasks | :white_check_mark: | :white_check_mark: | :white_check_mark: |
| Remove Start, lock screen, Explorer OneDrive & consumer app promos | :white_check_mark: | :white_check_mark: | :white_check_mark: |
| Disable Edge diagnostic & personalization reporting | :white_check_mark: | :white_check_mark: | :white_check_mark: |
| Disable Edge Startup Boost & background persistence | &mdash; | :white_check_mark: | :white_check_mark: |
| Disable Bing web search in Start menu & Widgets / News & Interests | &mdash; | :white_check_mark: | :white_check_mark: |
| Turn off Windows Copilot & Recall AI snapshot policies | &mdash; | :white_check_mark: | :white_check_mark: |
| Turn off P2P Windows Update uploads (`DODownloadMode = 0`) | &mdash; | :white_check_mark: | :white_check_mark: |
| Set `WerSvc` to `Manual`; disable `MapsBroker` & `Fax` | &mdash; | :white_check_mark: | :white_check_mark: |
| Snappier menus (`MenuShowDelay = 100`) & zero Explorer startup delay | &mdash; | &mdash; | :white_check_mark: |
| Restrict legacy UWP background apps & set `SysMain` to `Manual` *(SSD laptops)* | &mdash; | &mdash; | :white_check_mark: |
| **Risk Level** | **Low** | **Low** | **Low–Medium** |

> **Optional extras (never run automatically):** temporary file cleanup (`-CleanTemp`), Windows Update download cache clearing (`-ClearUpdateCache`), and promotional AppX app removal (`-RemoveBloatApps`).

---

## Quick Start

### Option 1: Double-Click Interactive Menu *(Easiest)*

1. **Clone or download** this repository to your Windows laptop.
2. Double-click **`win-clean.bat`** (accept the Administrator prompt).
3. Start with **`[1] Preview Safe cleanup (Dry Run)`**, then apply **`[2] Safe profile + temp cleanup`**.
4. **Restart Windows** so every policy takes full effect.

```text
  [1] Preview Safe cleanup (Dry Run - makes no changes)
  [2] Apply Safe profile + temp cleanup (Recommended)
  [3] Apply Balanced profile + temp cleanup (Edge/Bing/Widgets/AI policies)
  [4] Apply Performance profile + deep cache cleanup
  [5] Remove optional Microsoft bloat apps (interactive confirm)
  [6] Audit startup apps (read-only)
  [7] Check current tracker/privacy status (read-only)
  [8] Restore latest backup
  [0] Exit
```

### Option 2: PowerShell CLI *(Power Users)*

Open PowerShell as Administrator inside the repository folder:

```powershell
# Preview changes without modifying anything (works without Admin)
.\src\Invoke-WinClean.ps1 -Profile safe -DryRun -CleanTemp

# Check current privacy/tracker status (read-only)
.\src\Invoke-WinClean.ps1 -Status -Profile balanced

# Audit startup programs slowing boot (read-only)
.\src\Invoke-WinClean.ps1 -StartupAudit

# Apply Safe profile + safe temp/DNS cleanup (Recommended)
.\src\Invoke-WinClean.ps1 -Profile safe -CleanTemp

# Apply Balanced profile (adds Edge boost, Bing, Widgets, Copilot/Recall policies)
.\src\Invoke-WinClean.ps1 -Profile balanced -CleanTemp

# Apply Performance profile + deeper cache cleanup
.\src\Invoke-WinClean.ps1 -Profile performance -CleanTemp -ClearUpdateCache

# Optionally remove preinstalled promo AppX apps
.\src\Invoke-WinClean.ps1 -RemoveBloatApps
```

<details>
<summary><strong>If PowerShell blocks script execution</strong></summary>

<br />

Run with `-ExecutionPolicy Bypass` (applies only to this single run, without changing your system setting):

```powershell
powershell -ExecutionPolicy Bypass -File .\src\Invoke-WinClean.ps1 -Profile safe -DryRun
```

</details>

---

## Cleaned vs. Protected

<table>
<tr>
<th width="50%" align="left">&#9989; What <code>win-clean</code> Cleans &amp; Tunes</th>
<th width="50%" align="left">&#128737;&#65039; Intentionally Untouched (CI-Protected)</th>
</tr>
<tr>
<td valign="top">
<ul>
  <li><strong>34 Registry policies</strong> — telemetry, advertising ID, activity upload, feedback prompts, Start/lock-screen/Explorer ads, Edge, AI/Bing extras</li>
  <li><strong>7 Background services</strong> — <code>DiagTrack</code>, <code>dmwappushservice</code>, <code>RetailDemo</code>, <code>WerSvc</code>, <code>MapsBroker</code>, <code>Fax</code>, optional <code>SysMain</code></li>
  <li><strong>12 Scheduled tasks</strong> — Compatibility Appraiser, CEIP Consolidator/UsbCeip, feedback clients, error report queues <em>(disabled, never deleted)</em></li>
  <li><strong>12 Opt-in AppX apps</strong> — Clipchamp, Bing News/Weather, Solitaire, Feedback Hub, Tips, Get Help, Movies &amp; TV, Maps, etc.</li>
  <li><strong>Temp &amp; cache junk</strong> — <code>%TEMP%</code>, <code>C:\Windows\Temp</code>, Delivery Optimization cache, DNS cache, optional WU download cache</li>
</ul>
</td>
<td valign="top">
<ul>
  <li><strong>Windows Defender</strong> (<code>WinDefend</code>, <code>MsMpEng</code>, <code>Sense</code>, <code>SecurityHealthService</code>)</li>
  <li><strong>Windows Firewall &amp; BFE</strong> (<code>mpssvc</code>, <code>bfe</code>)</li>
  <li><strong>Core Windows Update</strong> (<code>wuauserv</code>, <code>cryptsvc</code>, <code>bits</code> — only briefly paused if you pass <code>-ClearUpdateCache</code>)</li>
  <li><strong>Networking &amp; Audio</strong> (<code>Dhcp</code>, <code>Dnscache</code>, <code>Audiosrv</code>)</li>
  <li><strong>Microsoft Store &amp; Runtimes</strong> — Store, <code>winget</code>, Terminal, <code>VCLibs</code>, <code>UI.Xaml</code></li>
</ul>
</td>
</tr>
</table>

---

## Undo Anytime

Every modifying run saves a snapshot under `backups/` so you can roll back cleanly in one command:

```powershell
# Restore the most recent backup
.\src\Restore-Defaults.ps1

# Restore a specific snapshot
.\src\Restore-Defaults.ps1 -BackupFile .\backups\backup-20261231-120000.json

# Preview what restore would revert without applying it
.\src\Restore-Defaults.ps1 -DryRun
```

> As a second safety net, open Windows **System Restore** (`rstrui.exe`) and select the **`win-clean backup`** restore point created before your run.

---

## Repository Structure

```text
win-clean/
├── win-clean.bat                   # Double-click Windows launcher (auto-UAC prompt)
├── assets/
│   ├── banner.svg                  # Vector hero banner
│   └── workflow.svg                # 4-step architecture visual
├── config/
│   └── tweaks.json                 # Single source of truth for all tweaks & optional apps
├── src/
│   ├── Invoke-WinClean.ps1         # Interactive menu & CLI entry point
│   ├── WinClean.Common.psm1        # Core engine (backup, registry, services, tasks, cleanup)
│   └── Restore-Defaults.ps1        # One-command rollback wrapper
├── tests/
│   └── validate_repo.py            # Schema, SVG, PowerShell & safety-guardrail validator
├── .github/
│   ├── workflows/ci.yml            # Ubuntu validator + Windows PowerShell AST/Lint CI
│   ├── ISSUE_TEMPLATE/             # Structured bug & tweak-request forms
│   └── PULL_REQUEST_TEMPLATE.md    # Safety verification checklist
├── CHANGELOG.md
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE                         # MIT
```

---

## FAQ

<details>
<summary><strong>Does Windows 10/11 Home allow setting telemetry completely to 0?</strong></summary>

<br />

Microsoft enforces a minimum of level `1` (*Required diagnostic data*) on Home and Pro editions, while Enterprise and Education honor `0` (*Security/off*). `win-clean` sets `AllowTelemetry = 0` so every edition runs at its lowest permitted level.

</details>

<details>
<summary><strong>Will Windows Updates undo some tweaks?</strong></summary>

<br />

Major feature updates occasionally reset scheduled tasks or registry values. Run `.\src\Invoke-WinClean.ps1 -Status -Profile safe` after a major Windows upgrade to check and re-apply anything reset.

</details>

<details>
<summary><strong>Should I use the <code>performance</code> profile on an HDD laptop?</strong></summary>

<br />

Stick to `safe` or `balanced` on mechanical hard drives (HDDs). The `performance` profile sets `SysMain` (Superfetch) to `Manual`, which helps reduce background churn on SSDs but can slightly slow app launches on HDDs.

</details>

<details>
<summary><strong>Why did System Restore Point creation show a warning?</strong></summary>

<br />

Windows limits automatic Restore Point creation to once every 24 hours, and some laptops ship with System Protection turned off. Even if that step warns, `win-clean` still writes your exact JSON rollback backup to `backups/`.

</details>

---

## Contributing & Verification

Pull requests for safe, reversible tweaks are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md) first, then verify locally:

```bash
python3 tests/validate_repo.py
```

## License

Released under the [MIT License](LICENSE).
