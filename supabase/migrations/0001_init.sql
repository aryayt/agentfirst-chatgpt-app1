-- 0001_init.sql — AgentFirst Merch POC: core commerce schema
-- Postgres (Supabase). RLS is ON for every user-owned table.
-- The MCP server uses the SERVICE ROLE key (bypasses RLS) to act on behalf of
-- anonymous ChatGPT/agent shoppers. The web app uses the ANON key + Supabase Auth,
-- so RLS is what protects human users.

create extension if not exists pgcrypto;

-- ── profiles ────────────────────────────────────────────────────────────────
-- One row per shopper. A profile may be backed by a Supabase Auth user
-- (human, via the web app) OR by an external_id (agent/ChatGPT session, no auth).
create table public.profiles (
  id            uuid primary key default gen_random_uuid(),
  auth_user_id  uuid unique references auth.users(id) on delete cascade,
  external_id   text unique,                       -- ChatGPT/agent user ref
  role          text not null default 'shopper' check (role in ('shopper','owner')),
  email         text,
  store_name    text,
  store_url     text,
  created_at    timestamptz not null default now()
);

-- ── products (catalog) ───────────────────────────────────────────────────────
create table public.products (
  id               uuid primary key default gen_random_uuid(),
  slug             text unique not null,
  name             text not null,
  kind             text not null check (kind in ('tshirt','mug','cap')),
  base_price_cents integer not null check (base_price_cents >= 0),
  variant_meta     jsonb not null default '{}'::jsonb,   -- {colors:[], sizes:[]}
  preview_url      text,                                  -- catalog thumbnail (storage)
  active           boolean not null default true,
  created_at       timestamptz not null default now()
);

-- ── designs (user/agent artwork) ─────────────────────────────────────────────
create table public.designs (
  id               uuid primary key default gen_random_uuid(),
  owner_id         uuid references public.profiles(id) on delete set null,
  title            text not null,
  prompt_text      text,
  source_image_url text,                 -- original upload / AI source
  final_art_url    text,                 -- processed/printable art
  created_at       timestamptz not null default now()
);

-- ── carts ────────────────────────────────────────────────────────────────────
create table public.carts (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references public.profiles(id) on delete cascade,
  agent_ref   text,
  status      text not null default 'open' check (status in ('open','checked_out','abandoned')),
  created_at  timestamptz not null default now()
);

-- ── cart_items ───────────────────────────────────────────────────────────────
create table public.cart_items (
  id               uuid primary key default gen_random_uuid(),
  cart_id          uuid not null references public.carts(id) on delete cascade,
  product_id       uuid references public.products(id),
  design_id        uuid references public.designs(id),
  variant          text,                         -- e.g. "black / L"
  qty              integer not null default 1 check (qty > 0),
  unit_price_cents integer not null check (unit_price_cents >= 0),
  created_at       timestamptz not null default now()
);

-- ── orders ───────────────────────────────────────────────────────────────────
create table public.orders (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid references public.profiles(id) on delete set null,
  cart_id            uuid references public.carts(id),
  agent_ref          text,
  stripe_session_id  text unique,
  amount_total_cents integer,
  currency           text not null default 'usd',
  email              text,
  shipping_address   jsonb,
  status             text not null default 'pending_payment'
                       check (status in ('pending_payment','paid','fulfilled','cancelled')),
  created_at         timestamptz not null default now(),
  paid_at            timestamptz,
  fulfilled_at       timestamptz
);

-- ── credits_ledger (optional preview credits) ────────────────────────────────
create table public.credits_ledger (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references public.profiles(id) on delete cascade,
  delta_cents         integer not null,
  reason              text not null,
  balance_after_cents integer not null,
  created_at          timestamptz not null default now()
);

-- ── helper: profile id for the current authed user ───────────────────────────
create or replace function public.current_profile_id() returns uuid
  language sql stable security definer set search_path = public as
$$ select id from public.profiles where auth_user_id = auth.uid() $$;

-- ── indexes ──────────────────────────────────────────────────────────────────
create index idx_carts_user        on public.carts(user_id);
create index idx_cart_items_cart    on public.cart_items(cart_id);
create index idx_designs_owner      on public.designs(owner_id);
create index idx_orders_user        on public.orders(user_id);
create index idx_orders_stripe      on public.orders(stripe_session_id);
create index idx_credits_user       on public.credits_ledger(user_id);

-- ── Row Level Security ───────────────────────────────────────────────────────
alter table public.profiles       enable row level security;
alter table public.products       enable row level security;
alter table public.designs        enable row level security;
alter table public.carts          enable row level security;
alter table public.cart_items     enable row level security;
alter table public.orders         enable row level security;
alter table public.credits_ledger enable row level security;

-- products: anyone may read active products; no public writes
create policy products_read_all on public.products
  for select using (active = true);

-- profiles: a user sees and updates only their own
create policy profiles_self_read on public.profiles
  for select using (auth_user_id = auth.uid());
create policy profiles_self_update on public.profiles
  for update using (auth_user_id = auth.uid());

-- designs: owner-scoped
create policy designs_owner_read on public.designs
  for select using (owner_id = public.current_profile_id());
create policy designs_owner_write on public.designs
  for insert with check (owner_id = public.current_profile_id());

-- carts: owner-scoped (full CRUD)
create policy carts_owner_all on public.carts
  for all using (user_id = public.current_profile_id())
  with check (user_id = public.current_profile_id());

-- cart_items: scoped through the parent cart's owner
create policy cart_items_owner_all on public.cart_items
  for all using (
    exists (select 1 from public.carts c
            where c.id = cart_items.cart_id and c.user_id = public.current_profile_id()))
  with check (
    exists (select 1 from public.carts c
            where c.id = cart_items.cart_id and c.user_id = public.current_profile_id()));

-- orders: owner read-only (writes happen via service role / Stripe webhook)
create policy orders_owner_read on public.orders
  for select using (user_id = public.current_profile_id());

-- credits_ledger: owner read-only
create policy credits_owner_read on public.credits_ledger
  for select using (user_id = public.current_profile_id());
