# Deploy & Connect — Hosting, ChatGPT Connector, and Secure MCP Tunnels

> **Sources:**
> - https://developers.openai.com/apps-sdk/deploy (Deploy your app)
> - https://developers.openai.com/apps-sdk/deploy/connect-chatgpt (Connect from ChatGPT)
> - https://developers.openai.com/api/docs/guides/secure-mcp-tunnels (Secure MCP Tunnels)
> **Fetched:** 2026-06-05

## Part 1 — Deploy the MCP server

### Local development (ngrok tunnel)

```
ngrok http 2091
# https://<subdomain>.ngrok.app/mcp → http://127.0.0.1:2091/mcp
```

After code changes:
1. Rebuild the component bundle (`npm run build`).
2. Restart your MCP server.
3. Refresh the connector in ChatGPT settings.

### Hosted deployment requirements

- Stable HTTPS endpoint.
- Low-latency streaming responses on `/mcp`.
- Reliable TLS certificates.
- Logging and metrics.

### Hosting platforms

- **Manufact** — TS/Python MCP framework with ChatGPT metadata generation + Manufact Cloud. https://manufact.com/docs/typescript/server/mcp-apps
- **Vercel** — preview environments + automatic HTTPS; Next.js starter: https://vercel.com/templates/ai/chatgpt-app-with-next-js
- **Alpic / Skybridge** — open-source TS framework, local emulator + HMR + Alpic Cloud: https://docs.skybridge.tech/quickstart/create-new-app
- **MCPcat** — analytics SDKs (TS/Python/Go).
- **Others** — Fly.io, Render, Railway, Google Cloud Run, Azure Container Apps, or Kubernetes with SSE-compatible ingress.

### Environment config

- **Secrets** — store API keys in platform secret managers as env vars.
- **Logging** — track tool-call IDs, request latency, error payloads.
- **Observability** — monitor CPU, memory, request counts for right-sizing.

### Pre-launch checklist

1. Test in developer mode until stable.
2. Run discovery prompts; document precision/recall.
3. Capture component screenshots in MCP Inspector and ChatGPT.
4. Confirm authentication and storage configuration.
5. Submit through the review flow.

Related: Test your integration (`/apps-sdk/deploy/testing`), Troubleshooting (`/apps-sdk/deploy/troubleshooting`), Submit your app (`/apps-sdk/deploy/submission`).

## Part 2 — Connect from ChatGPT

### Enable developer mode

Go to **Settings → Apps & Connectors → Advanced settings** (bottom of the page) and toggle developer mode (if your org permits). A **Create** button then appears under **Settings → Apps & Connectors**.

> As of **2025-11-13**, ChatGPT Apps are supported on all plans, including Business, Enterprise, and Education.

### Create a connector

**Prerequisite:** the MCP server must be reachable over HTTPS. For local dev use a **Secure MCP Tunnel** (select Tunnel in connector settings), **ngrok**, or **Cloudflare Tunnel**.

1. **Settings → Connectors → Create.**
2. Enter metadata:
   - **Connector name** — user-facing title (e.g. "Kanban board").
   - **Description** — the model uses this for discovery.
   - **Connector URL** — your server's public `/mcp` endpoint (e.g. `https://abc123.ngrok.app/mcp`).
3. Click **Create**. Success shows your server's advertised tools; failures need debugging via MCP Inspector or the API Playground.

### Test in ChatGPT

1. Open a new conversation.
2. Click **+** near the composer → **More**.
3. Choose your connector.
4. Prompt the model (e.g. "What are my available tasks?").

ChatGPT shows tool payloads for confirmation. Write operations require manual approval unless approvals are saved for the conversation.

### Refresh metadata after changes

1. Update and redeploy the MCP server.
2. **Settings → Connectors → [your connector] → Refresh.**
3. Re-test with sample prompts.

Published apps use reviewed snapshots; submit new versions to update public tools.

### Alternative clients

- **API Playground** — **Tools → Add → MCP Server**, paste your endpoint for raw request/response logs.
- **Mobile** — connectors linked on web ChatGPT appear automatically in the mobile apps.

## Part 3 — Secure MCP Tunnels

> **Source:** https://developers.openai.com/api/docs/guides/secure-mcp-tunnels

### What it is

"Secure MCP Tunnel lets you connect private MCP servers to supported OpenAI products without opening inbound firewall ports or exposing those servers to the public internet." The tunnel is **outbound-only HTTPS**: `tunnel-client` polls OpenAI for work, forwards JSON-RPC requests to your local MCP server, and returns responses over the same encrypted channel.

### Install

Download `tunnel-client` from the Platform tunnel settings or the official releases page (point runbooks at the latest-release URL rather than hardcoding versions):
- Platform tunnel settings: https://platform.openai.com/settings/organization/tunnels
- Releases: https://github.com/openai/tunnel-client/releases/latest

### Prerequisites / authentication

- A `tunnel_id` from Platform tunnel settings.
- A runtime API key with Tunnels **Read** + **Use** permissions.
- Optional: Tunnels **Manage** permission to create/edit tunnel metadata.

### Network requirements (the `tunnel-client` host)

- Outbound HTTPS to `api.openai.com:443` (or `mtls.api.openai.com:443` with mTLS).
- Local reachability to your private MCP server (stdio or HTTP).
- **No inbound internet access required.**

### CLI workflow

Initialize a local stdio profile:

```bash
export CONTROL_PLANE_API_KEY="sk-..."

tunnel-client init \
  --sample sample_mcp_stdio_local \
  --profile local-stdio \
  --tunnel-id tunnel_0123456789abcdef0123456789abcdef \
  --mcp-command "python /path/to/server.py"
```

For an HTTP-based MCP server, substitute the command flag with the server URL:

```bash
  --mcp-server-url https://mcp.internal.example.com/mcp
```

Validate, then run:

```bash
tunnel-client doctor --profile local-stdio --explain
tunnel-client run --profile local-stdio
```

The local admin UI at `/ui` shows health status and channel connectivity before you test with ChatGPT or the APIs.

### Connect the tunnel to ChatGPT

Open ChatGPT connector settings (https://chatgpt.com/#settings/Connectors), create a custom connector, and select **Tunnel** under **Connection**. Choose your tunnel from the list or paste the `tunnel_id` directly.

### Deployment patterns

Run `tunnel-client` in the same trust boundary as the MCP server:
- Kubernetes sidecar (in the Pod with the MCP server).
- Dedicated Kubernetes deployment (separate service).
- VM or systemd service on a private-network host.
