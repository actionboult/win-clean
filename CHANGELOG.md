# Changelog

All notable changes to `win-clean` are documented in this file.

## [1.0.0] - 2026-12-31

### Added
- Declarative tweaks catalog ([`config/tweaks.json`](config/tweaks.json)) with 34 registry policies, 7 service rules, 12 scheduled tasks, and 12 opt-in AppX bloat apps.
- Risk-tiered profiles: `safe`, `balanced`, and `performance`.
- PowerShell 5.1 & 7 compatible engine ([`src/WinClean.Common.psm1`](src/WinClean.Common.psm1)) with automatic JSON backups, optional System Restore Points, dry-run mode, temp/update/DO cache cleanup, DNS flush, read-only startup audit, and status checks.
- Interactive CLI & menu launcher ([`src/Invoke-WinClean.ps1`](src/Invoke-WinClean.ps1)), one-command undo wrapper ([`src/Restore-Defaults.ps1`](src/Restore-Defaults.ps1)), and UAC-elevating batch launcher ([`win-clean.bat`](win-clean.bat)).
- Automated safety & schema validator ([`tests/validate_repo.py`](tests/validate_repo.py)) and GitHub Actions CI ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)).
- Custom vector hero banner, 4-step workflow visual, GitHub issue/PR templates, and showcase README.
