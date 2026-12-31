## Summary

<!-- Briefly describe what this PR changes and why. -->

## Type of Change

- [ ] New tweak in `config/tweaks.json`
- [ ] Bug fix in PowerShell engine (`src/`)
- [ ] Documentation / README / visual assets
- [ ] Tests or CI workflow

## Safety & Verification Checklist

- [ ] Does **not** disable Windows Defender, Firewall, core Windows Update, audio, networking, or Microsoft Store
- [ ] Reverts cleanly via `src/Restore-Defaults.ps1` (for system-modifying tweaks)
- [ ] Ran `python3 tests/validate_repo.py` and it passed
- [ ] Tested on Windows with `-DryRun` (if modifying system behavior)
