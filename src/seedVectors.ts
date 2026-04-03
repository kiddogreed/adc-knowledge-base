/**
 * seedVectors.ts
 * ─────────────────────────────────────────────────────────────────────
 * ADC Phase 1 — Seed the knowledge base.
 *
 * What it does:
 *   1. Reads `docs/myProject.md` (or any text file you point it at).
 *   2. Splits the text into ~500-char chunks on natural line breaks.
 *   3. Calls OpenAI's text-embedding-ada-002 for each chunk.
 *   4. Inserts each chunk + its 1536-dim vector into the CodeSnippet table.
 *
 * Run:
 *   npm run seed
 *   (or: npx ts-node -r dotenv/config src/seedVectors.ts)
 */

import { PrismaClient } from "@prisma/client";
import * as fs from "fs";
import * as path from "path";
import { embed } from "./localEmbed";

// ─── Clients ────────────────────────────────────────────────────────────────

const prisma = new PrismaClient();

// ─── Config ─────────────────────────────────────────────────────────────────

const CHUNK_SIZE = 500; // target characters per chunk
const SOURCE_FILE = path.resolve(__dirname, "../docs/knowledge_base.md");

// ─── Helpers ────────────────────────────────────────────────────────────────

/**
 * Splits `text` into chunks of at most `chunkSize` characters.
 * Prefers splitting on a newline near the boundary to keep paragraphs intact.
 */
export function chunkText(text: string, chunkSize = CHUNK_SIZE): string[] {
  const chunks: string[] = [];
  let start = 0;

  while (start < text.length) {
    let end = Math.min(start + chunkSize, text.length);

    // Walk back to the last newline within the window so we don't mid-sentence split.
    if (end < text.length) {
      const lastNewline = text.lastIndexOf("\n", end);
      if (lastNewline > start) end = lastNewline;
    }

    const chunk = text.slice(start, end).trim();
    if (chunk.length > 0) chunks.push(chunk);

    start = end + 1;
  }

  return chunks;
}

/**
 * Returns the embedding vector for a piece of text using local model.
 */
async function generateEmbedding(text: string): Promise<number[]> {
  return await embed(text);
}

// ─── Main ────────────────────────────────────────────────────────────────────

/**
 * Seeds a file at the given path: reads, chunks, embeds, stores.
 * Returns the number of chunks inserted.
 */
export async function seedFile(filePath: string): Promise<number> {
  if (!fs.existsSync(filePath)) {
    throw new Error(`Source file not found: ${filePath}`);
  }

  const raw = fs.readFileSync(filePath, "utf-8");
  const chunks = chunkText(raw);

  console.log(`✂️  Seeding "${path.basename(filePath)}" — ${chunks.length} chunks…`);

  for (let i = 0; i < chunks.length; i++) {
    const chunk = chunks[i];
    const embedding = await generateEmbedding(chunk);

    await prisma.$executeRawUnsafe(
      `INSERT INTO "CodeSnippet" (content, embedding, "createdAt")
       VALUES ($1, $2::vector, NOW())`,
      chunk,
      `[${embedding.join(",")}]`
    );

    console.log(
      `  [${String(i + 1).padStart(String(chunks.length).length, "0")}/${chunks.length}] ` +
      `Stored chunk (${chunk.length} chars)`
    );
  }

  return chunks.length;
}

async function main(): Promise<void> {
  console.log(`\n📄 Reading: ${SOURCE_FILE}`);
  const count = await seedFile(SOURCE_FILE);
  console.log(`\n✅ Done — ${count} chunks embedded and stored in CodeSnippet.`);
}

if (require.main === module) {
  main()
    .catch((err) => {
      console.error("❌ Seed failed:", err);
      process.exit(1);
    })
    .finally(() => prisma.$disconnect());
}
