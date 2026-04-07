package com.adc.rag;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;


/**
 * Main entry point — equivalent to:
 *   npx ts-node -r dotenv/config src/server.ts
 * <p>
 * &#064;SpringBootApplication  wires up:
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
