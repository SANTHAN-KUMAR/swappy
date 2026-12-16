# Security Policy

## Credential Handling

Swappy manages account isolation locally on your Windows machine and does not send, log, or upload tokens anywhere:

- **Antigravity (`agy`)**: delegated to the bundled unmodified `agy-auth.exe` binary ([upstream notice](NOTICE.md)), which stores encrypted snapshots under `%APPDATA%\agy-auth\`.
- **Codex & Claude Code**: isolated via `CODEX_HOME` (`%USERPROFILE%\.codex-accounts\<name>`) and `CLAUDE_CONFIG_DIR` (`%USERPROFILE%\.claude-accounts\<name>`).
- **Generic env profiles**: encrypted with Windows DPAPI (`ConvertFrom-SecureString`) scoped to the active Windows user account under `%USERPROFILE%\.swappy\env\`.

## Reporting a Vulnerability

If you find a credential leak, path traversal bug, or unsafe command handling:

1. **Do not open a public GitHub issue** with exploit details or exposed secrets.
2. Report privately via [GitHub Security Advisories](https://github.com/SANTHAN-KUMAR/swappy/security/advisories/new).
3. Include steps to reproduce, affected version (`swappy --version`), and Windows / PowerShell version.
