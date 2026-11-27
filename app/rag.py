"""Bedrock calls: embeddings, generation (Converse API) and optional Knowledge Base retrieval."""
from __future__ import annotations

import json
import os
import time
from dataclasses import dataclass

import boto3
from botocore.config import Config

REGION = os.getenv("AWS_REGION", os.getenv("AWS_DEFAULT_REGION", "us-east-1"))
EMBED_MODEL_ID = os.getenv("EMBED_MODEL_ID", "amazon.titan-embed-text-v2:0")
CHAT_MODEL_ID = os.getenv("CHAT_MODEL_ID", "amazon.nova-lite-v1:0")
GUARDRAIL_ID = os.getenv("GUARDRAIL_ID", "")
GUARDRAIL_VERSION = os.getenv("GUARDRAIL_VERSION", "DRAFT")
KB_ID = os.getenv("KB_ID", "")

_cfg = Config(region_name=REGION, retries={"max_attempts": 6, "mode": "adaptive"})
_runtime = None
_agent_runtime = None

SYSTEM_PROMPT = (
    "You are a precise assistant. Answer ONLY from the provided context. "
    "If the context does not contain the answer, say you don't know. "
    "Cite sources as [source] after the sentences they support."
)


def runtime():
    global _runtime
    if _runtime is None:
        _runtime = boto3.client("bedrock-runtime", config=_cfg)
    return _runtime


def agent_runtime():
    global _agent_runtime
    if _agent_runtime is None:
        _agent_runtime = boto3.client("bedrock-agent-runtime", config=_cfg)
    return _agent_runtime


def embed(text: str) -> list[float]:
    body = json.dumps({"inputText": text[:8000], "dimensions": 512, "normalize": True})
    resp = runtime().invoke_model(modelId=EMBED_MODEL_ID, body=body)
    return json.loads(resp["body"].read())["embedding"]


def kb_retrieve(query: str, k: int = 4) -> list[dict]:
    """Retrieve from an existing Bedrock Knowledge Base (e.g. the one a lab pre-provisions)."""
    resp = agent_runtime().retrieve(
        knowledgeBaseId=KB_ID,
        retrievalQuery={"text": query},
        retrievalConfiguration={"vectorSearchConfiguration": {"numberOfResults": k}},
    )
    out = []
    for r in resp.get("retrievalResults", []):
        loc = r.get("location", {})
        src = (loc.get("s3Location") or {}).get("uri") or loc.get("type", "kb")
        out.append({"source": src, "text": r["content"]["text"], "score": r.get("score", 0.0)})
    return out


@dataclass
class Answer:
    text: str
    model: str
    input_tokens: int
    output_tokens: int
    latency_ms: int
    guardrail_action: str | None


def generate(question: str, contexts: list[dict]) -> Answer:
    ctx = "\n\n".join(f"[{c['source']}]\n{c['text']}" for c in contexts) or "(no context)"
    kwargs = {
        "modelId": CHAT_MODEL_ID,
        "system": [{"text": SYSTEM_PROMPT}],
        "messages": [{"role": "user", "content": [{"text": f"Context:\n{ctx}\n\nQuestion: {question}"}]}],
        "inferenceConfig": {"maxTokens": 600, "temperature": 0.2},
    }
    if GUARDRAIL_ID:
        kwargs["guardrailConfig"] = {"guardrailIdentifier": GUARDRAIL_ID, "guardrailVersion": GUARDRAIL_VERSION}
    t0 = time.perf_counter()
    resp = runtime().converse(**kwargs)
    latency = int((time.perf_counter() - t0) * 1000)
    text = "".join(p.get("text", "") for p in resp["output"]["message"]["content"])
    usage = resp.get("usage", {})
    return Answer(
        text=text,
        model=CHAT_MODEL_ID,
        input_tokens=usage.get("inputTokens", 0),
        output_tokens=usage.get("outputTokens", 0),
        latency_ms=latency,
        guardrail_action="INTERVENED" if resp.get("stopReason") == "guardrail_intervened" else None,
    )
