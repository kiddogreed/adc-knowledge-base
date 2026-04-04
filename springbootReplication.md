# ADC Knowledge Base — Spring Boot Replication Guide

> **Who this is for:** You already built the TypeScript/Node.js version.
> This guide walks you through rebuilding the exact same app in Java + Spring Boot — step by step, from zero, by hand.

---

## Before You Start — Where to Put This Project?

You have two options:

| Option | Path | Pros | Recommendation |
|--------|------|------|----------------|
| **Subfolder** | `c:\projects\2026\adc\springboot-rag\` | Side-by-side comparison, one folder | ✅ Start here while learning |
| **New repo** | `c:\projects\2026\adc-springboot\` | Clean, production-style | Do this after you understand it |

**This guide uses the subfolder approach.** When you're done and ready to push to GitHub as its own repo, there is a section at the end showing how to extract it.

---

## Table of Contents

1. [What Changes vs What Stays the Same](#1-what-changes-vs-what-stays-the-same)
2. [Tools Checklist](#2-tools-checklist)
3. [Validate Your Tools](#3-validate-your-tools)
4. [Create the Spring Boot Project](#4-create-the-spring-boot-project)
5. [Project Structure You Will Build](#5-project-structure-you-will-build)
6. [pom.xml — All Dependencies Explained](#6-pomxml--all-dependencies-explained)
7. [application.yml — Configuration File](#7-applicationyml--configuration-file)
8. [Pull the Ollama Embedding Model](#8-pull-the-ollama-embedding-model)
9. [Code — File by File](#9-code--file-by-file)
10. [Copy the Frontend](#10-copy-the-frontend)
11. [Run the App](#11-run-the-app)
12. [Test the App](#12-test-the-app)
13. [Validate Everything](#13-validate-everything)
14. [Comparison: TypeScript vs Spring Boot](#14-comparison-typescript-vs-spring-boot)
15. [Extract to its Own Git Repo (Optional)](#15-extract-to-its-own-git-repo-optional)
16. [Common Errors and Fixes](#16-common-errors-and-fixes)

---

## 1. What Changes vs What Stays the Same

### Stays exactly the same
- PostgreSQL database in Docker (same Docker command, same port, same data)
- pgvector extension
- Ollama + Llama3 for AI answers
- The web UI (`index.html`) — same file, copied over
- The concept: chunk → embed → store → search → answer

### What changes
| TypeScript Version | Spring Boot Version |
|---|---|
| `package.json` for deps | `pom.xml` (Maven) for deps |
| `ts-node` to run TypeScript | `mvn spring-boot:run` to run Java |
| Prisma ORM | Spring AI's `VectorStore` (handles everything) |
| Python subprocess for embedding | **Ollama itself** handles embedding (no Python needed!) |
| Manual raw SQL for search | Spring AI's `similaritySearch()` method |
| `dotenv` for config | `application.yml` for config |
| Jest for tests | JUnit 5 + MockMvc for tests |
| `multer` for file uploads | Spring Boot's built-in `MultipartFile` |

> **Big improvement:** The Spring Boot version does **not need Python at all.** Instead of calling a Python script to embed text, we use Ollama's embedding API directly. Ollama can serve an embedding model (`nomic-embed-text`) alongside the chat model (`llama3`). Spring AI calls both for you automatically.

---

## 2. Tools Checklist

Install everything in this list before writing any code.

### A. Java Development Kit (JDK 21)

Java 21 is the current Long-Term Support (LTS) version. Spring Boot 3.x requires Java 17 minimum; 21 is recommended.

**Download:** https://adoptium.net (Choose: Temurin 21 — Windows x64 installer)

```
What to install: Eclipse Temurin JDK 21 (LTS)
During install: Check ✅ "Add to PATH" and ✅ "Set JAVA_HOME"
```

### B. Maven 3.9+

Maven is Java's build and dependency tool — like `npm` but for Java.

**Download:** https://maven.apache.org/download.cgi  
(Choose: `apache-maven-3.9.x-bin.zip`)

**Windows setup (manual):**  
1. Unzip to `C:\Program Files\Apache\maven`  
2. Add `C:\Program Files\Apache\maven\bin` to your Windows PATH  
   - Search "environment variables" → Edit system environment variables → Path → New

> **Alternative:** If you use IntelliJ IDEA, it bundles Maven. You can skip manual Maven install.

### C. IDE (Pick one)

| IDE | Best for | Download |
|-----|----------|----------|
| **IntelliJ IDEA Community** | Java/Spring Boot — best Java IDE | https://www.jetbrains.com/idea/download |
| **VS Code + Extension Pack for Java** | If you prefer VS Code | Install from VS Code Extensions: "Extension Pack for Java" |

This guide shows VS Code commands but IntelliJ works identically — it has a built-in Spring Initializr wizard.

### D. Already have (from the TypeScript project)
- ✅ Docker Desktop
- ✅ Ollama
- ✅ Git
- ✅ PostgreSQL container (`postgres-pgvector`) — **use the same container**

---

## 3. Validate Your Tools

Open a **new terminal** and run each command. You should see version numbers, not errors.

```bash
# Check Java
java -version
# Expected: openjdk version "21.x.x" ...

# Check compiler
javac -version
# Expected: javac 21.x.x

# Check Maven
mvn -version
# Expected: Apache Maven 3.9.x ...

# Check Ollama
ollama --version
# Expected: ollama version 0.x.x

