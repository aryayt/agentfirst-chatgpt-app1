# HANDOFF — AgentFirst Merch POC

> Written 2026-06-05 by the prior session. For a fresh long-running session to continue the build.
> **Read these first (source of truth — this doc does not duplicate them):**
> `AGENTS.md` · `CLAUDE.md` · `docs/decisions/0007-pivot-to-stripe-supabase-mcp.md` ·
> `docs/openai/INDEX.md` · predecessor build: `../agentfirst.shop/mcp-visual-app/ISA.md`

## Mission
A ChatGPT app (OpenAI Apps SDK / MCP) where a user designs custom merch, previews it on a
rotatable 3D shirt, and pays via **Stripe TEST** checkout; the order persists in **Supabase**;
we fulfill **manually** on Printify/Printful. Arya's north star: *"start collecting [test]
payments and test the hypothesis."* Web deploys to **Vercel**. **No Shopify.**

## Verified current state (DONE — don't redo)
- Repo: `/Users/aryateja/shop/agentfirst-chatgpt-app1` (Bun workspaces: `apps/mcp-server`,
  `apps/web` — both empty dirs; `supabase/`, `docs/`, `assets/` populated).
- **Supabase schema applied + verified** (project `zcntusdtohufqxjfftqr`, us-west-1, PG 17.6):
  7 tables, RLS on all, 9 policies, **9 products seeded**. Files: `supabase/migrations/0001_init.sql`,
  `supabase/seed/seed.sql`. Re-run/extend with `bun supabase/apply.ts <file.sql> --apply` (it
  refuses to clobber existing app tables).
- **All credentials verified working**, stored in the **gitignored `.env`**: Supabase publishable
  read ✅, Supabase secret 200 ✅, Stripe test `/v1/balance` `livemode=false` ✅.
- `.mcp.json` registers the Supabase MCP for this project — run `claude /mcp` → authenticate
  `supabase` to get DB/storage/docs MCP tools against the *right* project.
- OpenAI Apps SDK + Secure MCP Tunnel docs captured offline (`docs/openai/`). Design mockups in
  `assets/designs/v1/` (print-res files stay in `../agentfirst.shop/designs/`).

## Credentials — all in `.env` (gitignored; never commit/echo/paste)
- **Server (bypasses RLS):** `SUPABASE_SECRET_KEY` (`sb_secret_…`, new format — use *instead of*
  legacy service_role). Never put in a browser bundle.
- **Browser/public:** `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_ANON_KEY`.
- **Migrations:** `DATABASE_URL` (IPv4 **session pooler** — the direct host is IPv6-only/unreachable).
- **Stripe TEST:** `STRIPE_SECRET_KEY`, `STRIPE_PUBLISHABLE_KEY`, `STRIPE_RESTRICTED_KEY`.
  `STRIPE_WEBHOOK_SECRET` is produced by `stripe listen` — fill it then.

## Build plan (ordered; verify each step)
0. `bun install` at root. **Read the `mcp-builder` / `chatgpt-app-builder` skill before any MCP code.**
1. **Port the app** from `../agentfirst.shop/mcp-visual-app/` (3D widget: `widget.tsx`, `types.ts`,
   `checkout.ts`, styles) + server logic from `../agentfirst.shop/mcp-server/src/`
   (`pricing.ts`, `designs.ts`, `safety.ts`, `customize.ts`, `designPrompt.ts`, `gemini.ts`,
   `printify.ts`, tests) into `apps/mcp-server`. **Drop** `shopify.ts` + all Shopify env. Decide
   host now (see Deploy) and adapt the entry from CF-Workers `wrangler` → Bun/mcp-use if moving off
   Workers. Verify: `bun run build` + tests green.
2. **Supabase client (server-only)** with `SUPABASE_SECRET_KEY`. Implement the MCP tools wired to
   the schema — see `AGENTS.md` → *MCP tool surface*: `get_or_create_session`, `list_products`,
   `create_design_and_add_item`, `get_cart_summary`, `checkout`, `list_paid_orders_for_operator`.
   Smoke-test each tool.
3. **`checkout` tool**: creates a Stripe Checkout Session (inline `price_data`) **and** an `orders`
   row (`pending_payment`, `stripe_session_id`). MUST stay out of any preview/read tool — preview is
   side-effect-free (predecessor ADR; see ISA.md Changelog).
4. **Stripe webhook** `POST /stripe/webhook`: on `checkout.session.completed`, flip the order to
   `paid` (+`paid_at`). Verify with `stripe listen` + `stripe trigger checkout.session.completed`.
5. **Storage**: upload `assets/designs/v1/*` to a public Supabase Storage bucket; backfill
   `products.preview_url` with the public URLs.
6. **Go live (dev)**: server on `:3001` → OpenAI Secure MCP Tunnel (`docs/openai/05-deploy-and-tunnels.md`)
   → add custom connector in ChatGPT (developer mode). Verify full flow: 3D widget renders, test card
   `4242 4242 4242 4242` completes checkout, order flips to `paid`. **Verify visually with Interceptor.**
7. **`apps/web`** (Vite + React) — same flow for humans (publishable key + Supabase Auth, RLS).
   Deploy to Vercel. Lower priority than the ChatGPT flow.

## Gotchas
- **No Shopify. Stripe TEST keys only** (live keys exist on this machine — never read/use them).
- Supabase direct host is IPv6-only → always use the pooler `DATABASE_URL`.
- `SUPABASE_SECRET_KEY` / `sk_test_` never enter a browser/Vite bundle.
- Predecessor widget = React 19 + `@react-three/fiber` + `drei`, procedural shirt (no external GLB),
  no A2UI/CopilotKit. Keep it that way.
- Bun only (never npm/npx). TS, Bun+Node compatible.
- Never claim a UI renders or a deploy works without **Interceptor** verification.

## Suggested skills
`mcp-builder`/`chatgpt-app-builder` (mandatory), `stripe-best-practices` + `stripe:test-cards`,
`Interceptor` (visual verify), Supabase agent skills (`npx skills add supabase/agent-skills`).
Use the `Forge` agent for heavy E4 coding; verify with `Interceptor`.

## Run it long
Prefix the first message with `ultracode` to get a multi-phase workflow, or use OMC `/autopilot`
/ `/ultrawork`, or just execute the build plan top-to-bottom verifying each step.

## Deploy / domain
Web → **Vercel**. MCP server: dev via OpenAI tunnel; prod host TBD. Domain `agentfirst.shop` owned.
Target = a live, ChatGPT-connectable demo that takes a Stripe **test** payment end-to-end.
