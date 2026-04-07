package com.adc.rag.dto;


/**
 * Represents the JSON body sent to /api/search and /api/ask:
 *   { "query": "What is RAG?", "topK": 3 }
 * <p>
 * Java 16+ "record" is a shorthand class that:
 * - Has final fields (immutable)
 * - Auto-generates constructor, getters, equals, hashCode, toString
 * <p>
 * TypeScript equivalent:
 *   const { query, topK } = req.body as { query: string; topK?: number }
 */
public record QueryRequest(String query, Integer topK) {
    /**
     * Returns topK if provided, otherwise defaults to 3.
     * Same as: const topK = req.body.topK ?? 3
     */
    public int getTopKOrDefault() {
        return topK != null ? topK : 3;
    }
}
