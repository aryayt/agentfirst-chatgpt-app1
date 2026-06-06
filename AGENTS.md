# AGENTS.md — AgentFirst Merch POC

> Canonical guide for any agent (Claude Code, Codex, Cursor, …) working in this repo.
> Keep this file current — it is the contract. Last updated 2026-06-05.

## What this is

A **proof of concept** where a human *or an AI agent* can, from inside ChatGPT (and later
Gemini/Claude/other MCP hosts):

1. Open our app, browse a small custom-merch catalog (t-shirts first; mugs/caps later).
2. Bring or generate a design and preview it on a **3D shirt** they can rotate.
3. Pick color/size, see live pricing, and **pay via Stripe** (test mode, external Checkout).
4. We persist the order in **Supabase**; an operator **manually** places it on Printify/Printful.

The whole flow lives in an **OpenAI Apps SDK / MCP** app. No Shopify. No in-chat charges.
No POD API integration yet (fulfillment is manual on purpose).

## Status — what already exists vs. what's left

The hard part shipped in the predecessor repo (`../agentfirst.shop`, ISA: `mcp-visual-app/ISA.md`):

- ✅ **mcp-use + Vite** ChatGPT app with a **React 19 + Three.js** 3D configurator
  (rotate, upload art → live decal, color/size, live margin).
- ✅ **Stripe Checkout Session** tool with graceful fallback (preview is side-effect-free;
  only an explicit `checkout` tool mints a Session — never on render).
- ✅ Pricing + designs logic with passing tests; the launch-pack design assets.

