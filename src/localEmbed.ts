/**
 * localEmbed.ts
 * ──────────────────────────────────────────────────────────────
 * Provides a local embedding function using a Hugging Face model.
 *
 * Uses: sentence-transformers/all-MiniLM-L6-v2 (384-dim, free, fast)
 *
 * Requires: pip install sentence-transformers
 *
 * Usage:
 *   import { embed } from './localEmbed';
 *   const vector = await embed('your text');
 */

import { spawn } from 'child_process';

/**
 * Calls a Python script to embed text using sentence-transformers.
 * Returns a Promise<number[]> (embedding vector).
 */
// Path to the venv Python — generated during setup
const PYTHON = process.env.PYTHON_PATH ??
  'c:/projects/2026/adc/.venv/Scripts/python.exe';

export async function embed(text: string): Promise<number[]> {
  return new Promise((resolve, reject) => {
    const py = spawn(PYTHON, [__dirname + '/py_embed.py', text]);
    let data = '';
    let err = '';
    py.stdout.on('data', (chunk) => (data += chunk));
    py.stderr.on('data', (chunk) => (err += chunk));
    py.on('close', (code) => {
      if (code === 0) {
        try {
          resolve(JSON.parse(data));
        } catch (e) {
          reject('Failed to parse embedding: ' + e);
        }
      } else {
        reject('Python error: ' + err);
      }
    });
  });
}
