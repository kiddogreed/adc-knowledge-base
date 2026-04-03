# My Project — Developer Knowledge Base

This document is the seed corpus for the ADC knowledge base.
It covers Prisma, PostgreSQL indexing, and common patterns.

## Prisma: Adding Indexes to Foreign Keys

By default, Prisma does **not** automatically create an index on foreign key columns.
You must declare them explicitly with `@@index` in the model:

```prisma
model Post {
  id       Int    @id @default(autoincrement())
  authorId Int
  author   User   @relation(fields: [authorId], references: [id])

  @@index([authorId])   // <-- required for fast JOIN / WHERE queries
}
```

Without this index, queries that filter or join on `authorId` will perform a
full sequential scan on the `Post` table — catastrophic at scale.

**Rule of thumb:** Every foreign key column should have an index unless the
table has fewer than ~1,000 rows.

---

## Prisma: Composite Indexes

Use `@@index([field1, field2])` for queries that filter on multiple columns together.
Order matters — place the most selective (highest cardinality) column first.

```prisma
model Event {
  id        Int      @id @default(autoincrement())
  userId    Int
  type      String
  createdAt DateTime @default(now())

  // Supports: WHERE userId = ? AND type = ?
  @@index([userId, type])
}
```

---

## Prisma: Unique Constraints vs Unique Indexes

`@unique` and `@@unique` both create a unique B-tree index in PostgreSQL.
Use `@@unique` for composite uniqueness:

```prisma
model Membership {
  userId Int
  orgId  Int

  @@unique([userId, orgId])   // one membership per user per org
}
```

---

## PostgreSQL: B-tree vs GIN vs GiST Indexes

| Type   | Best for                                      |
|--------|-----------------------------------------------|
| B-tree | Equality, range queries (default)             |
| GIN    | Full-text search, JSONB containment           |
| GiST   | Geometric types, full-text with ranking       |
| IVFFlat| Approximate nearest-neighbour (pgvector)      |
| HNSW   | Fast ANN with higher recall (pgvector ≥ 0.5)  |

---

## pgvector: Choosing Between IVFFlat and HNSW

- **IVFFlat** — lower memory, faster index build, good for bulk-seeded tables.
  Set `lists ≈ sqrt(num_rows)`. Tune `ivfflat.probes` at query time (10–50).
- **HNSW** — higher recall, faster queries, but more memory and slower build.
  Preferred for tables that receive continuous inserts (no need to rebuild).

```sql
-- IVFFlat (created in migration)
CREATE INDEX ON "CodeSnippet" USING ivfflat (embedding vector_cosine_ops)
WITH (lists = 100);

-- HNSW alternative (pgvector >= 0.5)
CREATE INDEX ON "CodeSnippet" USING hnsw (embedding vector_cosine_ops);
```

---

## Prisma Migrations: Raw SQL Escape Hatch

When Prisma cannot express a DDL statement (e.g., pgvector columns, custom
GIN indexes), use `--create-only` to generate an empty migration file, then
edit the SQL manually:

```bash
npx prisma migrate dev --create-only --name add_gin_index
# Edit prisma/migrations/<timestamp>_add_gin_index/migration.sql
npx prisma migrate dev
```

---

## Environment Variables: DATABASE_URL

Prisma reads the connection string from `DATABASE_URL` in your `.env` file.
Always use connection pooling in production (e.g., PgBouncer or Supabase pooler):

```
# Development
DATABASE_URL="postgresql://postgres:pass@localhost:5432/adc_db?schema=public"

# Production (with pooler)
DATABASE_URL="postgresql://user:pass@pooler.host:6543/db?pgbouncer=true&connection_limit=1"
```

---

## OpenAI Embeddings: Model Comparison

| Model                    | Dimensions | Cost       | Notes                     |
|--------------------------|------------|------------|---------------------------|
| text-embedding-ada-002   | 1536       | $0.10/1M   | Battle-tested, stable API |
| text-embedding-3-small   | 1536       | $0.02/1M   | 5x cheaper, similar quality|
| text-embedding-3-large   | 3072       | $0.13/1M   | Best quality, larger schema|

For most knowledge base use cases, `text-embedding-3-small` offers the best
price-to-performance ratio. Update the model name and `vector(1536)` size
together if you switch.
