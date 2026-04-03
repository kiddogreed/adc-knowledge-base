-- Migration: 20260403000001_fix_vector_dim
-- Switches embedding column from vector(1536) to vector(384)
-- to match the local all-MiniLM-L6-v2 model output.

-- Drop old index and column
DROP INDEX IF EXISTS "CodeSnippet_embedding_idx";
ALTER TABLE "CodeSnippet" DROP COLUMN IF EXISTS "embedding";

-- Re-add with correct dimension
ALTER TABLE "CodeSnippet" ADD COLUMN "embedding" vector(384);

-- Recreate IVFFlat index for 384-dim cosine search
CREATE INDEX "CodeSnippet_embedding_idx"
    ON "CodeSnippet"
    USING ivfflat (embedding vector_cosine_ops)
    WITH (lists = 100);
