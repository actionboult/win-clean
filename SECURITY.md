# Security Policy

## Scope

`win-clean` runs with Administrator privileges when modifying HKLM registry keys, services, and scheduled tasks. Because of that, transparency and integrity are critical.

- All changes are human-readable in `config/tweaks.json` and `src/`.
- No remote scripts or binaries are downloaded at runtime.
- No telemetry is collected by `win-clean` itself.
- Every modification is logged and backed up locally under `backups/` so changes can be inspected and reverted.

## Reporting a Vulnerability or Unsafe Tweak

If you discover a tweak that breaks security controls (such as Windows Defender, Firewall, SmartScreen, or security updates) or a script bug that could cause data loss, please open a **GitHub Security Advisory** or an issue labeled `security` describing:

- Windows version and edition (e.g., Windows 11 24H2 Pro)
- The affected tweak ID or file/line
- Steps to reproduce and expected safe behavior