# Check Docker
docker ps
# Expected: table of containers (postgres-pgvector should be listed if it's running)
```

If any command says "command not found" — that tool is not on your PATH. Fix it before continuing.

### Start Docker Desktop (if not already running)

Docker Desktop must be running **before** any `docker` command will work. On Windows it does NOT start automatically unless you enabled that option during install.

```powershell
# Check if Docker is reachable:
docker ps
# If you get: "error during connect: ... pipe/dockerDesktopLinuxEngine"
#   → Docker Desktop is not running. Open it from Start menu and wait for
#     the whale icon in the system tray to go steady (not animating).
# If you see a table (even empty) → Docker is running.
```

### Start the database (check before starting)

```bash
# Is the container already running?
docker ps --format "{{.Names}}" | grep postgres-pgvector
# Output: postgres-pgvector  → already up, nothing to do
# No output → continue below

# Is the container stopped (exists but not running)?
docker ps -a --format "{{.Names}}" | grep postgres-pgvector
# Output: postgres-pgvector  → restart it:
docker start postgres-pgvector

# No output at all → container was never created. Create it:
docker run -d --name postgres-pgvector \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=Russelle0 \
  -e POSTGRES_DB=adc_db \
  -p 5433:5432 \
  pgvector/pgvector:pg17
```

Confirm it's running:
```bash
docker ps
# Should show: postgres-pgvector   Up ...
```

---

## 4. Create the Spring Boot Project

### Option A: Using the web browser (easiest)

1. Go to **https://start.spring.io**
2. Fill in the form:
   ```
   Project:      Maven
   Language:     Java
   Spring Boot:  3.3.x  (pick the latest non-SNAPSHOT)
   
   Group:        com.adc
   Artifact:     rag
   Name:         rag
   Description:  ADC Knowledge Base - Spring Boot RAG
   Package name: com.adc.rag
   Packaging:    Jar
   Java:         21
   ```
3. Click **ADD DEPENDENCIES** and search for and add:
   - `Spring Web`
   - `Spring Data JPA`
   - `PostgreSQL Driver`
   - `Spring AI Ollama`
   - `Spring AI PGVector Store`
4. Click **GENERATE** — it downloads a `.zip` file
5. Extract the zip into `c:\projects\2026\adc\springboot-rag\`

### Option B: Using VS Code command palette

1. Press `Ctrl+Shift+P` → type `Spring Initializr: Create a Maven Project`
2. Follow the prompts using the same values above
3. Save to `c:\projects\2026\adc\springboot-rag\`

### Open the project

In VS Code:
```bash
code c:\projects\2026\adc\springboot-rag
```

Or in IntelliJ: **File → Open** → select the `springboot-rag` folder.

---

## 5. Project Structure You Will Build

```
springboot-rag/
├── src/
│   ├── main/
│   │   ├── java/com/adc/rag/
│   │   │   ├── RagApplication.java          ← App entry point (auto-generated)
│   │   │   ├── controller/
│   │   │   │   └── RagController.java       ← REST API endpoints
│   │   │   ├── dto/
│   │   │   │   └── QueryRequest.java        ← Request body structure
│   │   │   └── service/
│   │   │       ├── ChunkService.java        ← Text splitting logic
│   │   │       └── SeedService.java         ← Read → chunk → embed → store
│   │   └── resources/
│   │       ├── application.yml              ← All configuration
│   │       └── static/
│   │           └── index.html               ← Web UI (copied from TypeScript project)
│   └── test/
│       └── java/com/adc/rag/
│           ├── service/
│           │   └── ChunkServiceTest.java    ← Unit tests for chunking
│           └── controller/
│               └── RagControllerTest.java   ← Integration tests for API
├── pom.xml                                  ← Dependencies (like package.json)
└── README.md
```

> **Notice what's NOT here** compared to the TypeScript version:
> - No `prisma/` folder — Spring AI's VectorStore handles the DB table automatically
> - No `py_embed.py` — Ollama handles embedding directly
> - No `localEmbed.ts` — Spring AI calls Ollama for us
> - No `.env` file — `application.yml` replaces it

---

## 6. pom.xml — All Dependencies Explained

Replace the entire contents of `pom.xml` with this:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
         https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>

    <!-- ── Parent: inherits Spring Boot defaults (versions, plugins) ── -->
    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>3.3.5</version>
        <relativePath/>
    </parent>

    <!-- ── Project identity ──────────────────────────────────────── -->
    <groupId>com.adc</groupId>
    <artifactId>rag</artifactId>
    <version>0.1.0</version>
    <name>ADC Knowledge Base RAG</name>
    <description>Local RAG pipeline using Spring AI + pgvector + Ollama</description>

    <!-- ── Java version ──────────────────────────────────────────── -->
    <properties>
        <java.version>21</java.version>
        <spring-ai.version>1.0.0</spring-ai.version>
    </properties>

    <!-- ── Spring AI Bill of Materials (keeps AI lib versions in sync) -->
    <dependencyManagement>
        <dependencies>
            <dependency>
                <groupId>org.springframework.ai</groupId>
                <artifactId>spring-ai-bom</artifactId>
                <version>${spring-ai.version}</version>
                <type>pom</type>
                <scope>import</scope>
            </dependency>
        </dependencies>
    </dependencyManagement>

    <!-- ── Runtime Dependencies ──────────────────────────────────── -->
    <dependencies>

        <!-- Spring Web: adds Express-like routing, @RestController, HTTP server -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-web</artifactId>
        </dependency>

        <!-- Spring Data JPA: connects to the database using Java objects -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-jpa</artifactId>
        </dependency>

        <!-- PostgreSQL JDBC driver: lets Java talk to our Postgres database -->
        <dependency>
            <groupId>org.postgresql</groupId>
            <artifactId>postgresql</artifactId>
            <scope>runtime</scope>
        </dependency>

        <!-- Spring AI + Ollama: replaces localEmbed.ts + py_embed.py + Ollama fetch -->
        <!-- Handles: embedding model calls AND chat model calls via Ollama -->
        <dependency>
            <groupId>org.springframework.ai</groupId>
            <artifactId>spring-ai-ollama-spring-boot-starter</artifactId>
        </dependency>

        <!-- Spring AI + pgvector: replaces all raw SQL in searchSimilar.ts -->
        <!-- Auto-creates the vector_store table, handles cosine search -->
        <dependency>
            <groupId>org.springframework.ai</groupId>
            <artifactId>spring-ai-pgvector-store-spring-boot-starter</artifactId>
        </dependency>

        <!-- ── Dev / Test dependencies ───────────────────────────── -->

        <!-- JUnit 5 + MockMvc + AssertJ: replaces Jest -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-test</artifactId>
            <scope>test</scope>
        </dependency>

    </dependencies>

    <!-- ── Build plugin: packages the app as a runnable JAR ──────── -->
    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
            </plugin>
        </plugins>
    </build>

</project>
```

