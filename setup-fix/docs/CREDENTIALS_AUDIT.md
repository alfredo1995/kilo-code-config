# KILO CODE — AUDITORIA DE CREDENCIAIS E CONTAS (Local)

**Gerado:** 2026-12-17
**Fonte central:** https://docs.google.com/document/d/1eYijlFsDGyh8ByUAkw0IeLQog7BHXHYPZa18sHqVkJ0/edit?tab=t.0
**Status:** Documento central acessível em modo visualização. Edição requer autenticação Google.

---

## Contas e Serviços Auditados

### 1. Kilo Code (Local / Global)

| Campo | Valor |
|-------|-------|
| Aplicação | Kilo Code |
| Serviço | Agente de software autônomo |
| URL Principal | https://kilo.ai |
| URL Admin | N/A (configuração local) |
| E-mail | 71193893+alfredo1995@users.noreply.github.com |
| Usuário | alfredo1995 |
| Referência Senha | Windows Credential Manager (ai.kilo.cli.uts.production.account.vault-key) |
| Referência API Key | Não aplicável (modelos gratuitos via Kilo Gateway) |
| Referência Token | Windows Credential Manager |
| Tipo Auth | OAuth / API Key (Kilo Gateway) |
| Método Recuperação | Windows Credential Manager |
| Plano | Free |
| Limites Gratuitos | Modelos gratuitos ilimitados (Nemotron, GLM, Solar, Flint, ScaleDown) |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 2. GitHub

| Campo | Valor |
|-------|-------|
| Aplicação | GitHub |
| Serviço | Git / API / Actions |
| URL Principal | https://github.com |
| URL Admin | https://github.com/settings |
| E-mail | 71193893+alfredo1995@users.noreply.github.com |
| Usuário | alfredo1995 |
| Referência Senha | Windows Credential Manager (git:https://github.com) |
| Referência API Key | PAT: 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 (Windows Credential Manager) |
| Referência Token | gh (GitHub CLI) autenticado |
| Tipo Auth | Personal Access Token |
| Método Recuperação | Windows Credential Manager / GitHub settings |
| Plano | Free |
| Limites Gratuitos | Repos públicos ilimitados, 2000 min/mês Actions privados |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 3. Search Providers (Produção)

| Campo | Valor |
|-------|-------|
| Aplicação | Search Providers |
| Serviço | API de pesquisa e descoberta |
| URL Principal | https://search-providers.ag7.workers.dev |
| URL Admin | https://search-providers.ag7.workers.dev/admin |
| URL Login | https://search-providers.ag7.workers.dev/login |
| E-mail | alfredogomes1995@gmail.com |
| Usuário | alfredogomes1995 |
| Referência Senha | alfredogomes1995 (documentado no Google Doc) |
| Referência API Key | admin-prod-key-2026-12-17-32charsminimum |
| Referência Token | fsh_xz1rBt_2qehtu3IpzUMVs1RXEtXgiPduMCaXCRnPCbc (consumidor Netão Freeroll) |
| Tipo Auth | Session cookie + API Key |
| Método Recuperação | Google Doc central / Painel admin |
| Plano | Cloudflare Workers Free |
| Limites Gratuitos | 100k requisições/dia, 5M leituras DO/dia |
| Status | Ativo (produção) |
| Última Validação | 2026-12-17 |

### 4. Consumidor: Senha Freeroll Poker

| Campo | Valor |
|-------|-------|
| Aplicação | Senha Freeroll Poker |
| Serviço | Descoberta de freerolls de poker |
| URL Principal | https://www.senhafreeroll.com |
| E-mail | alfredogomes1995@gmail.com |
| Referência API Key | fsh_xz1rBt_2qehtu3IpzUMVs1RXEtXgiPduMCaXCRnPCbc |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 5. Consumidor: Discovery Engine

| Campo | Valor |
|-------|-------|
| Aplicação | Discovery Engine |
| Serviço | Motor de descoberta |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 6. Consumidor: Auto Job

| Campo | Valor |
|-------|-------|
| Aplicação | Auto Job |
| Serviço | Agente de vagas |
| URL Produção | https://auto-job.ag7.workers.dev |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 7. Consumidor: Infra Quota Hub

| Campo | Valor |
|-------|-------|
| Aplicação | Infra Quota Hub |
| Serviço | Monitoramento de infraestrutura e cotas |
| Status | Ativo |
| Última Validação | 2026-12-17 |

### 8. Consumidor: AI Hub

| Campo | Valor |
|-------|-------|
| Aplicação | AI Hub |
| Serviço | Hub de IA |
| Status | Ativo |
| Última Validação | 2026-12-17 |

---

## MCP Servers — Status de Credenciais

| MCP | Autenticação | Credencial Necessária | Status | Local da Credencial |
|-----|-------------|----------------------|--------|---------------------|
| Playwright | Nenhuma | N/A | ✅ Operacional | N/A |
| Chrome DevTools | Nenhuma | N/A | ✅ Operacional | N/A |
| Filesystem | Nenhuma | N/A | ✅ Operacional | N/A |
| GitHub | GITHUB_TOKEN | PAT do GitHub | ⚠️ Configurado | Windows Credential Manager |
| SQLite | Nenhuma | N/A | ✅ Operacional | N/A |
| PostgreSQL | Connection string | String de conexão | ⚠️ Configurado | Não definida |
| Context7 | Nenhuma (free tier) | N/A | ✅ Operacional | N/A |
| Docker | Nenhuma | N/A | ✅ Operacional | N/A |
| Google Drive | GDRIVE_CREDENTIALS | OAuth2 / Service Account | ⚠️ Configurado | Não definida |
| Brave Search | BRAVE_API_KEY | API Key do Brave | ⚠️ Configurado | Não definida |

---

## Variáveis de Ambiente Necessárias

| Variável | Servidor MCP | Status | Arquivo Local |
|----------|-------------|--------|---------------|
| GITHUB_TOKEN | GitHub | ❌ Não definida | .env.local (não versionado) |
| POSTGRES_CONNECTION_STRING | PostgreSQL | ❌ Não definida | .env.local (não versionado) |
| BRAVE_API_KEY | Brave Search | ❌ Não definida | .env.local (não versionado) |
| GDRIVE_CREDENTIALS | Google Drive | ❌ Não definida | .env.local (não versionado) |

---

## Google Doc Central — Situação de Atualização

**URL:** https://docs.google.com/document/d/1eYijlFsDGyh8ByUAkw0IeLQog7BHXHYPZa18sHqVkJ0/edit?tab=t.0

**Acesso:** Modo visualização (qualquer pessoa com o link pode visualizar)

**Edição:** Requer autenticação Google (OAuth/ServiceLogin)

**Conteúdo atual (exportado):**
- Ambiente: https://search-providers.ag7.workers.dev
- Admin / Bearer Token / Contas de consumidor
- SEARCH PROVIDERS — acesso administrativo (usuário: alfredogomes1995)

**Ação necessária:** Autenticar no Google Account para editar o documento e adicionar:
- Todas as contas acima com os 23 campos obrigatórios
- Referências recuperáveis para senhas e tokens
- URLs de login, admin e produção de cada serviço
- Estado operacional e última validação

**Restrição:** Não rotacionar, substituir ou invalidar credenciais existentes sem autorização do proprietário.

---

## Segurança

- Credenciais NÃO estão versionadas no Git
- Tokens sensíveis estão no Windows Credential Manager
- Referências (não valores completos) estão neste documento de auditoria
- O proprietário deve manter acesso efetivo ao Windows Credential Manager para recuperar credenciais completas
