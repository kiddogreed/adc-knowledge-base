/**
 * api.test.ts
 * ─────────────────────────────────────────────────────────────────────
 * Integration tests for the Express API endpoints.
 * Tests run against the live server — make sure `npm start` is running.
 *
 * Run: npm test
 */

const BASE = "http://localhost:3000";

interface SearchResult  { id: number; content: string; distance: number; }
interface SearchResponse { results: SearchResult[]; }
interface AskResponse    { answer: string; sources: SearchResult[]; llmAvailable: boolean; }

async function post(path: string, body: object) {
  const res = await fetch(`${BASE}${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  return { status: res.status, body: (await res.json()) as SearchResponse & AskResponse & { error?: string } };
}

// Integration tests call real endpoints — the local Python embedding model
// and Ollama need more than Jest's default 5 s timeout.
const SEARCH_TIMEOUT = 30_000; // 30 s (Python embedding warmup)
const ASK_TIMEOUT    = 60_000; // 60 s (embedding + Ollama LLM round-trip)

// ─── /api/search ─────────────────────────────────────────────────────────────

describe("POST /api/search", () => {
  it("returns an array of results for a valid query", async () => {
    const { status, body } = await post("/api/search", {
      query: "What is RAG?",
      topK: 3,
    });
    expect(status).toBe(200);
    expect(body).toHaveProperty("results");
    expect(Array.isArray(body.results)).toBe(true);
    expect(body.results.length).toBeGreaterThan(0);
  }, SEARCH_TIMEOUT);

  it("each result has id, content, and distance", async () => {
    const { body } = await post("/api/search", {
      query: "What is pgvector?",
      topK: 2,
    });
    body.results.forEach((r: { id: number; content: string; distance: number }) => {
      expect(typeof r.id).toBe("number");
      expect(typeof r.content).toBe("string");
      expect(typeof r.distance).toBe("number");
    });
  }, SEARCH_TIMEOUT);

  it("respects the topK limit", async () => {
    const { body } = await post("/api/search", {
      query: "embeddings",
      topK: 2,
    });
    expect(body.results.length).toBeLessThanOrEqual(2);
  }, SEARCH_TIMEOUT);

  it("returns 400 when query is missing", async () => {
    const { status } = await post("/api/search", {});
    expect(status).toBe(400);
  });

  it("returns results with distance between 0 and 2 (cosine range)", async () => {
    const { body } = await post("/api/search", {
      query: "LangGraph state machine",
      topK: 3,
    });
    body.results.forEach((r: { distance: number }) => {
      expect(r.distance).toBeGreaterThanOrEqual(0);
      expect(r.distance).toBeLessThanOrEqual(2);
    });
  }, SEARCH_TIMEOUT);
});

// ─── /api/ask ─────────────────────────────────────────────────────────────────

describe("POST /api/ask", () => {
  it("returns answer, sources, and llmAvailable flag", async () => {
    const { status, body } = await post("/api/ask", {
      query: "What is an embedding?",
      topK: 2,
    });
    expect(status).toBe(200);
    expect(body).toHaveProperty("answer");
    expect(body).toHaveProperty("sources");
    expect(body).toHaveProperty("llmAvailable");
    expect(typeof body.answer).toBe("string");
    expect(body.answer.length).toBeGreaterThan(0);
  }, ASK_TIMEOUT);

  it("returns 400 when query is missing", async () => {
    const { status } = await post("/api/ask", {});
    expect(status).toBe(400);
  });
});
