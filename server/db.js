import { readdir, readFile } from "node:fs/promises";
import pg from "pg";

const databaseUrl = process.env.DATABASE_URL?.trim() ?? "";
let pool;
let local;

/** Run one parameterized query and return its rows. */
export async function sql(text, params = []) {
  if (databaseUrl !== "") return (await getPool().query(text, params)).rows;
  return (await (await getLocal()).query(text, params)).rows;
}

/** Run `work(query)` in one transaction. */
export async function transaction(work) {
  if (databaseUrl === "") {
    const db = await getLocal();
    return db.transaction((tx) => work(async (text, params = []) => (await tx.query(text, params)).rows));
  }
  const client = await getPool().connect();
  try {
    await client.query("begin");
    const result = await work(async (text, params = []) => (await client.query(text, params)).rows);
    await client.query("commit");
    return result;
  } catch (error) {
    await client.query("rollback").catch(() => {});
    throw error;
  } finally {
    client.release();
  }
}

function getPool() {
  pool ??= new pg.Pool({ connectionString: databaseUrl, max: 5 });
  return pool;
}

function getLocal() {
  // An in-memory fallback on the published host would silently lose records.
  if (process.env.VERCEL || process.env.CURSOR_APP_ID) {
    throw new Error("DATABASE_URL is not set");
  }
  local ??= startLocal().catch((error) => {
    local = undefined;
    throw error;
  });
  return local;
}

async function startLocal() {
  const { PGlite } = await import("@electric-sql/pglite");
  const db = new PGlite();
  const dir = new URL("../migrations/", import.meta.url);
  const files = (await readdir(dir)).filter((f) => f.endsWith(".sql")).sort();
  for (const file of files) await db.exec(await readFile(new URL(file, dir), "utf8"));
  return db;
}
