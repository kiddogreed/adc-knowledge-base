# py_embed.py
# ──────────────────────────────────────────────────────────────
# Usage: python py_embed.py "your text here"
# Prints a JSON array of floats (the embedding)

import sys
import json
from sentence_transformers import SentenceTransformer

model = SentenceTransformer('all-MiniLM-L6-v2')

if __name__ == '__main__':
    text = sys.argv[1]
    emb = model.encode([text])[0]
    print(json.dumps(emb.tolist()))
