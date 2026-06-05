# AgentFirst Merch POC

Design custom merch, preview it on a 3D shirt, and pay — all inside **ChatGPT** (OpenAI
Apps SDK / MCP), and on a lightweight web store. Built on **Bun · TypeScript · mcp-use ·
Vite · Supabase · Stripe (test)**. Fulfillment is manual on Printify/Printful. No Shopify.

> 👉 **Agents and contributors: read [`AGENTS.md`](./AGENTS.md) first.**

## Quickstart

```bash
bun install
cp .env.example apps/mcp-server/.env     # fill Stripe TEST + Supabase keys
supabase db push                          # apply supabase/migrations
bun run dev:mcp                           # MCP server on :3001
bun run tunnel                            # expose /mcp to ChatGPT (OpenAI Secure MCP Tunnel)
bun run stripe:listen                     # Stripe webhooks → localhost
```

## Layout

- `apps/mcp-server` — the ChatGPT app: MCP tools + Vite 3D-configurator widgets.
- `apps/web` — standalone human-facing store (later).
- `supabase/` — migrations + seed (Postgres + RLS).
- `docs/openai` — offline OpenAI Apps SDK + Secure MCP Tunnel reference.
- `docs/decisions` — ADRs.

## Status

Foundation in place; backbone (Supabase wiring) and widget port are the active work. See
`docs/decisions/0007-pivot-to-stripe-supabase-mcp.md` and `AGENTS.md` → *Status*.
