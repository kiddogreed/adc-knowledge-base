/**
 * chunkText.test.ts
 * ─────────────────────────────────────────────────────────────────────
 * Unit tests for the text chunking logic in seedVectors.ts
 * Run: npm test
 */

import { chunkText } from "../src/seedVectors";

describe("chunkText()", () => {
  it("returns a single chunk when text is shorter than chunkSize", () => {
    const text = "Hello world";
    const result = chunkText(text, 500);
    expect(result).toHaveLength(1);
    expect(result[0]).toBe("Hello world");
  });

  it("splits text into multiple chunks when it exceeds chunkSize", () => {
    const text = "A".repeat(1200);
    const result = chunkText(text, 500);
    expect(result.length).toBeGreaterThan(1);
  });

  it("each chunk does not exceed chunkSize", () => {
    const text = "word ".repeat(400); // 2000 chars
    const result = chunkText(text, 500);
    result.forEach((chunk) => {
      expect(chunk.length).toBeLessThanOrEqual(500);
    });
  });

  it("prefers splitting on a newline boundary", () => {
    // A text with a newline right before the 500-char boundary
    const part1 = "A".repeat(490);
    const part2 = "B".repeat(490);
    const text = `${part1}\n${part2}`;
    const result = chunkText(text, 500);
    expect(result.length).toBe(2);
    expect(result[0]).toBe(part1); // split cleanly at the \n
    expect(result[1]).toBe(part2);
  });

  it("skips empty chunks", () => {
    const text = "\n\n\n";
    const result = chunkText(text, 500);
    expect(result).toHaveLength(0);
  });

  it("trims whitespace from each chunk", () => {
    const text = "  hello  \n  world  ";
    const result = chunkText(text, 500);
    result.forEach((chunk) => {
      expect(chunk).toBe(chunk.trim());
    });
  });
});
