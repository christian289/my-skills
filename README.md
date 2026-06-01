# my-skills

Personal collection of [Claude Code](https://claude.com/claude-code) skills.

Each subdirectory is a self-contained skill (a `SKILL.md` plus any bundled
scripts/resources). To use one, drop the folder into `~/.claude/skills/` (or a
plugin's `skills/` directory) and Claude Code will auto-discover it.

## Skills

### `windows-rdp-login-troubleshooting`
Diagnose and fix Windows Remote Desktop (RDP) login/connection failures —
especially over Tailscale/VPN and for PCs signed in with a Microsoft account.

- Splits the problem into **"can't connect" vs "credentials rejected"** and
  fixes the right root cause.
- Read-only diagnostic sweep: RDP enabled, service, port 3389, firewall
  (matched by **port**, not localized rule name), NLA, account type/admin/lockout,
  Tailscale, and event-log forensics.
- Covers the common-but-sneaky Microsoft-account causes: the **"Windows Hello
  sign-in only" toggle** (`DevicePasswordLessBuildVersion`, needs a reboot after
  turning off), username format, PIN≠password, passwordless accounts, and stale
  cached passwords.
- Includes `scripts/diagnose-rdp.ps1`, a no-changes diagnostic you can run
  directly:
  ```powershell
  powershell -ExecutionPolicy Bypass -File ".\windows-rdp-login-troubleshooting\scripts\diagnose-rdp.ps1"
  ```
