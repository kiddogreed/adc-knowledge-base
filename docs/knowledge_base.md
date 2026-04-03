# ADC Knowledge Base — Seed Document

This is the primary knowledge source for the Autonomous DevOps Companion (ADC).
It covers LLM concepts, RAG pipelines, vector databases, and the ADC project phases.

---

## What is the ADC?

The Autonomous DevOps Companion (ADC) is a self-learning AI project designed to help
developers build production-grade AI-powered tools. It is structured into five phases,
each building on the last — from raw LLM API calls all the way to LLMOps monitoring.

---

## What is RAG (Retrieval-Augmented Generation)?

RAG stands for Retrieval-Augmented Generation. It is a technique that gives an LLM access
to an external knowledge base at query time, rather than relying solely on what the model
was trained on.

The RAG pipeline works as follows:
1. A document is split into chunks and each chunk is embedded into a vector.
2. Those vectors are stored in a vector database (e.g., PostgreSQL with pgvector).
3. When a user asks a question, the question is also embedded.
4. The database finds the most similar chunks using cosine distance.
5. Those chunks are passed to the LLM as context, and the LLM generates a grounded answer.

RAG prevents hallucination by anchoring the LLM's answer to real, retrieved text.

---

## What are Embeddings?

An embedding is a list of numbers (a vector) that represents the semantic meaning of a
piece of text. Two sentences with similar meaning will have vectors that are close together
in high-dimensional space, even if they use different words.

For example:
- "How do I index a foreign key?" and "What is the best way to speed up FK lookups?"
  will have very similar embeddings.

Common embedding models:
- text-embedding-ada-002 (OpenAI, 1536-dim, paid)
- text-embedding-3-small (OpenAI, 1536-dim, cheaper)
- all-MiniLM-L6-v2 (Hugging Face, 384-dim, completely free and local)

The ADC uses all-MiniLM-L6-v2 to keep costs at zero.

---

## What is pgvector?

pgvector is a PostgreSQL extension that adds support for storing and querying
high-dimensional vectors directly in your database.

Key operators:
- `<=>` — cosine distance (most commonly used for text similarity)
- `<->` — Euclidean distance
- `<#>` — inner product

Index types supported by pgvector:
- IVFFlat — fast approximate nearest-neighbour, good for large pre-existing datasets
- HNSW — higher recall, better for continuously growing datasets (pgvector >= 0.5)

To enable pgvector in PostgreSQL:
```sql
CREATE EXTENSION IF NOT EXISTS vector;
```

---

## ADC Phase 1: The Knowledge Layer

Goal: Build a document "brain" that stores private knowledge and answers questions from it.

Technologies used:
- PostgreSQL with pgvector extension
- Prisma ORM for TypeScript
- sentence-transformers (all-MiniLM-L6-v2) for free local embeddings
- Docker for running pgvector locally
- Express.js for the web interface

Key files:
- seedVectors.ts — reads documents, chunks them, embeds them, stores in DB
- searchSimilar.ts — embeds a query and finds the most similar stored chunks
- server.ts — Express web server with /api/ask, /api/search, and /api/upload endpoints

---

## ADC Phase 2: The Orchestration Layer (LangGraph)

Goal: Build complex multi-step AI workflows that can loop and reason.

LangGraph allows you to define a State object that persists through different nodes in a
graph. Unlike a simple chain, LangGraph lets an agent retry failed steps and loop back.

Core concepts:
- State — a typed object that flows between nodes
- Nodes — individual functions that read and update the state
- Edges — connections between nodes (can be conditional)
- Cycles — the key feature that enables looping/retry logic
- Human-in-the-loop (HITL) — checkpoints where a human approves before proceeding

Example use case: An agent that writes code, runs tests in Docker, and fixes bugs
automatically if the tests fail — looping until all tests pass.

---

## ADC Phase 3: The Connectivity Layer (MCP)

Goal: Standardize how AI talks to tools, databases, and local environments.

MCP (Model Context Protocol) is an open protocol for connecting LLMs to external tools.
It works like a USB port for AI — you build one server and any compatible client can use it.

Key concepts:
- MCP Host — the LLM-powered client (e.g., Claude, VS Code Copilot)
- MCP Server — exposes tools, resources, and prompts the LLM can call
- Transport — how host and server communicate (stdio for local, HTTP/SSE for remote)

Example use case: An MCP server that lets an LLM read your local file system,
query your PostgreSQL database, or interact with your VS Code environment.

---

## What is Cosine Similarity?

Cosine similarity measures how similar two vectors are, regardless of their magnitude.
A cosine similarity of 1.0 means identical direction (very similar meaning).
A cosine similarity of 0.0 means perpendicular (unrelated).
A cosine similarity of -1.0 means opposite meaning.

pgvector's `<=>` operator returns cosine DISTANCE (1 - similarity), so lower is better.
To convert: similarity = 1 - distance

---

## Chunking Strategies

Chunking is how you split a large document into smaller pieces for embedding.
Smaller chunks give more precise search results but lose context.
Larger chunks preserve more context but are harder to match precisely.

Common strategies:
- Fixed-size chunking — split every N characters (simple, fast)
- Sentence-aware chunking — split at sentence boundaries
- Semantic chunking — split when the topic changes (requires embeddings)
- Recursive chunking — try paragraphs first, then sentences, then characters

The ADC uses fixed-size chunking at ~500 characters, splitting at newlines when possible.

---

## Ollama: Free Local LLM

Ollama lets you run large language models entirely on your local machine for free.

Installation: https://ollama.com

Common models:
- llama3 — Meta's LLaMA 3 (8B), great general-purpose model
- mistral — Mistral 7B, fast and capable
- codellama — Code-specialized LLaMA, good for programming questions
- phi3 — Microsoft's Phi-3 mini, very small and fast

Usage:
```bash
ollama pull llama3
ollama run llama3
```

The ADC web server automatically uses Ollama at http://localhost:11434 when available.
If Ollama is not running, the server falls back to search-only mode with no answer generation.

---

## How to Add New Knowledge

To add new knowledge to the ADC knowledge base:
1. Create or upload a .md or .txt file.
2. Use the web UI Upload section to auto-chunk and embed the file.
3. The new content is immediately searchable after upload.

Alternatively, use the CLI:
```bash
npm run seed
```

This will re-seed from docs/knowledge_base.md.
