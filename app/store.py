"""Tiny in-memory vector store (cosine similarity, numpy only).

Deliberately dependency-light so it runs in any sandbox (CloudShell, lab
notebooks, Fargate) without native builds. Swap for pgvector / OpenSearch /
Bedrock Knowledge Bases in production via the RAG_BACKEND setting.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np


@dataclass
class Chunk:
    id: str
    source: str
    text: str


@dataclass
class VectorStore:
    chunks: list[Chunk] = field(default_factory=list)
    _vectors: np.ndarray | None = None

    def add(self, chunks: list[Chunk], vectors: list[list[float]]) -> None:
        if len(chunks) != len(vectors):
            raise ValueError("chunks and vectors length mismatch")
        if not chunks:
            return
        mat = np.asarray(vectors, dtype=np.float32)
        mat /= np.linalg.norm(mat, axis=1, keepdims=True) + 1e-12
        self._vectors = mat if self._vectors is None else np.vstack([self._vectors, mat])
        self.chunks.extend(chunks)

    def search(self, query_vector: list[float], k: int = 4) -> list[tuple[Chunk, float]]:
        if self._vectors is None or not self.chunks:
            return []
        q = np.asarray(query_vector, dtype=np.float32)
        q /= np.linalg.norm(q) + 1e-12
        scores = self._vectors @ q
        top = np.argsort(-scores)[:k]
        return [(self.chunks[i], float(scores[i])) for i in top]

    def __len__(self) -> int:
        return len(self.chunks)

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        np.save(path.with_suffix(".npy"), self._vectors if self._vectors is not None else np.zeros((0, 0)))
        path.with_suffix(".json").write_text(json.dumps([c.__dict__ for c in self.chunks]))

    @classmethod
    def load(cls, path: Path) -> VectorStore:
        store = cls()
        meta, vec = path.with_suffix(".json"), path.with_suffix(".npy")
        if meta.exists() and vec.exists():
            store.chunks = [Chunk(**c) for c in json.loads(meta.read_text())]
            arr = np.load(vec)
            store._vectors = arr if arr.size else None
        return store


def chunk_text(text: str, source: str, size: int = 800, overlap: int = 120) -> list[Chunk]:
    """Split text into overlapping character windows, preferring paragraph breaks."""
    text = text.strip()
    if not text:
        return []
    out, start, n = [], 0, 0
    while start < len(text):
        end = min(start + size, len(text))
        if end < len(text):
            br = text.rfind("\n\n", start + size // 2, end)
            if br != -1:
                end = br
        piece = text[start:end].strip()
        if piece:
            out.append(Chunk(id=f"{source}#{n}", source=source, text=piece))
            n += 1
        if end >= len(text):
            break
        start = max(end - overlap, start + 1)
    return out
