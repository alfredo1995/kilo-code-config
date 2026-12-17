---
name: backup-config
description: Create timestamped backup of all global Kilo configuration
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

# Config Backup Command

Create complete backup of global configuration:

1. Backup kilo.jsonc with timestamp
2. Backup all agent definitions
3. Backup all command definitions
4. Backup GLOBAL_EXECUTION_PROTOCOL.md
5. Store in C:\Users\7\.config\kilo\backups\YYYYMMDD-HHMMSS\
6. Verify backup integrity
7. List available backups
8. Cleanup old backups (keep last 10)