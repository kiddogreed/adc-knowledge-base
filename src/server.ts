/**
 * server.ts
 * ─────────────────────────────────────────────────────────────────────
 * ADC Phase 1 — Web interface for the knowledge base.
 *
 * Endpoints:
 *   GET  /           → serves the web UI (public/index.html)
 *   POST /api/search → raw cosine similarity search
 *   POST /api/ask    → search + Ollama LLM answer (falls back to search-only)
 *   POST /api/upload → upload a .md/.txt file, auto-chunk and embed it
 *
 * Run:
 *   npm start
 *   (or: npx ts-node -r dotenv/config src/server.ts)
 */

import express, { Request, Response } from "express";
import multer from "multer";
import path from "path";
import fs from "fs";
import { searchSimilar } from "./searchSimilar";
import { seedFile } from "./seedVectors";

const app = express();
const PORT = parseInt(process.env.PORT ?? "3000", 10);
const OLLAMA_MODEL = process.env.OLLAMA_MODEL ?? "llama3";

// ─── Static files & JSON body ────────────────────────────────────────────────

app.use(express.static(path.join(__dirname, "../public")));
app.use(express.json());

// ─── Multer: file uploads → docs/uploads/ ────────────────────────────────────

const UPLOADS_DIR = path.join(__dirname, "../docs/uploads");
if (!fs.existsSync(UPLOADS_DIR)) fs.mkdirSync(UPLOADS_DIR, { recursive: true });

const storage = multer.diskStorage({
  destination: UPLOADS_DIR,
  filename: (_req, file, cb) => cb(null, `${Date.now()}-${file.originalname}`),
});

const upload = multer({
  storage,
  fileFilter: (_req, file, cb) => {
    const allowed = [".md", ".txt"];
    const ext = path.extname(file.originalname).toLowerCase();
    if (allowed.includes(ext)) {
      cb(null, true);
    } else {
      cb(new Error("Only .md and .txt files are allowed"));
    }
  },
  limits: { fileSize: 5 * 1024 * 1024 }, // 5 MB cap
});

// ─── POST /api/search — raw similarity search ────────────────────────────────

app.post("/api/search", async (req: Request, res: Response) => {
  const { query, topK = 3 } = req.body as { query: string; topK?: number };
  if (!query) { res.status(400).json({ error: "query is required" }); return; }

  try {
    const results = await searchSimilar(query, Number(topK));
    res.json({ results });
  } catch (err) {
    res.status(500).json({ error: String(err) });
  }
});

// ─── POST /api/ask — search + Ollama LLM answer ──────────────────────────────

app.post("/api/ask", async (req: Request, res: Response) => {
  const { query, topK = 3 } = req.body as { query: string; topK?: number };
  if (!query) { res.status(400).json({ error: "query is required" }); return; }

  try {
    const sources = await searchSimilar(query, Number(topK));
    const context = sources.map((r, i) => `[${i + 1}] ${r.content}`).join("\n\n");

    let answer =
      "Ollama is not running — showing search results only.\n" +
      "To enable AI answers: install Ollama from https://ollama.com then run:\n  ollama pull llama3";
    let llmAvailable = false;

    try {
      const ollamaRes = await fetch("http://localhost:11434/api/generate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          model: OLLAMA_MODEL,
          prompt:
            `You are a helpful assistant. Answer the question using ONLY the provided context. Be concise.\n\n` +
            `Context:\n${context}\n\n` +
            `Question: ${query}\n\nAnswer:`,
          stream: false,
        }),
        signal: AbortSignal.timeout(30_000),
      });

      if (ollamaRes.ok) {
        const data = (await ollamaRes.json()) as { response: string };
        answer = data.response.trim();
        llmAvailable = true;
      }
    } catch {
      // Ollama not running — graceful fallback to search-only
    }

    res.json({ answer, sources, llmAvailable });
  } catch (err) {
    res.status(500).json({ error: String(err) });
  }
});

// ─── POST /api/upload — upload + auto-seed a file ────────────────────────────

app.post(
  "/api/upload",
  upload.single("file"),
  async (req: Request, res: Response) => {
    if (!req.file) { res.status(400).json({ error: "No file uploaded" }); return; }

    try {
      const count = await seedFile(req.file.path);
      res.json({
        message: `Seeded ${count} chunks from "${req.file.originalname}"`,
        chunks: count,
        filename: req.file.originalname,
      });
    } catch (err) {
      res.status(500).json({ error: String(err) });
    }
  }
);

// ─── Start ───────────────────────────────────────────────────────────────────

app.listen(PORT, () => {
  console.log(`\n🚀 ADC Web UI  →  http://localhost:${PORT}`);
  console.log(`   POST /api/search  — similarity search`);
  console.log(`   POST /api/ask     — search + Ollama LLM`);
  console.log(`   POST /api/upload  — upload & seed a doc\n`);
});
