# 0007 — Pivot: Stripe + Supabase + MCP app (drop Shopify)

- **Status:** Accepted (2026-06-05)
- **Supersedes:** 0001 (Shopify Dawn storefront), 0002 (Shopify CLI), 0004 (Shopify-first)
- **Revisits:** 0005 (Cloudflare Workers), 0006 (Printify POD)

## Context

The original `agentfirst.shop` line tried a Shopify-first storefront. That was painful and
is being abandoned. Meanwhile the hard part already shipped: an **mcp-use + Vite** ChatGPT
app with a **React 19 + Three.js 3D t-shirt configurator** (rotate, upload art, live decal,
color/size, live pricing) and a **Stripe Checkout Session** tool with graceful fallback
(see `agentfirst.shop/mcp-visual-app/ISA.md`, 35/40 verified). What it lacks is a
persistence layer and order capture.

## Decision

Build the POC on this stack, in a clean repo (`agentfirst-chatgpt-app1`):

- **Channel:** OpenAI Apps SDK (MCP) first; Gemini/Claude/other MCP hosts later.
- **App framework:** `mcp-use` (TypeScript) + Vite for widgets. Bun for tooling/runtime;
  code kept Bun+Node compatible.
- **Payments:** Stripe **test mode**. External Checkout (return a URL); no in-chat charges.
- **Data:** Supabase — Auth + Postgres + Storage. Schema in `supabase/migrations/0001_init.sql`.
- **Fulfillment:** **Manual** on Printify/Printful for now. Capture full order data
  (design art, variant, address) so an operator can place it by hand. No POD API yet.
- **No Shopify.** The old `theme/` and `shopify.ts` are reference-only, not carried over.

## Open / provisional

- **Deploy target** (revisits 0005): dev runs locally on Bun exposed via the OpenAI Secure
  MCP Tunnel. Production host (Cloudflare Workers reuse vs. Vercel/Fly) is **not yet fixed** —
  tracked separately; do not hardcode a host.
- **POD provider** (revisits 0006): order schema is provider-agnostic; Printify vs Printful
  is a fulfillment-time choice, not a code dependency for the POC.

## Consequences

- Carry over from `agentfirst.shop`: the mcp-use widget (3D configurator), the Stripe
  checkout tool, pricing/designs logic + tests, the design assets. Drop: Shopify theme,
  `shopify.ts`, Shopify env.
- New work: Supabase schema + RLS, wiring MCP tools to persist designs/carts/orders, the
  Stripe webhook → mark orders paid, catalog seed, and (later) the standalone web store.
