---
name: audit-env
description: Run comprehensive environment audit and generate KILO_ENVIRONMENT_AUDIT.md
tools:
  read: true
  write: true
  edit: true
  glob: true
  grep: true
  task: true
  websearch: true
  webfetch: true
  bash: true
  mcp: true
---

# Environment Audit Command

Run a comprehensive audit of the Kilo Code environment including:

1. Configuration validation (kilo.jsonc)
2. MCP server connectivity and functionality
3. Subagent availability and configuration
4. Model configuration and fallbacks
5. Integration status
6. Tool inventory
7. Credential references (no secrets)
8. Backup status
9. Cost verification (R$ 0)

Output: KILO_ENVIRONMENT_AUDIT.md with before/after state, evidence, limitations, and next actions.