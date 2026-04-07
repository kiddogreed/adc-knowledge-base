package com.adc.rag.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * Reads a file, splits it into chunks, embeds each chunk via Ollama,
 * and stores everything in the pgvector database.
 *<p>
 * TypeScript equivalent: seedFile() in src/seedVectors.ts
 * <p>
 * Key difference: In TypeScript we called Python → got vector → wrote raw SQL.
 * Here: vectorStore.add(documents) does ALL of that in one call.
 * Spring AI calls Ollama's embedding API, gets the vector, and stores it.
 */
@Service
public class SeedService {

    private static final Logger log = LoggerFactory.getLogger(SeedService.class);
    // Spring injects these — we never call "new VectorStore()" ourselves
    private final VectorStore vectorStore;
    private final ChunkService chunkService;

    // Constructor injection (preferred over @Autowired on fields)
    public SeedService(VectorStore vectorStore, ChunkService chunkService) {
        this.vectorStore = vectorStore;
        this.chunkService = chunkService;

    }

    /**
     * Seeds a file into the vector store.
     *
     * @param filePath Path to a .md or .txt file
     * @return Number of chunks stored
     * @throws IOException if the file cannot be read
     */

    public int seedFile(Path filePath) throws IOException {
        String content = Files.readString(filePath);
        List<String> chunks = chunkService.chunkText(content);

        log.info("✂️  Seeding \"{}\" — {} chunks...", filePath.getFileName(), chunks.size());
        // Convert each text chunk into a Spring AI Document.
        // A Document has: content (the text) + metadata (extra info like the source file name)
        List<Document> documents = chunks.stream()
                .map(chunk -> new Document(
                        chunk,
                        Map.of("source", filePath.getFileName().toString())  // metadata
                ))
                .collect(Collectors.toList());

        // This single call:
        //  1. Calls Ollama's nomic-embed-text model for each document
        //  2. Gets back a 768-dim vector
        //  3. Inserts (content, embedding) into the vector_store table
        // Equivalent to the for-loop in TypeScript's seedVectors.ts
        vectorStore.add(documents);

        log.info("✅ Done — {} chunks stored.", documents.size());
        return documents.size();
    }
}
