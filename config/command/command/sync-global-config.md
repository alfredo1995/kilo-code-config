---
name: sync-global-config
description: Synchronize global configuration across all workspaces and verify persistence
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

# Global Config Sync Command

Ensure global configuration persistence:

1. Verify kilo.jsonc at C:\Users\7\.config\kilo\kilo.jsonc
2. Verify agent definitions at C:\Users\7\.config\kilo\agent\
3. Verify command definitions at C:\Users\7\.config\kilo\command\
4. Verify GLOBAL_EXECUTION_PROTOCOL.md exists
5. Test loading in new workspace session
6. Validate all configurations parse correctly
7. Report any drift or missing components