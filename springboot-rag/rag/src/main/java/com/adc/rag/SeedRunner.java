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
 *<p>
 * TypeScript equivalent:
 *   if (require.main === module) { main()... }  in seedVectors.ts
 *<p>
 * To seed from terminal:
 *   mvn spring-boot:run -Dspring-boot.run.profiles=seed
 *<p>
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
