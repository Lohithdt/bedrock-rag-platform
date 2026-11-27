"""FastAPI service: ingest docs, ask questions, expose health + basic metrics."""
from __future__ import annotations

import logging
import os
import time
from pathlib import Path

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from app import rag
from app.store import VectorStore, chunk_text

RAG_BACKEND = os.getenv("RAG_BACKEND", "local")  # "local" (in-app vectors) or "kb" (Bedrock Knowledge Base)
DATA_DIR = Path(os.getenv("DATA_DIR", "data/docs"))
INDEX_PATH = Path(os.getenv("INDEX_PATH", ".rag-index/index"))

logging.basicConfig(level=logging.INFO, format='{"ts":"%(asctime)s","level":"%(levelname)s","msg":%(message)s}')
log = logging.getLogger("rag")

app = FastAPI(title="bedrock-rag-platform", version="0.1.0")
store = VectorStore.load(INDEX_PATH)
metrics = {"requests": 0, "input_tokens": 0, "output_tokens": 0, "guardrail_interventions": 0}


class AskRequest(BaseModel):
    question: str = Field(min_length=3, max_length=2000)
    k: int = Field(default=4, ge=1, le=10)


class IngestRequest(BaseModel):
    path: str | None = None  # directory of .md/.txt files; defaults to DATA_DIR


@app.get("/healthz")
def healthz():
    return {"status": "ok", "backend": RAG_BACKEND, "chunks": len(store), "model": rag.CHAT_MODEL_ID}


@app.get("/metrics")
def get_metrics():
    return metrics


@app.post("/ingest")
def ingest(req: IngestRequest | None = None):
    if RAG_BACKEND == "kb":
        raise HTTPException(400, "Ingestion is managed by the Knowledge Base when RAG_BACKEND=kb")
    root = Path(req.path) if req and req.path else DATA_DIR
    files = sorted(p for p in root.rglob("*") if p.suffix in {".md", ".txt"})
    if not files:
        raise HTTPException(404, f"no .md/.txt files under {root}")
    t0, added = time.perf_counter(), 0
    for f in files:
        chunks = chunk_text(f.read_text(encoding="utf-8"), source=f.name)
        store.add(chunks, [rag.embed(c.text) for c in chunks])
        added += len(chunks)
    store.save(INDEX_PATH)
    log.info('"ingested %d chunks from %d files"', added, len(files))
    return {"files": len(files), "chunks_added": added, "total_chunks": len(store),
            "seconds": round(time.perf_counter() - t0, 2)}


@app.post("/ask")
def ask(req: AskRequest):
    metrics["requests"] += 1
    if RAG_BACKEND == "kb":
        if not rag.KB_ID:
            raise HTTPException(500, "KB_ID not set")
        contexts = rag.kb_retrieve(req.question, req.k)
    else:
        if not len(store):
            raise HTTPException(409, "index is empty; call /ingest first")
        hits = store.search(rag.embed(req.question), req.k)
        contexts = [{"source": c.source, "text": c.text, "score": s} for c, s in hits]
    ans = rag.generate(req.question, contexts)
    metrics["input_tokens"] += ans.input_tokens
    metrics["output_tokens"] += ans.output_tokens
    if ans.guardrail_action:
        metrics["guardrail_interventions"] += 1
    log.info('"ask model=%s in=%d out=%d latency_ms=%d"',
             ans.model, ans.input_tokens, ans.output_tokens, ans.latency_ms)
    return {
        "answer": ans.text,
        "sources": [{"source": c["source"], "score": round(c.get("score", 0.0), 3)} for c in contexts],
        "usage": {"model": ans.model, "input_tokens": ans.input_tokens,
                  "output_tokens": ans.output_tokens, "latency_ms": ans.latency_ms},
        "guardrail": ans.guardrail_action,
    }