### Dependency explanation table

| Dependency | TypeScript equivalent | What it does |
|---|---|---|
| `spring-boot-starter-web` | `express` | HTTP server, routing, JSON, file upload |
| `spring-boot-starter-data-jpa` | `@prisma/client` | Database access using Java objects |
| `postgresql` | `pg` (Prisma uses this internally) | JDBC driver to connect to PostgreSQL |
| `spring-ai-ollama-spring-boot-starter` | `localEmbed.ts` + `py_embed.py` | Embedding + chat via Ollama, zero Python needed |
| `spring-ai-pgvector-store-spring-boot-starter` | `searchSimilar.ts` raw SQL | Creates the vector table, handles cosine search |
| `spring-boot-starter-test` | `jest`, `ts-jest`, `@types/jest` | Testing framework (JUnit 5 + MockMvc) |

> **What is a BOM?** A Bill of Materials (`spring-ai-bom`) is a special dependency that locks all Spring AI sub-libraries to compatible versions. Without it, different Spring AI libraries might be on different versions and conflict. The BOM ensures they all match.

### After editing pom.xml, download the dependencies:

```bash
cd c:\projects\2026\adc\springboot-rag
mvn dependency:resolve
```

This downloads all declared libraries. First run takes a few minutes (same as `npm install`).

---

## 7. application.yml — Configuration File

Delete `src/main/resources/application.properties` and create `src/main/resources/application.yml` instead. YAML is easier to read than properties files.

```yaml
# ─── Server ──────────────────────────────────────────────────────────────────
server:
  port: 3001                    # Use 3001 so it doesn't conflict with the TypeScript app on 3000

# ─── Database ────────────────────────────────────────────────────────────────
spring:
  datasource:
    url: jdbc:postgresql://localhost:5433/adc_db   # Same Docker container as TypeScript version
    username: postgres
    password: ${DB_PASSWORD:Russelle0}             # Reads from env var DB_PASSWORD, falls back to value

  jpa:
    hibernate:
      ddl-auto: validate        # Don't auto-create tables; Spring AI will do that itself
    show-sql: false             # Set to true if you want to see SQL queries in the console

  # ── File upload size limit (same as multer 5MB limit) ──────────────────────
  servlet:
    multipart:
      max-file-size: 5MB
      max-request-size: 5MB

# ─── Spring AI: Ollama connection ────────────────────────────────────────────
spring:
  ai:
    ollama:
      base-url: http://localhost:11434      # Ollama's default local address

      # Embedding model — generates vector numbers from text
      # nomic-embed-text outputs 768-dimensional vectors (vs 384 from Python model)
      embedding:
        model: nomic-embed-text

      # Chat model — generates answers from context
      chat:
        model: llama3
        options:
          temperature: 0.3                  # Lower = more factual, less creative

    # ── pgvector store auto-configuration ──────────────────────────────────
    vectorstore:
      pgvector:
        initialize-schema: true   # Spring AI creates the vector_store table automatically
        dimensions: 768           # Must match the embedding model's output dimension
        distance-type: COSINE_DISTANCE
        index-type: HNSW          # Fast approximate search index (better than IVFFlat for smaller data)
```

> **Why port 3001?** The TypeScript app runs on 3000. Using 3001 lets you run both side by side for comparison.

> **YAML indentation matters!** YAML uses spaces (not tabs) for structure. A misplaced space will break the config. The `spring.ai.*` block needs proper nesting.

> **IMPORTANT: The `spring:` key appears twice above (for readability in this guide).** In your actual file, merge them under a single `spring:` key. See the final merged version below:

```yaml
# ─── FINAL application.yml (copy this exact version) ────────────────────────

server:
  port: 3001

spring:
  datasource:
    url: jdbc:postgresql://localhost:5433/adc_db
    username: postgres
    password: ${DB_PASSWORD:Russelle0}

  jpa:
    hibernate:
      ddl-auto: validate
    show-sql: false

  servlet:
    multipart:
      max-file-size: 5MB
      max-request-size: 5MB

  ai:
    ollama:
      base-url: http://localhost:11434
      embedding:
        model: nomic-embed-text
      chat:
        model: llama3
        options:
          temperature: 0.3
    vectorstore:
      pgvector:
        initialize-schema: true
        dimensions: 768
        distance-type: COSINE_DISTANCE
        index-type: HNSW
```

---

## 8. Pull the Ollama Embedding Model

The TypeScript version uses Python + `all-MiniLM-L6-v2` (384-dim).  
The Spring Boot version uses Ollama + `nomic-embed-text` (768-dim). **No Python needed.**

### ⚠️ Windows: Ollama runs as a system tray app — do NOT run `ollama serve` manually

