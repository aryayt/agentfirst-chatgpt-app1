# Apps SDK — Overview & Architecture

> **Sources:**
> - https://developers.openai.com/apps-sdk (landing / overview)
> - https://developers.openai.com/apps-sdk/mcp-apps-in-chatgpt (MCP Apps compatibility)
> - https://developers.openai.com/apps-sdk/concepts/mcp-server (MCP concepts)
> - https://developers.openai.com/apps-sdk/concepts/ux-principles (UX principles)
> **Fetched:** 2026-06-05

## What the Apps SDK is

The Apps SDK is OpenAI's framework for building applications that extend ChatGPT. An app is a **client-server system**:

- **Backend** — an **MCP (Model Context Protocol) server** that defines tools and business logic.
- **Frontend** — **UI components (widgets)** rendered natively inside ChatGPT, running in an iframe.
- **The model** — ChatGPT decides when to call your tools based on their metadata, and renders the component the tool points at.

MCP is "an open specification for connecting large language model clients to external tools and resources." It standardizes how servers expose capabilities to ChatGPT. Three essential capabilities:

1. **Tool discovery** — servers advertise tools with JSON Schema contracts and optional metadata annotations.
2. **Tool execution** — the model sends `call_tool` requests; the server executes and returns structured results.
3. **UI rendering** — tools can reference embedded resources that render interfaces within ChatGPT.

MCP servers can return optional `instructions` during initialization to provide "server-wide guidance for cross-tool workflows, constraints, rate limits, and other context."

## Request / render lifecycle

```
user prompt
  → ChatGPT model (decides to call a tool)
  → MCP tool call (tools/call) → your MCP server
  → tool response: { structuredContent, content, _meta }
  → widget iframe rendering via the MCP Apps bridge
```

The three components are: your **MCP server** (tools + resources), your **widget/UI bundle** (rendered in an iframe), and **the model** (decides when to call tools).

## MCP Apps compatibility (the open standard)

ChatGPT supports the **MCP Apps open standard** for embedded application UIs. "MCP Apps UIs run inside an iframe and communicate with the host over a standard bridge (`ui/*` JSON-RPC over `postMessage`)."

Recommended approach:

1. Declare UIs using `_meta.ui.resourceUri`.
2. Use the standard host bridge (`ui/*` JSON-RPC) for initialization and notifications.
3. Layer ChatGPT-specific extensions via `window.openai` **only when necessary**, with feature-detection and graceful degradation so apps work across MCP-compatible hosts.

### Standard bridge methods (MCP Apps)

| Method | Purpose |
|--------|---------|
| `ui/initialize` | Initial setup |
| `ui/notifications/tool-input` | Receive tool inputs |
| `ui/notifications/tool-result` | Receive tool results |
| `tools/call` | Call tools from the UI |
| `ui/message` | Send a follow-up user message |
| `ui/update-model-context` | Update model-visible context |

### ChatGPT extensions (optional, non-portable)

- `window.openai.requestCheckout` — Instant Checkout
- `window.openai.uploadFile` / `selectFiles` / `getFileDownloadUrl` — file handling
- `window.openai.requestModal` — host-owned modal overlay

## Transport

"The protocol is transport agnostic, you can host the server over **Server-Sent Events** or **Streamable HTTP**. Apps SDK supports both options, but we recommend **Streamable HTTP**." The endpoint is conventionally `/mcp`.

## UX principles (designing the app)

**Core philosophy:** deliver "a focused, conversational experience that feels native to ChatGPT." Add value through conversation, don't just port an existing interface.

Three foundational ideas: **Conversational leverage** (natural language + thread context unlock workflows traditional UI can't), **Native fit** (seamless hand-offs between model and tools), **Composability** (small, reusable building blocks the model mixes with other apps).

Five design principles:

1. **Extract, don't port** — focus on core atomic actions; expose minimum inputs/outputs.
2. **Design for conversational entry** — support open-ended prompts, direct commands, first-run onboarding.
3. **Design for the ChatGPT environment** — use UI selectively; rely on conversation for history and confirmation.
4. **Optimize for conversation, not navigation** — clear, well-typed actions; concise responses.
5. **Embrace the ecosystem moment** — accept NL input, personalize from context, optionally compose with other apps.

**Avoid:** long-form content, complex multi-step workflows, ads, sensitive-info display, and duplicating ChatGPT's core functions.

## Documentation map

**Concepts:** MCP Apps in ChatGPT · MCP Server · UX principles · UI guidelines
**Plan:** Research use cases · Define tools · Design components
**Build:** Set up your server · Build your ChatGPT UI · Authenticate users · Manage state · Monetize · Examples
**Deploy:** Deploy your app · Connect from ChatGPT · Test your integration · Submit your app
**Guides:** Restaurant reservation spec · Product checkout spec · Optimize metadata · Security & Privacy · Troubleshooting
**Resources:** Changelog · App submission guidelines · Reference

## Distribution

Apps published through the submission flow are available in the **ChatGPT apps store**; OpenAI also creates a plugin for **Codex** distribution. Self-serve plugin publishing is "coming soon." As of **2025-11-13**, ChatGPT Apps are supported on all plans including Business, Enterprise, and Education.
