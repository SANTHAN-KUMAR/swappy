## AI CLI Account Switcher — v1.0.0

One installer, one command, many accounts. No Node/npm needed on the target PC.

### Download

**`ai-cli-account-switcher-windows-x64.zip`** (below) — unzip, double-click `install.cmd`, say yes to guided setup.

### What is inside

- `ai-as` — one entry point for `agy`, Codex, Claude Code, OpenCode, and any CLI via encrypted env profiles
- `agy-as`, `codex-as`, `claude-as`, `oc-as` — short direct launchers
- `auto-as` — zero-touch quota failover: starts once, switches accounts, resumes the same conversation
- bundled `agy-auth.exe` v0.5.3 (no npm install needed)
- `install.cmd`, `uninstall.ps1`, README, MIT licence

### Quick start

```powershell
ai-as setup
ai-as list
ai-as agy personal -c --dangerously-skip-permissions
ai-as auto agy -p "finish the migration"    # fire-and-forget failover
```

### Note

Quota failover works for print/scripted sessions, where a failed turn can be replayed with `-c`. Interactive full-screen TUI sessions cannot be intercepted mid-turn; switch between turns there.

Full docs: https://github.com/SANTHAN-KUMAR/ai-cli-account-switcher#readme
