# Kilo Code global setup installer for Windows 10/11 x64, executable: **`KiloCode-Setup.exe`**.

<img width="1440" height="857" alt="image" src="https://github.com/user-attachments/assets/5fead2fa-77c0-489e-bedd-8a05334be4d9" />

No web server, no localhost, no external dependencies, and no credentials sent outside the computer.

## What's included in the executable

- Native **Windows Forms** graphical interface in Portuguese (`KiloCodeSetup.cs`, C# 5.0 / .NET Framework 4.x)
- Real Windows environment detection (`node`, `npm`, `npx`, `git`, `gh`, `python`, `wrangler`, `docker`, `code`, `kilocode.kilo-code` extension)
- Automatic installation via WinGet (only when missing) and VS Code configuration (`settings.json`)
- Idempotent restoration with automatic backup and rollback:
  - `config/kilo.jsonc` (free models, permissions, and 10 MCP servers — Filesystem restricted to `%USERPROFILE%`)
  - `config/model-selection.jsonc` (dynamic selection and 100% free fallback)
  - `config/GLOBAL_EXECUTION_PROTOCOL.md`
  - 20 specialized agents (`config/agent/*.md`)
  - 6 global commands (`config/command/*.md`)
- Real diagnostics (`scripts/doctor.ps1`) with MCP JSON-RPC handshake (`initialize` + `tools/list`) and safe termination (`taskkill /T /F`)
- Local credential manager (`scripts/credentials.ps1`) with authenticated **`KENC2:`** encryption (`AES-256-CBC` + `HMAC-SHA256` Encrypt-then-MAC, PBKDF2-SHA256 with 100,000 iterations) — password passed through an environment variable, never through the command line

## How to compile on Windows 10/11 x64

The .NET Framework 4.x `csc.exe` compiler is already built into Windows 10/11 (cost: R$ 0.00).

### Generic Edition (safe for GitHub Releases — no credentials)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Setup.ps1
```

Generated output:
- `dist\KiloCode-Setup.exe`
- `dist\KiloCode-Setup.exe.sha256`

### Portable Personal Edition (with embedded encrypted backup — DO NOT PUBLISH)

```powershell
# 1. Create the authenticated KENC2 backup (the password will be requested securely)
.\scripts\credentials.ps1 backup -Output .\backup.enc

# 2. Generate the personal executable with the embedded backup.enc
.\Build-Setup.ps1 -PersonalBackupEnc .\backup.enc

# 3. Remove backup.enc from the disk after confirming the executable
```

## How to publish the generic release on GitHub

After validating `dist\KiloCode-Setup.exe` on a clean Windows host (Windows Sandbox or VM):

```powershell
git add KiloCodeSetup.cs Build-Setup.ps1 compile.ps1 scripts config/config config/scripts README.md
git commit -m "feat: finalize native WinForms Kilo Code Setup 2.0"
git push origin main
git tag v2.0.0
git push origin v2.0.0
gh release create v2.0.0 dist\KiloCode-Setup.exe dist\KiloCode-Setup.exe.sha256 --title "Kilo Code Setup 2.0" --notes "Native generic Windows 10/11 x64 installer (without credentials)."
```

## Security

- **NEVER** publish `KiloCode-Setup-Personal.exe`, `.enc` files, or `.env.local` files on GitHub.
- The `Build-Setup.ps1` script automatically removes `.env.local`, `*.enc`, and `CREDENTIALS_AUDIT.md` before packaging `config.zip`.
- Recommendation: rotate any old tokens that were previously stored in `docs/CREDENTIALS_AUDIT.md`.

## License

## Powered by Kilo Code

This project is built around [Kilo Code](https://github.com/Kilo-Org/kilocode), an open-source AI-powered coding assistant for Visual Studio Code.

Kilo Code Setup extends the developer experience by providing a native Windows installer, automated environment configuration, specialized AI agents, MCP integrations, diagnostics and portable backups.

### Official Kilo Code Resources

- [Official Website](https://kilocode.ai/)
- [GitHub Repository](https://github.com/Kilo-Org/kilocode)
- [Documentation](https://kilocode.ai/docs)

### Acknowledgments

Special thanks to @Kilo-Org and the entire Kilo Code open-source community for building and maintaining an AI-powered development ecosystem.

This is an independent, community-driven project. It is not officially affiliated with, endorsed by or maintained by the Kilo Code team.

MIT