On Windows, the Ollama installer sets up a **tray application** that automatically starts the Ollama server (`ollama.exe` on port 11434) when Windows boots. It also restarts the server if you kill it.

**If you run `ollama serve` manually while the tray app is already running it, you will get:**
```
Error: listen tcp 127.0.0.1:11434: bind: Only one usage of each socket address...
```

**Always check first before running `ollama serve`:**
```powershell
# Check if Ollama is already running on port 11434
netstat -ano | findstr :11434
# If you see a LISTENING entry — Ollama is already running. Do nothing.
# If no output — Ollama is not running. Start it via the tray icon or run: ollama serve
```

Or check the system tray (bottom-right of taskbar) for the Ollama llama icon.

### Pull the embedding model

```bash
ollama pull nomic-embed-text
```

> This is ~274 MB. While it downloads, continue to the next section.

Verify it downloaded:
```bash
ollama list
# You should see both:
# llama3              ...
# nomic-embed-text    ...
```

> **Ollama is already running** if you installed it on Windows — you do not need a separate terminal for it.

---

## 9. Code — File by File

Create each file below. The path shown is relative to `springboot-rag/src/main/java/com/adc/rag/`.

---

### File 1: `RagApplication.java`

This is the entry point. Spring Initializr generates it — **you do not need to change it.**

```
Path: src/main/java/com/adc/rag/RagApplication.java
```

```java
package com.adc.rag;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * Main entry point — equivalent to:
 *   npx ts-node -r dotenv/config src/server.ts
 *
 * @SpringBootApplication wires up:
 *   - Component scanning (finds all @Service, @RestController, etc.)
 *   - Auto-configuration (reads application.yml, sets up DB, Spring AI, etc.)
 *   - Spring MVC (starts the embedded Tomcat HTTP server)
 */
@SpringBootApplication
public class RagApplication {
    public static void main(String[] args) {
        SpringApplication.run(RagApplication.class, args);
    }
}
```

**Plain English:** This is like `npm start`. It boots everything up. The `@SpringBootApplication` annotation tells Spring to scan all classes in the same package and sub-packages, and automatically configure everything based on what dependencies are present.

---

### File 2: `dto/QueryRequest.java`

A **DTO (Data Transfer Object)** is a simple class that represents the shape of an incoming HTTP request body.

In TypeScript: `const { query, topK } = req.body`  
In Java: We need an explicit class to define this structure.

```
Path: src/main/java/com/adc/rag/dto/QueryRequest.java
```

```java
package com.adc.rag.dto;

/**
 * Represents the JSON body sent to /api/search and /api/ask:
 *   { "query": "What is RAG?", "topK": 3 }
 *
 * Java 16+ "record" is a shorthand class that:
 * - Has final fields (immutable)
 * - Auto-generates constructor, getters, equals, hashCode, toString
 *
 * TypeScript equivalent:
 *   const { query, topK } = req.body as { query: string; topK?: number }
 */
public record QueryRequest(String query, Integer topK) {

    /**
     * Returns topK if provided, otherwise defaults to 3.
     * Same as: const topK = req.body.topK ?? 3
     */
    public int topKOrDefault() {
        return topK != null ? topK : 3;
    }
}
```

---

### File 3: `service/ChunkService.java`

This is a direct translation of the `chunkText()` function from `seedVectors.ts`.

```
Path: src/main/java/com/adc/rag/service/ChunkService.java
```

```java
package com.adc.rag.service;

import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;

/**
 * Splits large text into smaller chunks (~500 chars) for embedding.
 *
 * TypeScript equivalent: chunkText() in src/seedVectors.ts
 *
 * @Service — tells Spring this is a service class.
 * Spring will create one instance of this class and inject it wherever needed.
 * You never call "new ChunkService()" yourself — Spring does that for you.
 */
@Service
public class ChunkService {

    private static final int DEFAULT_CHUNK_SIZE = 500;

    /**
     * Splits text into chunks of at most chunkSize characters.
     * Prefers splitting on a newline near the boundary.
     *
     * TypeScript equivalent:
     *   export function chunkText(text: string, chunkSize = CHUNK_SIZE): string[]
     */
    public List<String> chunkText(String text, int chunkSize) {
        List<String> chunks = new ArrayList<>();
        int start = 0;

        while (start < text.length()) {
            int end = Math.min(start + chunkSize, text.length());

            // Walk back to the last newline to avoid mid-sentence splits
            if (end < text.length()) {
                int lastNewline = text.lastIndexOf('\n', end);
                if (lastNewline > start) {
                    end = lastNewline;
                }
            }

            String chunk = text.substring(start, end).trim();
            if (!chunk.isEmpty()) {
                chunks.add(chunk);
            }

            start = end + 1;
        }

        return chunks;
    }

    /** Overload using the default chunk size (500 chars). */
    public List<String> chunkText(String text) {
        return chunkText(text, DEFAULT_CHUNK_SIZE);
    }
}
```

---

### File 4: `service/SeedService.java`

Reads a file, chunks it, and stores chunks in the vector database.  
Spring AI's `VectorStore.add()` handles embedding + storage automatically.

```
Path: src/main/java/com/adc/rag/service/SeedService.java
```

```java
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
 *
 * TypeScript equivalent: seedFile() in src/seedVectors.ts
 *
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
```

---

### File 5: `controller/RagController.java`

The REST API controller — same three endpoints as `server.ts`.

```
Path: src/main/java/com/adc/rag/controller/RagController.java
```

