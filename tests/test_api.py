"""API tests with Bedrock stubbed out — no AWS credentials needed."""
import hashlib

import pytest
from fastapi.testclient import TestClient

from app import main, rag
from app.store import VectorStore


def fake_embed(text: str) -> list[float]:
    words = text.lower().split()
    vec = [0.0] * 64
    for w in words:
        vec[int(hashlib.md5(w.encode()).hexdigest(), 16) % 64] += 1.0
    return vec


def fake_generate(question, contexts):
    return rag.Answer(text=f"stub answer using {len(contexts)} contexts", model="stub",
                      input_tokens=10, output_tokens=5, latency_ms=1, guardrail_action=None)


@pytest.fixture()
def client(monkeypatch, tmp_path):
    monkeypatch.setattr(rag, "embed", fake_embed)
    monkeypatch.setattr(rag, "generate", fake_generate)
    monkeypatch.setattr(main, "INDEX_PATH", tmp_path / "idx")
    monkeypatch.setattr(main, "store", VectorStore())
    monkeypatch.setattr(main, "metrics", dict.fromkeys(main.metrics, 0))
    return TestClient(main.app)


def test_health(client):
    assert client.get("/healthz").json()["status"] == "ok"


def test_ask_before_ingest_is_409(client):
    assert client.post("/ask", json={"question": "anything?"}).status_code == 409


def test_ingest_then_ask(client):
    r = client.post("/ingest")
    assert r.status_code == 200 and r.json()["chunks_added"] > 0
    r = client.post("/ask", json={"question": "When are production deployments allowed?"})
    body = r.json()
    assert r.status_code == 200
    assert body["sources"] and body["usage"]["model"] == "stub"
    assert client.get("/metrics").json()["requests"] == 1
