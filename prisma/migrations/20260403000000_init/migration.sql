-- ============================================================
-- Migration: 20260403000000_init
-- Purpose  : Enable pgvector and create the CodeSnippet table.
--
-- HOW TO APPLY:
--   1. Run: npx prisma migrate dev --name init
--      (Prisma will detect this file and apply it automatically.)
--   OR for an existing DB:
--      npx prisma migrate deploy
-- ============================================================

-- Step 1: Enable the pgvector extension (requires pg ≥ 11, pgvector ≥ 0.4)
CREATE EXTENSION IF NOT EXISTS vector;

-- Step 2: Create the CodeSnippet table
CREATE TABLE "CodeSnippet" (
    "id"        SERIAL          NOT NULL,
    "content"   TEXT            NOT NULL,
    "embedding" vector(1536),               -- 1536-dim OpenAI ada-002 vector
    "createdAt" TIMESTAMP(3)    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "CodeSnippet_pkey" PRIMARY KEY ("id")
);

-- Step 3: IVFFlat index for fast approximate cosine-similarity search.
-- `lists` = sqrt(num_rows) is a good starting point; tune after seeding.
-- You must run: SET ivfflat.probes = 10; at query time for best recall.
CREATE INDEX "CodeSnippet_embedding_idx"
    ON "CodeSnippet"
    USING ivfflat (embedding vector_cosine_ops)
    WITH (lists = 100);