```java
package com.adc.rag.controller;

import com.adc.rag.dto.QueryRequest;
import com.adc.rag.service.SeedService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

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

    private static final Logger log = LoggerFactory.getLogger(RagController.class);

    private final VectorStore vectorStore;
    private final ChatClient chatClient;
    private final SeedService seedService;

    /**
     * Spring injects these via constructor injection.
     * ChatClient.Builder is provided by spring-ai-ollama-spring-boot-starter.
     */
    public RagController(VectorStore vectorStore,
                         ChatClient.Builder chatClientBuilder,
                         SeedService seedService) {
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
                .topK(req.topKOrDefault())
                .build()
        );

        // Map each Document to a simple Map for JSON output
        // score: 0.0 = no match, 1.0 = perfect match (opposite of distance: lower=better)
        List<Map<String, Object>> results = docs.stream()
            .map(d -> Map.of(
                "content", (Object) d.getContent(),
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
                .topK(req.topKOrDefault())
                .build()
        );

        // Step 2: Build context string from top chunks
        String context = sources.stream()
            .map(Document::getContent)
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
                "content",  (Object) d.getContent(),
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
```

---

### File 6: `SeedRunner.java` — Seed from command line (optional but useful)

This provides a way to seed `knowledge_base.md` on startup, equivalent to `npm run seed`.

```
Path: src/main/java/com/adc/rag/SeedRunner.java
```

```java
package com.adc.rag;

import com.adc.rag.service.SeedService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.nio.file.Path;
import java.nio.file.Paths;

/**
 * Runs automatically when the app starts with the "seed" profile.
 *
 * TypeScript equivalent:
 *   if (require.main === module) { main()... }  in seedVectors.ts
 *
 * To seed from terminal:
 *   mvn spring-boot:run -Dspring-boot.run.profiles=seed
 *
 * The @Profile("seed") means this only runs when you explicitly activate
 * the "seed" profile. Normal startup (mvn spring-boot:run) skips it.
 */
@Component
@Profile("seed")
public class SeedRunner implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(SeedRunner.class);

    private final SeedService seedService;

    public SeedRunner(SeedService seedService) {
        this.seedService = seedService;
    }

    @Override
    public void run(String... args) throws Exception {
        // Paths are relative to the project root (springboot-rag/)
        // The knowledge_base.md lives in the parent folder's docs/
        Path knowledgeBase = Paths.get("../docs/knowledge_base.md");

        if (!knowledgeBase.toFile().exists()) {
            log.warn("⚠️  knowledge_base.md not found at: {}", knowledgeBase.toAbsolutePath());
            log.warn("    Copy it from ../docs/knowledge_base.md or update the path above.");
            return;
        }

        log.info("📄 Reading: {}", knowledgeBase.toAbsolutePath());
        int count = seedService.seedFile(knowledgeBase);
        log.info("✅ Seeded {} chunks.", count);
    }
}
```

---

## 10. Copy the Frontend

The existing `index.html` from the TypeScript project works with the Spring Boot API.  
The endpoint paths are identical (`/api/search`, `/api/ask`, `/api/upload`).

```bash
# Run from inside the springboot-rag/ folder:
cp ../public/index.html src/main/resources/static/index.html
```

Or manually copy `c:\projects\2026\adc\public\index.html`  
to `c:\projects\2026\adc\springboot-rag\src\main\resources\static\index.html`.

> **Why `static/`?** Spring Boot automatically serves files from `src/main/resources/static/` at the root URL. Placing `index.html` there means `GET /` returns it — the same as `app.use(express.static(...))` in Express.

> **Minor UI difference:** The TypeScript version shows a `distance` score (lower=better, 0-2 range). The Spring Boot version shows a `score` (higher=better, 0-1 range). The UI will still display results correctly; only the label differs.

---

## 11. Run the App

### Step 1: Ensure prerequisites are running

**Ollama (Windows tray app — check before doing anything):**

Ollama runs automatically as a Windows tray application. **Do not run `ollama serve` unless you confirm it is NOT already running.**

```powershell
# In PowerShell or CMD — check if Ollama is already on port 11434:
netstat -ano | findstr :11434
```

- **If you see a `LISTENING` line** → Ollama is running. Nothing to do.
- **If no output** → Start Ollama:
  - Click the Ollama icon in the system tray, OR
  - Run `ollama serve` in a terminal (keep that terminal open)

```powershell
# Confirm Ollama responds:
curl http://localhost:11434
# Expected: "Ollama is running"
```

Open two terminal windows:

**Terminal 1 — Database:**

```bash
# 1. Confirm Docker Desktop is running:
docker ps
# Error about pipe/dockerDesktopLinuxEngine → start Docker Desktop first

# 2. Check if the container is already up:
docker ps --format "{{.Names}}" | grep postgres-pgvector
# Already listed → skip docker start, nothing to do

# 3. If not running — start it:
docker start postgres-pgvector

# 4. Confirm:
docker ps
# Should show: postgres-pgvector   Up ...
```

### Step 2: Compile and run the Spring Boot app

**Terminal 2 — Spring Boot:**

```bash
# Check if port 3001 is already in use before starting:
netstat -ano | findstr :3001
# LISTENING line found → Spring Boot is already running on 3001
#   Open http://localhost:3001 — if it responds, skip mvn spring-boot:run
# No output → safe to start:

cd c:\projects\2026\adc\springboot-rag
mvn spring-boot:run
```

> **Do NOT run two instances of Spring Boot at the same time.** If port 3001 is already bound, `mvn spring-boot:run` will immediately fail with `Address already in use`. Stop the existing process first (`stop-springboot-all.bat` or kill the process on port 3001).

You should see output like:
```
  .   ____          _            __ _ _
 /\\ / ___'_ __ _ _(_)_ __  __ _ \ \ \ \
...
Started RagApplication in 4.3 seconds (JVM running for 5.0)
```

The app is now running at **http://localhost:3001**

### Step 3: Seed the knowledge base

