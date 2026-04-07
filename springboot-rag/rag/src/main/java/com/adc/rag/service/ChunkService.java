package com.adc.rag.service;

import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;

@Service
public class ChunkService {
    public static final int DEFAULT_CHUNK_SIZE = 500; // characters
    /**
     * Splits text into chunks of at most chunkSize characters.
     * Prefers splitting on a newline near the boundary.
     *
     * TypeScript equivalent:
     *   export function chunkText(text: string, chunkSize = CHUNK_SIZE): string[]
     */
    public List<String> chunkText(String text, int chunkSize){
        List<String> chunks = new ArrayList<>();
        int start = 0;

        while(start < text.length()){
            int end = Math.min(start + chunkSize, text.length());

            // Walk back to the last newline to avoid mid-sentence splits
            if (end < text.length()){
                int lastNewLine = text.lastIndexOf('\n', end);
                if (lastNewLine > start){
                    end = lastNewLine;
                }
            }
            String chunk = text.substring(start, end).trim();
            if (!chunk.isEmpty()){
                chunks.add(chunk);
            }
            start = end + 1; // Skip the newline
        }

        return chunks;

    }

    /** Overload using the default chunk size (500 chars). */
    public List<String> chunkText(String text) {
        return chunkText(text, DEFAULT_CHUNK_SIZE);
    }
}
