---
name: audit-credentials
description: Audit central access document and validate credential references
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

# Credentials Audit Command

Audit the central access document and local credential references:

1. Fetch central document: https://docs.google.com/document/d/1eYijlFsDGyh8ByUAkw0IeLQog7BHXHYPZa18sHqVkJ0/edit?tab=t.0
2. Parse all registered services and accounts
3. Verify each has: name, purpose, URLs, email, username, credential reference
4. Check credential references point to secure storage (not plaintext)
5. Validate owner can recover each credential
6. Identify missing, stale, or incomplete entries
7. Generate KILO_CREDENTIALS_AUDIT.md with findings
8. No secrets in output - only references and status