In a new terminal, run the seed profile:

```bash
cd c:\projects\2026\adc\springboot-rag
mvn spring-boot:run -Dspring-boot.run.profiles=seed
```

This reads `../docs/knowledge_base.md`, chunks it, calls Ollama to embed each chunk, and stores it in the `vector_store` table.

> **First time only.** Once seeded, the data persists in PostgreSQL. You don't need to re-seed on every restart.

### Step 4: Open the web UI

Visit **http://localhost:3001** in your browser.

Type a question and click **Ask AI**. You should get an answer from Llama3.

---

## 12. Test the App

### Write the Unit Test: `ChunkServiceTest.java`

```
Path: src/test/java/com/adc/rag/service/ChunkServiceTest.java
```

```java
package com.adc.rag.service;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Unit tests for ChunkService.
 * TypeScript equivalent: tests/chunkText.test.ts
 *
 * @SpringBootTest loads the full application context.
 * @Autowired injects the real ChunkService bean.
 */
@SpringBootTest
class ChunkServiceTest {

    @Autowired
    private ChunkService chunkService;

    @Test
    void shortTextReturnsSingleChunk() {
        List<String> result = chunkService.chunkText("Hello world");
        assertEquals(1, result.size());
        assertEquals("Hello world", result.get(0));
    }

    @Test
    void longTextSplitsIntoMultipleChunks() {
        String text = "a".repeat(1200);
        List<String> result = chunkService.chunkText(text, 500);
        assertTrue(result.size() > 1, "Should produce more than one chunk");
    }

    @Test
    void eachChunkDoesNotExceedChunkSize() {
        String text = "word ".repeat(400); // 2000 chars
        List<String> result = chunkService.chunkText(text, 500);
        for (String chunk : result) {
            assertTrue(chunk.length() <= 500,
                "Chunk length " + chunk.length() + " exceeds 500");
        }
    }

    @Test
    void prefersNewlineBoundary() {
        String part1 = "A".repeat(490);
        String part2 = "B".repeat(490);
        String text = part1 + "\n" + part2;

        List<String> result = chunkService.chunkText(text, 500);
        assertEquals(2, result.size());
        assertEquals(part1, result.get(0));
        assertEquals(part2, result.get(1));
    }

    @Test
    void skipsEmptyChunks() {
        List<String> result = chunkService.chunkText("\n\n\n");
        assertEquals(0, result.size());
    }

    @Test
    void trimsWhitespaceFromChunks() {
        List<String> result = chunkService.chunkText("  hello  \n  world  ");
        for (String chunk : result) {
            assertEquals(chunk.trim(), chunk, "Chunk should be trimmed");
        }
    }
}
```

### Write the Integration Test: `RagControllerTest.java`

```
Path: src/test/java/com/adc/rag/controller/RagControllerTest.java
```

```java
package com.adc.rag.controller;

import com.adc.rag.service.SeedService;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Integration tests for RagController.
 * TypeScript equivalent: tests/api.test.ts
 *
 * @WebMvcTest — loads ONLY the web layer (controllers, filters).
 * No real DB or Ollama needed — we mock them with @MockBean.
 *
 * Advantage over TypeScript tests: These run WITHOUT needing
 * the server to be running separately. MockMvc simulates HTTP calls in-process.
 */
@WebMvcTest(RagController.class)
class RagControllerTest {

    @Autowired
    private MockMvc mockMvc;  // Simulates HTTP requests in-process

    // Mock Spring AI components — we don't need real Ollama for these tests
    @MockBean
    private VectorStore vectorStore;

    @MockBean
    private ChatClient.Builder chatClientBuilder;

    @MockBean
    private ChatClient chatClient;

    @MockBean
    private SeedService seedService;

    // ── /api/search ────────────────────────────────────────────────────────

    @Test
    void searchReturnsBadRequestWhenQueryMissing() throws Exception {
        mockMvc.perform(post("/api/search")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{}"))
            .andExpect(status().isBadRequest())
            .andExpect(jsonPath("$.error").value("query is required"));
    }

    @Test
    void searchReturnsResultsForValidQuery() throws Exception {
        // Mock the vector store to return one document
        Document fakeDoc = new Document("RAG stands for Retrieval-Augmented Generation.",
            Map.of("source", "knowledge_base.md"));
        when(vectorStore.similaritySearch(any())).thenReturn(List.of(fakeDoc));

        mockMvc.perform(post("/api/search")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                    { "query": "What is RAG?", "topK": 3 }
                    """))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.results").isArray())
            .andExpect(jsonPath("$.results[0].content")
                .value("RAG stands for Retrieval-Augmented Generation."));
    }

    // ── /api/ask ───────────────────────────────────────────────────────────

    @Test
    void askReturnsBadRequestWhenQueryMissing() throws Exception {
        mockMvc.perform(post("/api/ask")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{}"))
            .andExpect(status().isBadRequest());
    }

    @Test
    void askReturnsFallbackWhenOllamaUnavailable() throws Exception {
        // Mock vector store
        when(vectorStore.similaritySearch(any())).thenReturn(List.of());

        // Mock ChatClient builder to return a client that throws
        ChatClient mockClient = org.mockito.Mockito.mock(ChatClient.class);
        when(chatClientBuilder.build()).thenReturn(mockClient);
        when(mockClient.prompt()).thenThrow(new RuntimeException("Ollama not running"));

        mockMvc.perform(post("/api/ask")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                    { "query": "What is RAG?" }
                    """))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.llmAvailable").value(false));
    }
}
```

### Run the tests

```bash
cd c:\projects\2026\adc\springboot-rag
mvn test
```

