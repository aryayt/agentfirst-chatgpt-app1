# OpenAI Apps SDK — Local Developer Reference

> Offline reference for building ChatGPT apps on the OpenAI Apps SDK, plus the Secure MCP Tunnels workflow.
> **Fetched:** 2026-06-05 · **Sources:** `developers.openai.com/apps-sdk` and `platform.openai.com`.
> These files are a faithful capture of the live docs. Code blocks are reproduced verbatim where present.

## Contents

| File | Topic |
|------|-------|
| [01-overview.md](./01-overview.md) | What the Apps SDK is; architecture (MCP server + iframe components rendered in ChatGPT); UX principles; full doc map |
| [02-mcp-server.md](./02-mcp-server.md) | Defining an MCP server, registering tools, tool descriptor / `_meta` fields, `structuredContent` vs `content` vs `_meta`, transport (SSE / Streamable HTTP) |
| [03-components-ux.md](./03-components-ux.md) | Building UI components/widgets, the `window.openai` API surface, the MCP Apps `postMessage` bridge, referencing component HTML from a tool, bundling |
| [04-auth.md](./04-auth.md) | Three auth modes (no-auth, OAuth 2.1, mixed), OAuth/CIMD/DCR config, `securitySchemes`, `WWW-Authenticate` challenge, token verification, mTLS |
| [05-deploy-and-tunnels.md](./05-deploy-and-tunnels.md) | Deploying the server, connecting from ChatGPT, and the Secure MCP Tunnels CLI workflow (`tunnel-client init/doctor/run`) |

## Source URLs

### Apps SDK
- Overview / landing: https://developers.openai.com/apps-sdk
- MCP Apps in ChatGPT (compatibility): https://developers.openai.com/apps-sdk/mcp-apps-in-chatgpt
- Concepts → MCP Server: https://developers.openai.com/apps-sdk/concepts/mcp-server
- Concepts → UX principles: https://developers.openai.com/apps-sdk/concepts/ux-principles
- Plan → Define tools: https://developers.openai.com/apps-sdk/plan/tools
- Build → Set up your server: https://developers.openai.com/apps-sdk/build/mcp-server
- Build → Build your ChatGPT UI: https://developers.openai.com/apps-sdk/build/chatgpt-ui
- Build → Authenticate users: https://developers.openai.com/apps-sdk/build/auth
- Build → Manage state: https://developers.openai.com/apps-sdk/build/state-management
- Build → Examples: https://developers.openai.com/apps-sdk/build/examples
- Deploy → Deploy your app: https://developers.openai.com/apps-sdk/deploy
- Deploy → Connect from ChatGPT: https://developers.openai.com/apps-sdk/deploy/connect-chatgpt

### Secure MCP Tunnels
- Guide: https://developers.openai.com/api/docs/guides/secure-mcp-tunnels
- Tunnel settings (UI): https://platform.openai.com/settings/organization/tunnels
- `tunnel-client` releases: https://github.com/openai/tunnel-client/releases/latest

### External references
- MCP specification: https://modelcontextprotocol.io/specification
- Python MCP SDK: https://github.com/modelcontextprotocol/python-sdk
- TypeScript MCP SDK: https://github.com/modelcontextprotocol/typescript-sdk
- MCP Inspector: https://modelcontextprotocol.io/docs/tools/inspector
- Apps SDK examples (Pizzaz demo): https://github.com/openai/openai-apps-sdk-examples

## End-to-end pattern (TL;DR)

1. Stand up an **MCP server** (`@modelcontextprotocol/sdk` + `@modelcontextprotocol/ext-apps`, or Python `mcp`) over **Streamable HTTP** at `/mcp`.
2. **Register a component resource** (`registerAppResource`) with URI `ui://widget/<name>.html`, MIME `RESOURCE_MIME_TYPE` (`text/html;profile=mcp-app`), inlining your bundled JS/CSS.
3. **Register a tool** (`registerAppTool`) with `inputSchema`/`outputSchema` and `_meta.ui.resourceUri` (+ `_meta["openai/outputTemplate"]`) pointing at that resource.
4. Tool handler returns `structuredContent` (model + widget reads), `content` (model narration), `_meta` (widget-only payload).
5. **Component** runs in an iframe, receives the result via the MCP Apps `postMessage` bridge (`ui/notifications/tool-result`) and renders; uses `window.openai` for `callTool`, `setWidgetState`, `requestDisplayMode`, theme.
6. **Deploy** to an HTTPS host (or expose locally via ngrok / Secure MCP Tunnel), then **add a custom connector** in ChatGPT (developer mode) pointing at the `/mcp` URL and test.
