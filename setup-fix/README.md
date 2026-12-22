# Kilo Code Global Configuration

Repositório portátil da configuração global do Kilo Code. Permite restaurar todo o ambiente Kilo Code em qualquer computador Windows.

## Estrutura

| Caminho | Conteúdo |
|---------|----------|
| `config/kilo.jsonc` | Configuração global (modelo, permissões, MCP servers) |
| `config/agent/*.md` | 20 subagentes especializados |
| `config/command/*.md` | 6 comandos globais |
| `config/GLOBAL_EXECUTION_PROTOCOL.md` | Protocolo permanente de execução |
| `scripts/install.ps1` | Instalação completa |
| `scripts/update.ps1` | Atualização de configurações |
| `scripts/backup.ps1` | Backup seguro |
| `scripts/restore.ps1` | Restauração de backup |
| `scripts/doctor.ps1` | Diagnóstico e reparação |
| `scripts/sync.ps1` | Sincronização repo ↔ local |
| `scripts/install-kilo.ps1` | Instalação com único comando |

## Segurança

⚠️ **NUNCA versionar credenciais, tokens, sessões autenticadas ou secrets.**

Variáveis de ambiente opcionais devem ser configuradas localmente:
- `GITHUB_TOKEN` — GitHub MCP
- `POSTGRES_CONNECTION_STRING` — PostgreSQL MCP
- `BRAVE_API_KEY` — Brave Search MCP
- `GDRIVE_CREDENTIALS` — Google Drive MCP

## Instalação

### Único comando (PowerShell)

```powershell
powershell -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/alfredo1995/kilo-code-config/main/scripts/install-kilo.ps1 | iex"
```

### Instalação manual

```powershell
# 1. Clonar o repositório
git clone https://github.com/alfredo1995/kilo-code-config.git

# 2. Executar instalação
.\kilo-code-config\scripts\install.ps1

# 3. Validar
.\kilo-code-config\scripts\doctor.ps1
```

## Custo

**R$ 0,00** — Apenas ferramentas, modelos e serviços gratuitos são utilizados.

## Licença

MIT
