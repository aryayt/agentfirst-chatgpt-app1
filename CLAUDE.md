# CLAUDE.md

**Read `AGENTS.md` first — it is the source of truth for this repo.** This file only adds
Claude Code specifics. Arya's global PAI rules also apply.

## Repo TL;DR

ChatGPT (OpenAI Apps SDK / MCP) app to design custom merch, preview on a 3D shirt, and pay
via Stripe **test mode**; orders persist in **Supabase**; fulfillment is **manual** on
Printify/Printful. Stack: **Bun + TypeScript + mcp-use + Vite + Supabase + Stripe**. **No Shopify.**

## Hard rules

- **Bun only** (never npm/npx). **TypeScript only.** Keep server code Bun+Node compatible.
- **Stripe: test keys only** (`sk_test_`/`pk_test_`). Live keys exist on this machine — never
  read, copy, or write them. **Never commit secrets**; `.env*` is gitignored.
- **`SUPABASE_SERVICE_ROLE_KEY` never enters a browser/Vite bundle.**
- Before any MCP server work (`server.tool`/`resource`/widget), consult the **`mcp-builder` /
  `chatgpt-app-builder`** skill references.
- Supabase changes go through **migrations** (`supabase/migrations/`), never ad-hoc SQL on prod.
- Verify any web/widget claim with the **Interceptor** skill — never assert "it renders" unseen.

## Where things are

- Schema: `supabase/migrations/0001_init.sql` · seed: `supabase/seed/seed.sql`
- OpenAI docs (offline): `docs/openai/` · ADRs: `docs/decisions/`
- Reusable predecessor code: `../agentfirst.shop/mcp-visual-app/` (3D widget + checkout),
  `../agentfirst.shop/mcp-server/` (pricing/designs/printify/safety; drop `shopify.ts`).

## Current state

Foundation scaffolded **and Supabase schema + RLS applied** (project `zcntusdtohufqxjfftqr`,
us-west-1, PG 17.6 — 7 tables, 9 policies, 9 products seeded). DB reached via the IPv4 session
pooler; `DATABASE_URL` is in the gitignored `.env`. Apply more migrations with
`bun supabase/apply.ts <file.sql> --apply`.

Still needed before the server runs: `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and
Stripe **test** keys (into `.env`). Next: port the mcp-use 3D widget into `apps/mcp-server`,
wire MCP tools to Supabase, add the Stripe webhook → mark orders paid.
