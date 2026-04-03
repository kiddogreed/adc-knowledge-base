# ADC Knowledge Base — Developer Guide

> **Who this is for:** Someone who wants to understand *why and how* this app was built, even if you are not a programmer yet.
> Read it top to bottom. Every concept is explained before it is used.

---

## Table of Contents

1. [The Big Picture — What Does This App Do?](#1-the-big-picture)
2. [How the Pieces Fit Together](#2-how-the-pieces-fit-together)
3. [The Folder & File Structure](#3-folder--file-structure)
4. [The Database Layer](#4-the-database-layer)
5. [The Embedding Pipeline](#5-the-embedding-pipeline)
6. [The Backend (Server)](#6-the-backend-server)
7. [The Frontend (Web UI)](#7-the-frontend-web-ui)
8. [How They All Talk to Each Other](#8-how-they-all-talk-to-each-other)
9. [Dependencies — What They Are and Why We Chose Them](#9-dependencies)
10. [Testing — Unit and Integration](#10-testing)
11. [Development Phases & Future Improvements](#11-development-phases--future-improvements)

---

## 1. The Big Picture

### What problem are we solving?

Imagine you have a big document — maybe hundreds of pages of notes, a manual, or a knowledge base. You want to ask questions like:

> *"What does pgvector do?"*  
> *"How do I set up a Prisma migration?"*

A normal keyword search would only find exact word matches. Our app goes smarter — it understands the *meaning* of your question and finds the most relevant paragraphs, even if they don't use the exact same words.

This technique is called **RAG — Retrieval-Augmented Generation**. It has two main steps:

| Step | What happens |
|------|-------------|
| **Retrieve** | Find the most relevant text chunks from the knowledge base |
| **Generate** | Feed those chunks to an AI language model to produce a natural-language answer |

### Our stack is 100% local and free

- No OpenAI bill. No cloud. Everything runs on your own computer.
- The AI embedding model runs via Python.
- The AI answer model (LLM) runs via Ollama.
- The database runs in a Docker container.

---

## 2. How the Pieces Fit Together

Think of the app as a pizza restaurant:

```
┌─────────────────────────────────────────────────────────────┐
│                     USER (Web Browser)                       │
│           Types a question, uploads a document               │
└──────────────────────────┬──────────────────────────────────┘
                           │  HTTP request
                           ▼
┌─────────────────────────────────────────────────────────────┐
│               BACKEND — Express Server (Node.js)             │
│   Receives requests, calls the right functions, sends reply  │
└────────┬──────────────────────┬───────────────────┬─────────┘
         │                      │                   │
         ▼                      ▼                   ▼
  ┌─────────────┐    ┌────────────────────┐  ┌──────────────┐
  │  pgvector   │    │  Python Embedding  │  │ Ollama LLM   │
  │  PostgreSQL │    │  (all-MiniLM-L6)   │  │ (Llama 3)    │
  │  (Docker)   │    │  Converts text     │  │ Generates    │
  │  Stores     │    │  → numbers         │  │ answers from │
  │  text +     │    │  (vectors)         │  │ context      │
  │  vectors    │    └────────────────────┘  └──────────────┘
  └─────────────┘
```

**Plain English version:**
- The **browser** is the face of the app — it shows the UI and sends your questions.
- The **Express server** is the brain — it decides what to do with each request.
- **PostgreSQL + pgvector** is the memory — it stores all documents and their mathematical representations.
- **Python + sentence-transformers** is the translator — it converts words into numbers so math can find similar content.
- **Ollama/Llama3** is the speaker — it takes the relevant chunks and writes a human-readable answer.

---

## 3. Folder & File Structure

```
adc/
├── src/                    ← All backend TypeScript code
│   ├── server.ts           ← The Express web server (main entry point)
│   ├── seedVectors.ts      ← Reads docs, chunks, embeds, saves to DB
│   ├── searchSimilar.ts    ← Takes a query, finds closest text in DB
│   ├── localEmbed.ts       ← Bridge from TypeScript → Python for embeddings
│   └── py_embed.py         ← Python script that runs the AI embedding model
│
├── prisma/
│   ├── schema.prisma       ← Database structure definition (the blueprint)
│   └── migrations/         ← SQL snapshots that build/update the database
│
├── public/
│   └── index.html          ← The entire web UI (browser page)
│
├── docs/
│   ├── knowledge_base.md   ← The main document we search through
│   ├── myProject.md        ← Additional reference document
│   └── uploads/            ← Where uploaded files land
│
├── tests/
│   ├── chunkText.test.ts   ← Unit tests for text splitting logic
│   └── api.test.ts         ← Integration tests for all API endpoints
│
├── .env                    ← Secret config (DB password, paths) — NOT in git
├── .env.example            ← Template showing what .env should look like
├── package.json            ← Node.js project config and dependency list
├── tsconfig.json           ← TypeScript compiler settings
└── README.md               ← Quick-start guide
```

> **"Why TypeScript and not just JavaScript?"**  
> TypeScript adds *types* — it tells a function what kind of data it expects. If you accidentally pass a number where a string is needed, TypeScript warns you before you even run the code. It catches bugs early.

---

## 4. The Database Layer

### What is a database?

A database is like a very organised spreadsheet that can handle millions of rows, multiple users at once, and complex queries. We use **PostgreSQL** — one of the most trusted open-source databases in the world.

### What is pgvector?

Normally a database stores words, numbers, and dates. pgvector adds a new data type called a **vector** — an ordered list of numbers (e.g. `[0.12, -0.43, 0.87, ...]`).

These numbers represent the *meaning* of a piece of text. Two vectors that are mathematically close = two pieces of text with similar meaning.

### The schema (blueprint)

**File:** `prisma/schema.prisma`

```prisma
model CodeSnippet {
  id        Int                           @id @default(autoincrement())
  content   String                        // The actual text chunk
  embedding Unsupported("vector(384)")?   // 384 numbers representing meaning
  createdAt DateTime                      @default(now())
}
```

| Column | Plain English |
|--------|--------------|
| `id` | A unique number auto-assigned to every row |
| `content` | The actual text of the chunk (up to ~500 characters) |
| `embedding` | An array of 384 numbers that describe the chunk's meaning |
| `createdAt` | When this row was saved |

> **Why 384 numbers?** The local AI model we use (`all-MiniLM-L6-v2`) always outputs exactly 384 numbers per piece of text. A different model might use 1536 (OpenAI) or 768 (BERT). The number is set by the model, not by us.

### Migrations — making changes safely

**Folder:** `prisma/migrations/`

A migration is a SQL script that describes a *change* to the database. Prisma records every migration so that if you run this project on a new computer, one command (`npx prisma migrate deploy`) replays all changes in order to bring the DB to the correct state.

```sql
-- From: 20260403000000_init/migration.sql
CREATE EXTENSION IF NOT EXISTS vector;   -- Turn on pgvector

CREATE TABLE "CodeSnippet" (
    "id"        SERIAL  NOT NULL,
    "content"   TEXT    NOT NULL,
    "embedding" vector(384),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "CodeSnippet_pkey" PRIMARY KEY ("id")
);
```

### Why Docker for the database?

Docker wraps PostgreSQL + pgvector in a container — an isolated box that behaves identically on every computer. Without Docker you would need to manually install PostgreSQL, then the pgvector plugin, and hope their versions match. Docker makes that one command:

```bash
docker run -d \
  --name postgres-pgvector \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=yourpassword \
  -e POSTGRES_DB=adc_db \
  -p 5433:5432 \
  pgvector/pgvector:pg17
```

The `-p 5433:5432` maps the container's internal port 5432 to your computer's port 5433.

---

## 5. The Embedding Pipeline

### What is an embedding?

An **embedding** is a way to turn a sentence into a list of numbers so that sentences with similar meaning end up as similar lists of numbers — close together in "vector space".

Example (simplified):
```
"What is a dog?"    → [0.91, 0.12, 0.04, ...]
"What is a puppy?"  → [0.89, 0.13, 0.03, ...]  ← very similar
"Database indexes"  → [0.02, 0.78, 0.56, ...]  ← very different
```

### The four-file embedding chain

```
docs/knowledge_base.md
       │
       ▼
src/seedVectors.ts   ← (1) reads file, splits into chunks, calls embed()
       │
       ▼
src/localEmbed.ts    ← (2) TypeScript bridge — spawns a Python subprocess
       │
       ▼
src/py_embed.py      ← (3) Python loads the AI model once, encodes text, prints JSON
       │
       ▼
PostgreSQL           ← (4) vector saved alongside the original text chunk
```

#### Step 1: Chunking — `seedVectors.ts`

We can't embed an entire 10-page document at once. We split it into ~500-character pieces called **chunks**. The function `chunkText()` does this intelligently — it always tries to split on a newline so sentences aren't cut mid-way.

```typescript
// Simplified logic from seedVectors.ts
export function chunkText(text: string, chunkSize = 500): string[] {
  const chunks = [];
  let start = 0;
  while (start < text.length) {
    let end = start + chunkSize;
    const lastNewline = text.lastIndexOf("\n", end);
    if (lastNewline > start) end = lastNewline;   // prefer clean breaks
    chunks.push(text.slice(start, end).trim());
    start = end + 1;
  }
  return chunks;
}
```

#### Step 2: The TypeScript → Python bridge — `localEmbed.ts`

TypeScript (Node.js) doesn't have good AI libraries natively. Python does. So we run a Python script as a *subprocess* — a child program — and read back its output.

```typescript
// Simplified from localEmbed.ts
import { spawn } from 'child_process';

export function embed(text: string): Promise<number[]> {
  return new Promise((resolve, reject) => {
    const py = spawn('python', ['src/py_embed.py', text]);
    let output = '';
    py.stdout.on('data', chunk => output += chunk);
    py.on('close', code => {
      if (code === 0) resolve(JSON.parse(output));  // returns number[]
      else reject('Python error');
    });
  });
}
```

> `spawn` starts an external program. `stdout` is its printed output. `close` fires when it finishes.

#### Step 3: The Python AI model — `py_embed.py`

```python
from sentence_transformers import SentenceTransformer
import sys, json

model = SentenceTransformer('all-MiniLM-L6-v2')  # loads the model once

text = sys.argv[1]                                # receives text from TypeScript
embedding = model.encode([text])[0]              # 384 floats
print(json.dumps(embedding.tolist()))             # printed → TypeScript reads it
```

`sentence_transformers` is a Python library by Hugging Face that makes it easy to run pre-trained embedding models locally.

#### Step 4: Storing — raw SQL via Prisma

Prisma doesn't natively understand `vector` types, so we use raw SQL:

```typescript
await prisma.$executeRawUnsafe(
  `INSERT INTO "CodeSnippet" (content, embedding) VALUES ($1, $2::vector)`,
  chunk,
  `[${vector.join(",")}]`
);
```

### Similarity search — `searchSimilar.ts`

When you type a question, we:
1. Embed the question (same pipeline as above).
2. Ask the database "which stored vectors are closest to this question's vector?"
3. Use pgvector's `<=>` (cosine distance) operator.

```sql
SELECT id, content,
       (embedding <=> $1::vector)::float8 AS distance
FROM "CodeSnippet"
ORDER BY embedding <=> $1::vector
LIMIT $2
```

**Cosine distance** ranges from 0 (identical meaning) to 2 (opposite meaning). Scores below 0.4 are usually very relevant.

---

## 6. The Backend (Server)

**File:** `src/server.ts`

The backend is an **Express** server. Express is a minimal Node.js framework that lets you define routes — URLs that trigger specific functions.

### Endpoints

| Method | URL | What it does |
|--------|-----|-------------|
| `GET` | `/` | Serves `public/index.html` — the web page |
| `POST` | `/api/search` | Returns the top-K most relevant text chunks |
| `POST` | `/api/ask` | Searches + asks Ollama for an AI-generated answer |
| `POST` | `/api/upload` | Accepts a `.md` or `.txt` file, chunks & embeds it |

### Example: the `/api/ask` route (simplified)

```
User sends:  { "query": "What is RAG?" }
                    │
                    ▼
          1. searchSimilar(query)         → finds relevant chunks from DB
                    │
                    ▼
          2. Builds a "context" string    → joins all chunks together
                    │
                    ▼
          3. Sends to Ollama (local LLM)  → "Answer using only this context..."
                    │
                    ▼
          4. Returns:
             { answer: "RAG stands for...", sources: [...], llmAvailable: true }
```

### Fallback behaviour

If Ollama is not running, the server doesn't crash. It returns the search results with a helpful message:

```
"Ollama is not running — showing search results only."
```

This is called **graceful degradation** — the app keeps working even when an optional feature is unavailable.

### File upload — Multer

`multer` is a middleware (a helper that runs between receiving the request and processing it) that handles file uploads. It:
- Saves the file to `docs/uploads/`
- Only allows `.md` and `.txt` files (security: reject unexpected file types)
- Limits file size to 5 MB (security: prevent memory exhaustion)

```typescript
const upload = multer({
  storage,
  fileFilter: (_req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase();
    if ([".md", ".txt"].includes(ext)) cb(null, true);
    else cb(new Error("Only .md and .txt files are allowed"));
  },
  limits: { fileSize: 5 * 1024 * 1024 },
});
```

---

## 7. The Frontend (Web UI)

**File:** `public/index.html`

The entire UI is a single HTML file. It uses no framework (no React, no Vue) — just plain HTML, CSS, and JavaScript. This is intentional for simplicity.

### Structure

```
index.html
├── <head>   → CSS variables (colours, spacing), styles for all components
├── <header> → App title and status badge
└── <main>   → Three cards:
    ├── Card 1: Ask a Question (textarea + "Ask AI" + "Search Only" buttons)
    ├── Card 2: Results (answer display + ranked sources)
    └── Card 3: Upload a Document (file input + Upload button)
```

### How it talks to the backend

JavaScript's built-in `fetch()` function sends HTTP requests directly from the browser:

```javascript
// Simplified from index.html
async function ask(mode) {
  const query = document.querySelector("textarea").value;

  const response = await fetch("/api/ask", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ query, topK: 3 })
  });

  const data = await response.json();
  // data.answer  → string from Ollama
  // data.sources → array of ranked text chunks
  renderResults(data);
}
```

The browser calls `/api/ask`, the Express server handles it, and the browser renders the response. No page reload needed.

### Dark mode design

The design uses **CSS custom properties** (variables) for colours:
```css
:root {
  --bg: #0d1117;       /* Dark background */
  --accent: #58a6ff;   /* Blue highlights */
  --text: #e6edf3;     /* Light text */
}
```
This makes it easy to change the entire colour scheme by editing just the variables.

---

## 8. How They All Talk to Each Other

### Full flow: User asks a question

```
Browser (user types question)
    │
    │  POST /api/ask  { query: "What is RAG?" }
    ▼
Express Server (src/server.ts)
    │
    ├─► searchSimilar(query)  (src/searchSimilar.ts)
    │       │
    │       ├─► embed(query)  (src/localEmbed.ts)
    │       │       │
    │       │       └─► spawn python py_embed.py "What is RAG?"
    │       │               └─► SentenceTransformer.encode(text)
    │       │               └─► prints [0.12, -0.43, ...]  ← JSON to stdout
    │       │
    │       └─► SQL: SELECT ... FROM CodeSnippet ORDER BY embedding <=> $1 LIMIT 3
    │               └─► PostgreSQL returns top 3 chunks
    │
    ├─► Build context string from top 3 chunks
    │
    ├─► POST http://localhost:11434/api/generate  (Ollama)
    │       model: "llama3"
    │       prompt: "Answer using ONLY this context: ...\nQuestion: ..."
    │       └─► Llama3 generates answer text
    │
    └─► Return JSON: { answer, sources, llmAvailable: true }
            │
            ▼
    Browser renders answer in the UI card
```

### Full flow: User uploads a document

```
Browser (user selects file, clicks Upload)
    │
    │  POST /api/upload  (multipart/form-data with file)
    ▼
Express Server (multer middleware)
    │  saves file to docs/uploads/timestamp-filename.md
    │
    └─► seedFile(filePath)  (src/seedVectors.ts)
            │
            ├─► chunkText(fileContent)  →  ["chunk1", "chunk2", ...]
            │
            └─► for each chunk:
                    embed(chunk) → [array of 384 numbers]
                    INSERT INTO CodeSnippet (content, embedding) VALUES (...)
            │
            └─► Return { message: "Seeded X chunks" }
```

---

## 9. Dependencies

### What is a dependency?

A dependency is a pre-written library you add to your project so you don't have to write everything from scratch.

### Runtime dependencies (`dependencies` in package.json)

These are required when the app is actually running:

| Package | What it does | Why we chose it | Alternatives |
|---------|-------------|-----------------|--------------|
| `@prisma/client` | Auto-generated database client — lets TypeScript query the DB safely | Industry standard, great TypeScript support, handles migrations | `drizzle-orm`, `typeorm`, raw `pg` |
| `express` | Web framework — handles HTTP routes and middleware | Most widely used Node.js framework, enormous ecosystem | `fastify` (faster), `koa` (lighter), `hono` (modern) |
| `multer` | File upload handling middleware | Standard Express add-on for `multipart/form-data` | `busboy` (lower level), `formidable` |

### Development dependencies (`devDependencies`)

These are only needed while building or testing, not in production:

| Package | What it does | Why chosen | Alternatives |
|---------|-------------|------------|--------------|
| `typescript` | Adds types to JavaScript — catches bugs at compile time | Best practice for any large JS project | Plain JavaScript (no types) |
| `ts-node` | Runs TypeScript directly without pre-compiling | Faster dev loop — no build step needed | `tsx`, `esbuild-register` |
| `dotenv` | Loads `.env` file into `process.env` | Simple, universal, zero config | `dotenv-flow`, `env-cmd` |
| `prisma` | CLI for DB migrations and schema management | Paired with `@prisma/client` | Same as above |
| `jest` | Test runner | Most popular, great TypeScript support | `vitest` (faster, ESM-native), `mocha` |
| `ts-jest` | Jest plugin that understands TypeScript | Standard pairing with Jest | `vitest` (no plugin needed) |
| `@types/*` | Type definitions for libraries that don't include them | Required for TypeScript to understand Node, Express, etc. | N/A (they're type files, not runtime) |

### Python dependencies (`pip install ...`)

| Package | What it does | Why chosen | Alternatives |
|---------|-------------|------------|--------------|
| `sentence-transformers` | Pre-trained text embedding models from Hugging Face | Free, local, excellent quality, easy API | OpenAI Embeddings API (paid), `fastembed` |
| `torch` | Deep learning framework (sentence-transformers depends on it) | Required by sentence-transformers | `onnxruntime` (faster CPU inference) |
| `numpy` | Fast array/matrix operations | Required by sentence-transformers | Built-in Python lists (much slower) |

### External services

| Service | What it does | Why chosen | Alternatives |
|---------|-------------|------------|--------------|
| **Ollama** | Runs LLMs locally | Free, easy install, supports many models | OpenAI API (paid), LM Studio, llama.cpp |
| **Llama 3** (via Ollama) | The language model that generates answers | High quality for a free local model | `mistral`, `phi3`, `gemma`, `codellama` |
| **Docker** | Runs PostgreSQL+pgvector in a container | Guarantees pgvector is available; no manual install | Install PostgreSQL natively (harder to get pgvector) |

---

## 10. Testing

### Why tests?

Tests are automated checks that run your code and verify the results are correct. Without tests, every time you change something you have to manually click through the app to make sure nothing broke. Tests do this for you in seconds.

### Unit tests — `tests/chunkText.test.ts`

**Unit tests** test a single function in isolation, with no database or network.

```typescript
// Does the chunker produce only 1 chunk for short text?
it("returns a single chunk when text is shorter than chunkSize", () => {
  const result = chunkText("Hello world", 500);
  expect(result).toHaveLength(1);
  expect(result[0]).toBe("Hello world");
});

// Does it prefer splitting at newlines?
it("prefers splitting on a newline boundary", () => {
  const text = "A".repeat(490) + "\n" + "B".repeat(490);
  const result = chunkText(text, 500);
  expect(result.length).toBe(2);
  expect(result[0]).toBe("A".repeat(490));
});
```

### Integration tests — `tests/api.test.ts`

**Integration tests** test the full system — they call the real API endpoints while the server is running with a real database.

```typescript
it("returns ranked results for a valid query", async () => {
  const response = await fetch("http://localhost:3000/api/search", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ query: "What is RAG?", topK: 3 })
  });
  const data = await response.json();
  expect(data.results.length).toBeGreaterThan(0);
}, 30_000); // 30s timeout because Python embedding takes time to warm up
```

### Running tests

```bash
npm test                # runs all tests once
npm run test:watch      # re-runs on every file save
```

### Test results summary

| Test file | Tests | What is covered |
|-----------|-------|----------------|
| `chunkText.test.ts` | 6 | Text splitting logic |
| `api.test.ts` | 7 | `/api/search`, `/api/ask`, `/api/upload` endpoints |
| **Total** | **13** | **All pass ✓** |

---

## 11. Development Phases & Future Improvements

The app was built iteratively in phases. Here is what was done and what comes next.

---

### ✅ Phase 1 — Core RAG Pipeline (COMPLETED)

**Goal:** Be able to store documents and search them by meaning.

| Component | Status | What was built |
|-----------|--------|---------------|
| Prisma schema + pgvector | ✅ Done | `CodeSnippet` model, migrations, Docker DB |
| Local embedding model | ✅ Done | Python bridge, all-MiniLM-L6-v2, 384-dim vectors |
| Seeding pipeline | ✅ Done | `seedVectors.ts` — chunk, embed, store |
| Similarity search | ✅ Done | `searchSimilar.ts` — cosine distance via pgvector |
| Express API | ✅ Done | `/api/search`, `/api/ask`, `/api/upload` |
| Web UI | ✅ Done | `public/index.html` — ask, search, upload |
| LLM integration | ✅ Done | Ollama/Llama3 with graceful fallback |
| Tests | ✅ Done | 13 unit + integration tests passing |

---

### 🔲 Phase 2 — Robustness & Developer Experience (NEXT)

**Goal:** Make the app more reliable, easier to run, and safer.

| Improvement | Why it matters | How to implement |
|-------------|---------------|-----------------|
| **Deduplication** | Uploading the same file twice creates duplicate chunks, polluting results | Before inserting, hash each chunk and skip if already in DB |
| **Streaming responses** | LLM can take 10-20s to respond; streaming shows text word by word | Use Ollama's `stream: true` option + Server-Sent Events |
| **Environment validation** | App crashes confusingly if `.env` is missing a key | Use `zod` to validate all env vars at startup |
| **Error logging** | Console.log is unreliable in production | Add `pino` or `winston` structured logging |
| **Input sanitisation** | Prevent SQL injection via user-supplied text | Already using parameterised queries (`$1`, `$2`) — extend to validate query length |
| **Rate limiting** | Prevent abuse of the `/api/ask` endpoint | Add `express-rate-limit` middleware |
| **`.gitignore` hardening** | Ensure `.env`, `.venv/`, `node_modules/`, `docs/uploads/` are excluded | Already in `.gitignore` — verify on push |

---

### 🔲 Phase 3 — Advanced AI Features

**Goal:** Move from simple Q&A to multi-step reasoning.

| Improvement | Why it matters | How to implement |
|-------------|---------------|-----------------|
| **LangGraph orchestration** | Allows multi-step agent workflows (search → reflect → search again) | Integrate `@langchain/langgraph` with TypeScript |
| **Reranking** | After vector search, rerank results with a cross-encoder model for higher accuracy | `sentence-transformers` reranking models (e.g. `ms-marco-MiniLM-L6-v2`) |
| **Conversation memory** | Remember previous questions in the same session | Store chat history in memory or a Redis cache |
| **Multiple knowledge bases** | Switch between different document sets | Add a `namespace` or `collection` column to `CodeSnippet` |
| **Hybrid search** | Combine vector search with keyword search (BM25) for best of both | PostgreSQL full-text search + pgvector combined in one query |

---

### 🔲 Phase 4 — Scalability & Production Readiness

**Goal:** Prepare the app to handle real users and real load.

| Improvement | Why it matters | How to implement |
|-------------|---------------|-----------------|
| **Connection pooling** | Each request opens a new DB connection; this doesn't scale | Use `PgBouncer` or Prisma's connection pooling mode |
| **Background job queue** | Embedding large files is slow and blocks the server | Use `BullMQ` + Redis to process uploads asynchronously |
| **Docker Compose** | Currently you need 2 separate `docker run` commands | Write a `docker-compose.yml` for DB + app together |
| **CI/CD pipeline** | Auto-run tests on every git push | GitHub Actions: `npm test` on push to `main` |
| **Health check endpoint** | Know if the app is running before sending users to it | Add `GET /health` that checks DB connection + Python availability |
| **Authentication** | Protect the upload endpoint from public access | Add JWT or session-based auth with `passport.js` |

---

### 🔲 Phase 5 — Portfolio Polish

**Goal:** Make the project shine for recruiters and collaborators.

| Improvement | Why it matters | How to implement |
|-------------|---------------|-----------------|
| **Demo video / GIF** | Recruiters want to see it working without running it | Use `OBS Studio` or `LICEcap` to record the UI |
| **Live hosted demo** | Let anyone try it without setup | Deploy to a free VM (Railway, Render, Fly.io) with a managed PostgreSQL + pgvector |
| **Architecture diagram** | Visualise the system for your README | Draw with `Excalidraw` or `draw.io` |
| **Contribution guide** | Let others collaborate | Add `CONTRIBUTING.md` with setup, branching, and PR guidelines |
| **Changelog** | Track what changed between versions | Add `CHANGELOG.md`, follow semantic versioning |

---

## Quick Reference: Useful Commands

```bash
# Start everything
docker start postgres-pgvector          # Start the database
npm start                               # Start the web server (http://localhost:3000)
ollama serve                            # Start the LLM (in a separate terminal)

# Database
npm run db:migrate                      # Apply pending migrations
npm run db:studio                       # Visual database browser

# Seeding & searching
npm run seed                            # Re-seed knowledge_base.md
npm run search                          # Run a test search from the terminal

# Testing
npm test                                # Run all tests

# Python environment
source .venv/Scripts/activate           # Activate virtual environment (Windows bash)
pip install sentence-transformers torch numpy   # Install Python deps
```

---

*This guide was written alongside the code to document the learning process. Every decision above was made with simplicity, free tools, and local privacy in mind.*
