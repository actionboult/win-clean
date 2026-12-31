# Contributing to `win-clean`

Thank you for helping make Windows lighter, cleaner, and more private.

## Guiding Principles

1. **Safety first:** Never propose tweaks that disable Windows Defender, core Windows Update, networking, Microsoft Store, or audio.
2. **Reversible by default:** Every registry, service, or scheduled task change must have a clean undo path (original state captured in backup).
3. **Transparent and auditable:** Keep all tweaks declarative in [`config/tweaks.json`](config/tweaks.json). Avoid encoded commands, obfuscation, or downloading third-party executables.
4. **Honest naming:** Only list settings that genuinely reduce telemetry, ads, background load, or disk clutter.

## Adding or Updating a Tweak

1. Edit `config/tweaks.json` and assign the tweak to the right section:
   - `registry`: registry value changes (`path`, `name`, `type`, `value`, `defaultValue`)
   - `services`: Windows services to set to `Disabled` or `Manual`
   - `scheduledTasks`: Windows scheduled tasks to disable (never delete)
   - `appxPackages`: optional promotional/bloat AppX package wildcards (never core system apps)
2. Give it a unique `id`, a clear `description`, a `category`, and an appropriate `profiles` array (`["safe", "balanced", "performance"]`, `["balanced", "performance"]`, or `["performance"]`).
3. Include a `risk` rating (`low` or `medium`) and note any trade-offs in `description`.
4. Run the local validator:

```bash
python3 tests/validate_repo.py
```

5. If you have PowerShell available, also run `PSScriptAnalyzer`:

```powershell
Invoke-ScriptAnalyzer -Path src -Recurse -Severity Warning,Error
```

## Pull Request Checklist

- [ ] No Defender, Windows Update core, or Store breakage
- [ ] `python3 tests/validate_repo.py` passes
- [ ] Tested on Windows 10 and/or Windows 11 with `-DryRun` and normal mode
- [ ] Verified `-Restore` cleanly reverts the change
