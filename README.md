# Instalador de configuração global do Kilo Code para Windows 10/11 x64, executável: KiloCode-Setup.exe.

<img width="995" height="701" alt="image" src="https://github.com/user-attachments/assets/0078c763-0641-44cf-b805-8385c386418b" />


Instalador desktop nativo, portátil e autossuficiente para **Windows 10/11 x64**, distribuído como um único arquivo executável: **`KiloCode-Setup.exe`**.

Sem servidor web, sem localhost, sem dependências externas e sem envio de credenciais para fora do computador.

## O que está incluído no executável

- Interface gráfica nativa **Windows Forms** em português (`KiloCodeSetup.cs`, C# 5.0 / .NET Framework 4.x)
- Detecção real do ambiente Windows (`node`, `npm`, `npx`, `git`, `gh`, `python`, `wrangler`, `docker`, `code`, extensão `kilocode.kilo-code`)
- Instalação automática via WinGet (somente quando ausente) e configuração do VS Code (`settings.json`)
- Restauração idempotente com backup automático e rollback:
  - `config/kilo.jsonc` (modelos gratuitos, permissões e 10 servidores MCP — Filesystem restrito a `%USERPROFILE%`)
  - `config/model-selection.jsonc` (seleção dinâmica e fallback 100% gratuito)
  - `config/GLOBAL_EXECUTION_PROTOCOL.md`
  - 20 agentes especializados (`config/agent/*.md`)
  - 6 comandos globais (`config/command/*.md`)
- Diagnóstico real (`scripts/doctor.ps1`) com handshake JSON-RPC MCP (`initialize` + `tools/list`) e encerramento seguro (`taskkill /T /F`)
- Gerenciador local de credenciais (`scripts/credentials.ps1`) com criptografia autenticada **`KENC2:`** (`AES-256-CBC` + `HMAC-SHA256` Encrypt-then-MAC, PBKDF2-SHA256 com 100.000 iterações) — senha passada via variável de ambiente, nunca por linha de comando

## Como compilar no Windows 10/11 x64

O compilador `csc.exe` do .NET Framework 4.x já vem integrado ao Windows 10/11 (custo R$ 0,00).

### Edição Genérica (segura para GitHub Releases — sem credenciais)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Setup.ps1
```

Saída gerada:
- `dist\KiloCode-Setup.exe`
- `dist\KiloCode-Setup.exe.sha256`

### Edição Pessoal Portátil (com backup criptografado embutido — NÃO publique)

```powershell
# 1. Crie o backup autenticado KENC2 (a senha sera solicitada de forma oculta)
.\scripts\credentials.ps1 backup -Output .\backup.enc

# 2. Gere o executavel pessoal com backup.enc embutido
.\Build-Setup.ps1 -PersonalBackupEnc .\backup.enc

# 3. Remova backup.enc do disco apos confirmar o executavel
```

## Como publicar a release genérica no GitHub

Após validar `dist\KiloCode-Setup.exe` em um host Windows limpo (Windows Sandbox ou VM):

```powershell
git add KiloCodeSetup.cs Build-Setup.ps1 compile.ps1 scripts config/config config/scripts README.md
git commit -m "feat: finalize native WinForms Kilo Code Setup 2.0"
git push origin main
git tag v2.0.0
git push origin v2.0.0
gh release create v2.0.0 dist\KiloCode-Setup.exe dist\KiloCode-Setup.exe.sha256 --title "Kilo Code Setup 2.0" --notes "Instalador nativo generico Windows 10/11 x64 (sem credenciais)."
```

## Segurança

- **NUNCA** publique `KiloCode-Setup-Personal.exe`, arquivos `.enc` ou `.env.local` no GitHub.
- O script `Build-Setup.ps1` remove automaticamente `.env.local`, `*.enc` e `CREDENTIALS_AUDIT.md` antes de empacotar `config.zip`.
- Recomendação: rotacione quaisquer tokens antigos que tenham sido salvos anteriormente em `docs/CREDENTIALS_AUDIT.md`.

## Licença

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