**Missing (this repo's job):**

- ✅ **Supabase backbone** — schema + RLS **applied** to project `zcntusdtohufqxjfftqr` (us-west-1, PG 17.6); 7 tables, 9 policies, catalog seeded (9 products). (`supabase/migrations/0001_init.sql`)
- ⬜ Wire MCP tools to persist designs, carts, and orders.
- ⬜ Stripe **webhook** → mark orders `paid`.
- ⬜ `list_paid_orders_for_operator` for manual fulfillment.
- ⬜ Catalog seed + upload mockups to Supabase Storage.
- ⬜ Standalone web store at `agentfirst.shop` (Vite) — the same flow for humans outside ChatGPT.
- ⬜ Drop all Shopify/Cloudflare-only remnants when porting.

## Architecture

```
ChatGPT (Apps SDK host)
   │  MCP over Streamable HTTP  ── dev: OpenAI Secure MCP Tunnel → localhost
   ▼
apps/mcp-server  (mcp-use, Bun/TS)
   ├─ tools: session, list_products, create_design+add_item, cart_summary, checkout, list_paid_orders
   ├─ widgets (Vite bundle): 3D configurator UI ── window.openai bridge
   ├─ Supabase (service role)  ── profiles/designs/carts/orders
   └─ Stripe (test)            ── Checkout Session  →  webhook → orders.paid
        ▲
apps/web (Vite + React)  ── same flows for humans (Supabase anon + Auth, RLS-protected)
```

## Repo layout

```
apps/
  mcp-server/    # the mcp-use ChatGPT app: MCP server tools + Vite widgets (3D configurator)
  web/           # standalone human-facing store (Vite + React) — later
supabase/
  migrations/    # SQL migrations (0001_init.sql = full schema + RLS)
  seed/          # seed.sql — launch-pack catalog
docs/
  openai/        # captured OpenAI Apps SDK + Secure MCP Tunnel reference (offline)
  decisions/     # ADRs (0007 = the pivot to this stack)
assets/
  designs/v1/    # design mockups (thumbnails). Print-res files stay in ../agentfirst.shop
```

## Stack & non-negotiables

- **Runtime/tooling:** **Bun** (`bun`, never `npm`/`npx`). Keep server code Bun+Node compatible.
- **Language:** **TypeScript** everywhere.
- **MCP:** build with **`mcp-use`** — read the `mcp-builder` / `chatgpt-app-builder` skill
  references **before** touching any `server.tool()` / `server.resource()` / widget.
- **Web/widgets:** **Vite** (+ React). Not Next.js unless a hard reason appears.
- **Payments:** **Stripe test mode only.** External Checkout (return URL); no in-chat payment.
- **Data:** **Supabase** (Auth + Postgres + Storage). Migrations only — no ad-hoc schema edits.
- **No Shopify.** Do not reintroduce it.

## 🔒 Security rules (read every time)

- **Stripe live keys exist on this machine** (Stripe CLI is authed to LeSearch AI, Inc.).
  Use **only `sk_test_` / `pk_test_`**. Never write a live key to any file, env, or log.
- **`SUPABASE_SERVICE_ROLE_KEY` is server-only.** Never import it into a Vite/browser bundle.
  Only `VITE_`-prefixed, anon-safe values may reach the client.
- **Never commit secrets.** `.env`, `.env.*` are gitignored (except `.env.example`). Secrets
  live in `apps/*/.env` or the host's secret store / `.dev.vars`.
- RLS protects human users; the MCP server's service role bypasses RLS by design — keep its
  writes scoped to the right profile/cart.
- Honesty in commerce: never imply an order/charge happened when it did not.

## Dev workflow

```bash
bun install                      # from repo root (workspaces)
# DB — project is IPv6-direct-only; use the IPv4 SESSION POOLER:
#   host aws-1-us-west-1.pooler.supabase.com  user postgres.zcntusdtohufqxjfftqr  port 5432
#   DATABASE_URL lives in the gitignored .env. Apply migrations with:
bun supabase/apply.ts supabase/migrations/0001_init.sql supabase/seed/seed.sql --apply
# Server + tunnel + Stripe:
bun run dev:mcp                  # mcp-use server on :3001
bun run tunnel                   # OpenAI Secure MCP Tunnel → public /mcp URL
bun run stripe:listen           # forward Stripe webhooks → localhost:3001/stripe/webhook
```
Then add a custom connector in ChatGPT (developer mode) pointing at the tunnel's `/mcp` URL.

## MCP tool surface (target)

| Tool | Purpose |
|------|---------|
| `get_or_create_session` | Resolve/create a profile by external_id + an open cart. Returns session_id, cart_id, credits. |
| `list_products` | Catalog (optionally by kind) with preview URLs. |
| `create_design_and_add_item` | Persist a design (prompt/upload) and add a configured line item to the cart. |
| `get_cart_summary` | Items, subtotal, credits, human-readable summary. |
| `checkout` | Create a Stripe Checkout Session + a pending order; return checkout URL. (Never on preview.) |
| `list_paid_orders_for_operator` | Paid orders with art + variant + address for manual POD fulfillment. |

Tool descriptions stay concise and non-promotional (Apps SDK guideline).

## Priority order

1. Supabase schema applied + seeded (the missing backbone).
2. `checkout` + Stripe webhook persisting orders against that schema.
3. Port the mcp-use 3D widget + remaining tools into `apps/mcp-server`, Shopify stripped.
4. Standalone `apps/web` store.

## Out of scope (POC)

Real Printify/Printful API. AR try-on (use mockups). ACP/UCP/x402 protocols (schema has
`agent_ref`/credits fields, but don't implement the protocols yet). Real charges.

## Docker

- `Dockerfile` — multi-stage: `oven/bun:1` builder bundles `apps/mcp-server` to one file;
  `oven/bun:1-distroless` runtime ships only `dist/` (no shell, no `node_modules`, non-root).
- `.dockerignore` keeps the build context tiny and blocks `.env` from ever entering a layer.
- `docker compose up` runs the dev container (live reload; `.env` via `env_file`, never baked in).
- CI (`.github/workflows/ci.yml`) typechecks + builds + builds the image on every push/PR.
- Keep the runtime image buildable: `apps/mcp-server` must stay Bun-runnable as you port the
  real mcp-use app over the current skeleton (`apps/mcp-server/src/index.ts`).

## Reference

- OpenAI Apps SDK + tunnels: `docs/openai/` (offline capture, fetched 2026-06-05).
- Predecessor work + ISA: `../agentfirst.shop/mcp-visual-app/`, `../agentfirst.shop/mcp-server/`.
- ADRs: `docs/decisions/`.
