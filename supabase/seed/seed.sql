-- seed.sql — launch-pack catalog (the dev-humor tee line from designs/v1).
-- preview_url is a storage path; upload the matching assets/designs/v1/*.png
-- to a public Supabase Storage bucket, then point these at the public URLs.
-- Pricing: blank cost ~$13.75 (Printify), $25.00 retail ≈ 45% margin.

insert into public.products (slug, name, kind, base_price_cents, variant_meta, preview_url) values
  ('agent-first',        'Agent First',        'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, 'designs/v1/agent-first-mockup.png'),
  ('let-it-cook',        'Let It Cook',        'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, 'designs/v1/let-it-cook-mockup.png'),
  ('one-shot-it',        'One-Shot It',        'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, 'designs/v1/one-shot-it-mockup.png'),
  ('tab-tab-tab',        'Tab Tab Tab',        'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, 'designs/v1/tab-tab-tab-mockup.png'),
  ('accept-all',         'Accept All',         'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, 'designs/v1/accept-all-mockup.png'),
  ('ship-it',            'Ship It',            'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, null),
  ('rubber-duck-llm',    'Rubber Duck LLM',    'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, null),
  ('retry-with-backoff', 'Retry With Backoff', 'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, null),
  ('clear',              'Clear',              'tshirt', 2500,
     '{"colors":["black","white","navy"],"sizes":["S","M","L","XL","2XL"]}'::jsonb, null)
on conflict (slug) do nothing;
