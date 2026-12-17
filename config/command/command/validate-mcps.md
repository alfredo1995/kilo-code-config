---
name: validate-mcps
description: Validate all configured MCP servers are connected and functional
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

# MCP Validation Command

Test each configured MCP server:

1. **Playwright MCP** - Navigate, screenshot, DOM inspection
2. **Chrome DevTools MCP** - Navigate, screenshot, DOM inspection, console, network
3. **Filesystem MCP** - Read/write operations
4. **GitHub MCP** - Repository operations (if token available)
5. **SQLite MCP** - Database operations
6. **PostgreSQL MCP** - Database operations (if connection string available)
7. **Context7 MCP** - Documentation lookup
8. **Docker MCP** - Container operations
9. **Google Drive MCP** - File operations (if credentials available)
10. **Web Search MCP** - Search operations (if API key available)

Report status, latency, and any errors for each.