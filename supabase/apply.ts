#!/usr/bin/env bun
// Minimal migration/seed runner. Reads DATABASE_URL from the environment
// (never hardcode credentials here). Usage:
//   DATABASE_URL=postgres://... bun supabase/apply.ts file1.sql file2.sql [--apply]
// Without --apply it only connects and reports. With --apply it runs the files,
// but refuses if app tables already exist (so it never clobbers a live DB).
import { SQL } from "bun";

const url = process.env.DATABASE_URL;
if (!url) {
  console.error("DATABASE_URL not set");
  process.exit(1);
}

const args = process.argv.slice(2);
const apply = args.includes("--apply");
const files = args.filter((a) => !a.startsWith("--"));
const APP_TABLES = ["profiles", "products", "designs", "carts", "cart_items", "orders", "credits_ledger"];

const sql = new SQL(url);

// Split on ';' while respecting $$ dollar-quoted bodies.
function splitSql(s: string): string[] {
  const out: string[] = [];
  let buf = "";
  let dollar = false;
  for (let i = 0; i < s.length; i++) {
    if (s.slice(i, i + 2) === "$$") {
      dollar = !dollar;
      buf += "$$";
      i++;
      continue;
    }
    const c = s[i];
    if (c === ";" && !dollar) {
      if (buf.trim()) out.push(buf.trim());
      buf = "";
    } else {
      buf += c;
    }
  }
  if (buf.trim()) out.push(buf.trim());
  return out;
}

async function listTables(): Promise<string[]> {
  const rows = await sql`select tablename from pg_tables where schemaname='public' order by 1`;
  return rows.map((r: { tablename: string }) => r.tablename);
}

async function main() {
  const v = await sql`select version() as version`;
  console.log("✓ connected:", String(v[0].version).split(" on ")[0]);

  const before = await listTables();
  console.log("public tables before:", before.length ? before.join(", ") : "(none)");

  if (!apply) {
    console.log("\n(check-only — pass --apply to run the SQL files)");
    await sql.end();
    return;
  }

  const collision = APP_TABLES.filter((t) => before.includes(t));
  if (collision.length) {
    console.error(`\n✗ refusing to apply: app tables already exist -> ${collision.join(", ")}`);
    console.error("  (drop them manually or use a fresh project if you intend to recreate)");
    await sql.end();
    process.exit(2);
  }

  for (const f of files) {
    const content = await Bun.file(f).text();
    console.log(`\n--- applying ${f} (${content.length} bytes) ---`);
    try {
      await sql.unsafe(content);
    } catch (e) {
      console.error("  multi-statement run failed, retrying statement-by-statement:", (e as Error).message);
      for (const stmt of splitSql(content)) await sql.unsafe(stmt);
    }
    console.log(`  ✓ applied ${f}`);
  }

  const after = await listTables();
  console.log("\npublic tables after:", after.join(", "));
  try {
    const p = await sql`select count(*)::int as n from products`;
    console.log("products rows:", p[0].n);
  } catch {}
  await sql.end();
}

main().catch((e) => {
  console.error("FATAL:", (e as Error).message);
  process.exit(1);
});