Expected output:
```
[INFO] Tests run: 9, Failures: 0, Errors: 0, Skipped: 0
[INFO] BUILD SUCCESS
```

---

## 13. Validate Everything

Run these checks in order. If one fails, the issue and fix are listed in [Section 16](#16-common-errors-and-fixes).

### Pre-flight: services check (do this FIRST, every time)

Before running any `mvn` or `curl` command, confirm all three services are up:

```powershell
# ── 1. Docker Desktop running? ────────────────────────────────────────────
docker ps
# Error about pipe → start Docker Desktop from Start menu, wait for tray icon

# ── 2. postgres-pgvector container up? ───────────────────────────────────
docker ps --format "{{.Names}}" | grep postgres-pgvector
# No output → docker start postgres-pgvector

# ── 3. Ollama on port 11434? ──────────────────────────────────────────────
netstat -ano | findstr :11434
# No LISTENING line → start via tray icon or: ollama serve

# ── 4. Spring Boot already running on 3001? ───────────────────────────────
netstat -ano | findstr :3001
# LISTENING → app is up, skip mvn spring-boot:run
# No output  → safe to start
```

### Checklist

```bash
# ✅ 1. Compile — no build errors
mvn compile

# ✅ 2. Tests pass (no live services needed — uses mocks)
mvn test

# ✅ 3. App starts (only if port 3001 is free)
mvn spring-boot:run
# Wait for: "Started RagApplication in X seconds"

# ✅ 4. Health check — does Spring Boot respond?
curl http://localhost:3001/api/search \
  -H "Content-Type: application/json" \
  -d '{"query":"test"}'
# Expected: { "results": [...] } or 400 if no data seeded yet

# ✅ 5. Seed the knowledge base (in a new terminal)
mvn spring-boot:run -Dspring-boot.run.profiles=seed
# Expected: ✅ Seeded N chunks.

# ✅ 6. Search works
curl http://localhost:3001/api/search \
  -H "Content-Type: application/json" \
  -d '{"query":"What is RAG?","topK":3}'
# Expected: { "results": [{ "content": "...", "score": 0.85, "source": "..." }] }

# ✅ 7. Ask works (Ollama must be running)
curl http://localhost:3001/api/ask \
  -H "Content-Type: application/json" \
  -d '{"query":"What is RAG?"}'
# Expected: { "answer": "RAG stands for...", "llmAvailable": true, "sources": [...] }

# ✅ 8. Web UI works
# Open http://localhost:3001 in browser, type a question, click Ask AI
```

---

## 14. Comparison: TypeScript vs Spring Boot

| Feature | TypeScript | Spring Boot | Notes |
|---|---|---|---|
| **Entry point** | `src/server.ts` | `RagApplication.java` | Both start a web server |
| **Config** | `.env` + `dotenv` | `application.yml` | YAML is more structured |
| **HTTP routes** | `app.post("/api/ask", ...)` | `@PostMapping("/ask")` | Annotation-based routing |
| **Embedding** | Python subprocess → `py_embed.py` | Spring AI calls Ollama HTTP | No Python in Java version |
| **Embedding model** | `all-MiniLM-L6-v2` (384-dim) | `nomic-embed-text` (768-dim) | Different dims = separate DB tables |
| **Vector storage** | Raw SQL via `prisma.$executeRawUnsafe` | `vectorStore.add(documents)` | Spring AI abstracts everything |
| **Similarity search** | Raw SQL with `<=>` operator | `vectorStore.similaritySearch(...)` | Same DB query, just hidden |
| **Score direction** | `distance`: lower = better (0–2) | `score`: higher = better (0–1) | UI label differs |
| **LLM call** | `fetch("http://localhost:11434/api/generate")` | `chatClient.prompt()...call().content()` | Spring AI handles retries, config |
| **File upload** | `multer` middleware | `@RequestParam MultipartFile` | Built into Spring, no dep needed |
| **ORM / DB** | Prisma + raw SQL | Spring Data JPA + Spring AI VectorStore | Java version uses less raw SQL |
| **Migrations** | `npx prisma migrate dev` | Spring AI auto-creates `vector_store` table | Java version is simpler here |
| **Tests** | Jest + `fetch()` (needs server running) | JUnit 5 + MockMvc (in-process, no server needed) | Java tests are faster and more isolated |
| **Run command** | `npm start` | `mvn spring-boot:run` | |
| **Seed command** | `npm run seed` | `mvn spring-boot:run -Dspring-boot.run.profiles=seed` | |

### Same database, different tables

Both apps share the same PostgreSQL Docker container. But they write to different tables:

| Table | Created by | Used by |
|---|---|---|
| `"CodeSnippet"` | Prisma migration | TypeScript app |
| `vector_store` | Spring AI auto-init | Spring Boot app |

You can run both apps at the same time — they don't interfere with each other.

---

## 15. Extract to Its Own Git Repo (Optional)

When you're ready to make `springboot-rag/` its own GitHub repository:

```bash
cd c:\projects\2026\adc\springboot-rag

# Initialize a new git repo inside the subfolder
git init
git add .
git commit -m "feat: initial Spring Boot RAG implementation"

# Create a new repo on GitHub named: adc-knowledge-base-springboot
# Then:
git remote add origin https://github.com/YOUR_USERNAME/adc-knowledge-base-springboot.git
git push -u origin main
```

Suggested repo name: **`adc-knowledge-base-springboot`**  
Description: *"Spring Boot + Spring AI replication of the ADC local RAG knowledge base. Uses pgvector, Ollama (nomic-embed-text + llama3), and Java 21."*

---

## 16. Common Errors and Fixes

### `java.lang.UnsupportedClassVersionError`
**Cause:** Your JDK is older than Java 21.  
**Fix:** `java -version` → if below 21, reinstall from https://adoptium.net

---

### `error during connect: ... pipe/dockerDesktopLinuxEngine`
**Cause:** Docker Desktop is not running — the Docker engine is unavailable.  
**Fix:** Open Docker Desktop from the Start menu. Wait until the whale icon in the system tray stops animating (engine is ready). Then retry your command.

```powershell
# Verify Docker is up:
docker ps
# Should show a table, not an error
```

---

### `Connection refused: localhost:5433`
**Cause:** Docker is running but the `postgres-pgvector` container is stopped.  
**Fix:**
```bash
# Check container state:
docker ps -a --format "table {{.Names}}\t{{.Status}}" | grep postgres-pgvector
# "Exited" → start it:   docker start postgres-pgvector
# Not listed at all → container was never created, see Section 3 to create it

docker start postgres-pgvector
docker ps   # confirm: Up ...
```

---

### `Error creating bean... 'pgVectorStore'`
**Cause:** pgvector extension not enabled in the database.  
**Fix:**
```bash
docker exec -it postgres-pgvector psql -U postgres -d adc_db \
  -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

---

### `Error: listen tcp 127.0.0.1:11434: bind: Only one usage...` (Ollama)
**Cause:** You ran `ollama serve` manually but Ollama's Windows tray app is already running it.  
**Fix:** Do not run `ollama serve` — it is already running. Verify:
```powershell
netstat -ano | findstr :11434
# If LISTENING is shown, Ollama is up. Just use it.
```
If you need to restart Ollama, right-click the tray icon → Quit, wait a few seconds, then run `ollama serve` once.

---

### `Connection refused: localhost:11434` (Ollama not running at all)
**Cause:** Ollama is not running (tray app was quit or never started).  
**Fix:**
- Look for the Ollama llama icon in the system tray (bottom-right) and click it to start, OR
- Open a terminal and run `ollama serve` (keep the terminal open)

```powershell
# Confirm it is up:
curl http://localhost:11434
# Expected: "Ollama is running"
```

---

### `Web server failed to start. Port 3001 was already in use`
**Cause:** Another process (a previous Spring Boot run, or another app) is already bound to port 3001.  
**Fix:**
```powershell
# Find which PID owns port 3001:
netstat -ano | findstr :3001
# Note the PID in the last column, then kill it:
Stop-Process -Id <PID> -Force

# Or use the stop script:
# Run stop-springboot-all.bat from the project root
```
Then run `mvn spring-boot:run` again.

---

### `model "nomic-embed-text" not found`
**Cause:** You haven't pulled the embedding model.  
**Fix:**
```bash
ollama pull nomic-embed-text
```

---

### `YAML indentation error` on startup
**Cause:** Tab characters or wrong indentation in `application.yml`.  
**Fix:** YAML requires **2-space indentation**. Never use tabs. Most editors highlight this.

---

### `Cannot deserialize value of type... QueryRequest`
**Cause:** Request body JSON field names don't match the Java record field names.  
**Fix:** Verify your JSON uses `"query"` and `"topK"` (case-sensitive).

---

### `BUILD FAILURE — Compilation errors`
**Cause:** pom.xml references Spring AI 1.0.0 but your internet is restricted.  
**Fix:** Check https://mvnrepository.com/artifact/org.springframework.ai for the latest version and update `<spring-ai.version>` in pom.xml.

---

### Tests fail: `NoSuchBeanDefinitionException: ChatClient.Builder`
**Cause:** `@WebMvcTest` doesn't load the full Spring AI context.  
**Fix:** Add `@MockBean private ChatClient.Builder chatClientBuilder;` to the test class (already included in the test above).

---

## Quick Reference Card

```bash
# ── Pre-flight checks (run these before anything else) ───────
docker ps                            # Verify Docker Desktop is running (error = not started)
netstat -ano | findstr :11434        # LISTENING = Ollama up | no output = needs starting
netstat -ano | findstr :3001         # LISTENING = Spring Boot already up | no output = safe to start
netstat -ano | findstr :3000         # LISTENING = Node app already up    | no output = safe to start

# ── Start services ────────────────────────────────────────────

# Docker: must be open first (see pre-flight above)
# postgres-pgvector: start only if not already Up
docker ps --format "{{.Names}}" | grep postgres-pgvector || docker start postgres-pgvector

# Ollama on Windows: tray app starts it automatically on boot.
# Check first — only run manually if NOT already listening:
#   netstat -ano | findstr :11434
#   → If LISTENING: already running, skip this line
#   → If nothing:   run the line below
ollama serve                         # Only if NOT already running (see above)

# ── Spring Boot commands (run from springboot-rag/) ──────────
mvn compile                          # Check for compile errors
mvn test                             # Run all tests (no live services needed)
mvn spring-boot:run                  # Start the web server (http://localhost:3001)
#                                    ^ Only if port 3001 is free (check pre-flight above)
mvn spring-boot:run -Dspring-boot.run.profiles=seed   # Seed knowledge_base.md

# ── Useful Maven flags ────────────────────────────────────────
mvn spring-boot:run -Dspring-boot.run.jvmArguments="-Xmx512m"   # Limit memory
mvn test -pl . -Dtest=ChunkServiceTest    # Run a single test class

# ── Database inspection ───────────────────────────────────────
docker exec -it postgres-pgvector psql -U postgres -d adc_db
\dt                                  # List tables
SELECT COUNT(*) FROM vector_store;  # Count stored chunks
SELECT content FROM vector_store LIMIT 3;  # Preview stored text
\q                                   # Quit psql
```

---

*Build the TypeScript version first. Then build this. Comparing them side by side is the fastest way to understand both Node.js and Spring Boot patterns.*
