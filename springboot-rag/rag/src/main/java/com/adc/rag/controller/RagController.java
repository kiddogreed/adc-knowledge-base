package com.adc.rag.controller;


import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

import org.slf4j.Logger;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import com.adc.rag.dto.QueryRequest;
import com.adc.rag.service.SeedService;

/**
 * REST API controller — the same three endpoints as src/server.ts:
 *   POST /api/search   → raw similarity search
 *   POST /api/ask      → search + Ollama LLM answer
 *   POST /api/upload   → upload .md/.txt file and embed it
 *
 * @RestController = @Controller + @ResponseBody
 *   Tells Spring: this class handles HTTP requests, and return values
 *   should be serialized as JSON automatically.
 *
 * @RequestMapping("/api") — all routes are prefixed with /api
 */

@RestController
@RequestMapping("/api")
public class RagController {

    private static final Logger log = org.slf4j.LoggerFactory.getLogger(RagController.class);


    private final VectorStore vectorStore;
        private final ChatClient chatClient;
    private final SeedService seedService;
    /**
     * Spring injects these via constructor injection.
     * ChatClient.Builder is provided by spring-ai-ollama-spring-boot-starter.
     */

        public RagController(VectorStore vectorStore, ChatClient.Builder chatClientBuilder, SeedService seedService) {
                this.vectorStore = vectorStore;
                this.chatClient = chatClientBuilder.build();
                this.seedService = seedService;
        }
    // ─── POST /api/search ─────────────────────────────────────────────────────

    /**
     * Returns the top-K most similar text chunks for a given query.
     *
     * TypeScript equivalent:
     *   app.post("/api/search", async (req, res) => { ... searchSimilar(query, topK) ... })
     *
     * @RequestBody — deserializes the JSON request body into QueryRequest
     */
    @PostMapping("/search")
    public ResponseEntity<?> search(@RequestBody QueryRequest req) {
        if (req.query() == null || req.query().isBlank()) {
            return ResponseEntity.badRequest().body(Map.of("error", "query is required"));
        }

        // SearchRequest is Spring AI's query builder — replaces the raw SQL in searchSimilar.ts
        List<Document> docs = vectorStore.similaritySearch(
                SearchRequest.builder()
                        .query(req.query())
                        .topK(req.getTopKOrDefault())
                        .build()
        );

        // Map each Document to a simple Map for JSON output
        // score: 0.0 = no match, 1.0 = perfect match (opposite of distance: lower=better)
        List<Map<String, Object>> results = docs.stream()
                .map(d -> Map.of(
                        "content", (Object) d.getText(),
                        "score",   d.getScore() != null ? d.getScore() : 0.0,
                        "source",  d.getMetadata().getOrDefault("source", "unknown")
                ))
                .collect(Collectors.toList());

        return ResponseEntity.ok(Map.of("results", results));
    }

    // ─── POST /api/ask ────────────────────────────────────────────────────────

    /**
     * Searches the knowledge base, then asks Ollama to generate an answer
     * using only the retrieved context.
     *
     * TypeScript equivalent:
     *   app.post("/api/ask", async (req, res) => { ... searchSimilar + fetch Ollama ... })
     */
    @PostMapping("/ask")
    public ResponseEntity<?> ask(@RequestBody QueryRequest req) {
        if (req.query() == null || req.query().isBlank()) {
            return ResponseEntity.badRequest().body(Map.of("error", "query is required"));
        }

        // Step 1: Retrieve relevant chunks
        List<Document> sources = vectorStore.similaritySearch(
                SearchRequest.builder()
                        .query(req.query())
                        .topK(req.getTopKOrDefault())
                        .build()
        );

        // Step 2: Build context string from top chunks
        String context = sources.stream()
                .map(Document::getText)
                .collect(Collectors.joining("\n\n"));

        // Step 3: Ask Ollama for an answer using only this context
        String answer;
        boolean llmAvailable;

        try {
            answer = chatClient.prompt()
                    .user(u -> u.text(
                            "You are a helpful assistant. Answer the question using ONLY the provided context. Be concise.\n\n" +
                                    "Context:\n" + context + "\n\n" +
                                    "Question: " + req.query() + "\n\nAnswer:"
                    ))
                    .call()
                    .content();
            llmAvailable = true;
        } catch (Exception e) {
            // Graceful fallback — if Ollama is down, return search results only
            log.warn("Ollama unavailable: {}", e.getMessage());
            answer = "Ollama is not running — showing search results only. " +
                    "To enable AI answers: run `ollama serve` then `ollama pull llama3`";
            llmAvailable = false;
        }

        // Build sources response (matches the format expected by index.html)
        List<Map<String, Object>> sourceMaps = sources.stream()
                .map(d -> Map.of(
                        "content",  (Object) d.getText(),
                        "score",    d.getScore() != null ? d.getScore() : 0.0,
                        "source",   d.getMetadata().getOrDefault("source", "unknown")
                ))
                .collect(Collectors.toList());

        return ResponseEntity.ok(Map.of(
                "answer",       answer,
                "sources",      sourceMaps,
                "llmAvailable", llmAvailable
        ));
    }

    // ─── POST /api/upload ─────────────────────────────────────────────────────

    /**
     * Accepts a .md or .txt file upload, saves it, chunks it, and embeds it.
     *
     * TypeScript equivalent:
     *   app.post("/api/upload", upload.single("file"), async (req, res) => { ... seedFile ... })
     *
     * MultipartFile — Spring Boot's built-in equivalent of multer.
     * No dependency needed; it's included in spring-boot-starter-web.
     */
    @PostMapping("/upload")
    public ResponseEntity<?> upload(@RequestParam("file") MultipartFile file) throws IOException {
        // Validate file name exists
        String originalName = file.getOriginalFilename();
        if (originalName == null || originalName.isBlank()) {
            return ResponseEntity.badRequest().body(Map.of("error", "No file provided"));
        }

        // Validate file extension — only .md and .txt allowed
        String ext = originalName.contains(".")
                ? originalName.substring(originalName.lastIndexOf('.')).toLowerCase()
                : "";
        if (!ext.equals(".md") && !ext.equals(".txt")) {
            return ResponseEntity.badRequest().body(Map.of("error", "Only .md and .txt files are allowed"));
        }

        // Save the uploaded file to docs/uploads/
        Path uploadDir = Paths.get("docs/uploads");
        Files.createDirectories(uploadDir);
        Path savedPath = uploadDir.resolve(System.currentTimeMillis() + "-" + originalName);
        Files.write(savedPath, file.getBytes());

        log.info("📁 File saved: {}", savedPath);

        // Chunk, embed, and store the file
        int count = seedService.seedFile(savedPath);

        return ResponseEntity.ok(Map.of(
                "message", "Seeded " + count + " chunks from " + originalName
        ));
    }


}
