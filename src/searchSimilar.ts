/**
 * searchSimilar.ts
 * ─────────────────────────────────────────────────────────────────────
 * ADC Phase 1 — Cosine-similarity search over the knowledge base.
 *
 * What it does:
 *   1. Takes a plain-English query string.
 *   2. Embeds it with text-embedding-ada-002 (same model used to seed).
 *   3. Runs a pgvector cosine-distance query (<=> operator).
 *   4. Returns the top-k most relevant CodeSnippet rows.
 *
 * Run (demo mode):
 *   npm run search
 *   (or: npx ts-node -r dotenv/config src/searchSimilar.ts)
 *
 * Import (library mode):
 *   import { searchSimilar } from "./searchSimilar";
 *   const results = await searchSimilar("How do I index a FK in Prisma?");
 */

import { PrismaClient } from "@prisma/client";
import { embed } from "./localEmbed";

// ─── Clients ────────────────────────────────────────────────────────────────

const prisma = new PrismaClient();

// ─── Types ───────────────────────────────────────────────────────────────────

export interface SearchResult {
  id: number;
  content: string;
  /** Cosine distance — 0 means identical, 2 means opposite. */
  distance: number;
}

// ─── Helpers ────────────────────────────────────────────────────────────────

async function generateEmbedding(text: string): Promise<number[]> {
  return await embed(text);
}

// ─── Core function ──────────────────────────────────────────────────────────

/**
 * Searches for the `topK` CodeSnippets most similar to `query`.
 *
 * @param query - Natural language question or keyword phrase.
 * @param topK  - Number of results to return (default: 3).
 */
export async function searchSimilar(
  query: string,
  topK = 3
): Promise<SearchResult[]> {
  const embedding = await generateEmbedding(query);

  // Format the embedding as a pgvector literal string: "[x,y,z,…]"
  const vectorLiteral = `[${embedding.join(",")}]`;

  // SET ivfflat.probes must be a separate statement from the SELECT
  // because Prisma uses prepared statements which don't allow multi-command strings.
  await prisma.$executeRawUnsafe(`SET ivfflat.probes = 10`);

  // The <=> operator is pgvector's cosine distance.
  const results = await prisma.$queryRawUnsafe<SearchResult[]>(
    `SELECT
       id,
       content,
       (embedding <=> $1::vector)::float8 AS distance
     FROM "CodeSnippet"
     ORDER BY embedding <=> $1::vector
     LIMIT $2`,
    vectorLiteral,
    topK
  );

  return results;
}

// ─── Demo entrypoint ─────────────────────────────────────────────────────────

async function main(): Promise<void> {
  const query = "How do I add indexes to Prisma foreign keys?";

  console.log(`\n🔍 Query: "${query}"\n`);

  const results = await searchSimilar(query, 3);

  if (results.length === 0) {
    console.log("No results found. Have you run `npm run seed` yet?");
    return;
  }

  results.forEach((r, i) => {
    const score = (1 - r.distance).toFixed(4); // convert distance to similarity
    console.log(`─── Result ${i + 1}  (similarity: ${score}) [id: ${r.id}] ───`);
    console.log(r.content);
    console.log();
  });
}

if (require.main === module) {
  main()
    .catch((err) => {
      console.error("❌ Search failed:", err);
      process.exit(1);
    })
    .finally(() => prisma.$disconnect());
}
