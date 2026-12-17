---
name: test-autonomy
description: Test operational autonomy levels for file ops, terminal, git, web, deploy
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

# Autonomy Test Command

Validate autonomy configuration by executing safe test operations:

1. **File Operations** - Create, read, edit, delete temp files
2. **Terminal** - Run safe commands (ls, pwd, echo)
3. **Git** - Status, log, diff (no push/commit)
4. **Web Navigation** - Navigate to example.com, capture screenshot
5. **MCP Tools** - Test each MCP with safe operations
6. **Subagents** - Spawn test subagent with simple task
7. **Background Process** - Start/stop a simple process
8. **Cron** - Schedule/cancel a test wakeup

Confirm confirm_required operations still prompt (destructive, deploy, credentials, cost).