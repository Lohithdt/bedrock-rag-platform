# bedrock-rag-platform

![ci](https://github.com/Lohithdt/bedrock-rag-platform/actions/workflows/ci.yml/badge.svg)
![OpenTofu](https://img.shields.io/badge/IaC-OpenTofu-ffda18)
![AWS Bedrock](https://img.shields.io/badge/AWS-Bedrock-232f3e)
![License](https://img.shields.io/badge/license-MIT-blue)

A production-style **Retrieval-Augmented Generation (RAG) API** on **Amazon Bedrock**, packaged as a container and deployed to **ECS Fargate** with **OpenTofu**. CI scans the code, the infrastructure and the image, and produces an SBOM. AWS access uses short-lived credentials only.

> The goal is to show how I'd take an LLM feature from notebook to something a platform team can run, secure and pay for.

---

## Architecture

```mermaid
flowchart LR
  U[Client] -->|HTTP :8000| API[FastAPI on ECS Fargate]
  API -->|InvokeModel: Titan Embeddings v2| BR[(Amazon Bedrock)]
  API -->|Converse: Nova Lite / Claude| BR
  API -. RAG_BACKEND=kb .-> KB[(Bedrock Knowledge Base)]
  API -->|JSON logs| CW[CloudWatch Logs]
  subgraph CI [GitHub Actions]
    T[ruff + pytest] --> V[tofu fmt/validate + tflint]
    V --> S[Gitleaks + Trivy]
    S --> I[Build -> GHCR -> Trivy image gate -> Syft SBOM]
  end
  I -->|image| API
```

| Endpoint | What it does |
|---|---|
| `POST /ingest` | Chunks `data/docs/*.md`, embeds with Titan v2, stores vectors |
| `POST /ask` | Retrieves top-k chunks, answers with citations, returns token usage + latency |
| `GET /healthz` | Liveness + current model/backend |
| `GET /metrics` | Request count, tokens in/out, guardrail interventions |

## Design decisions

| Decision | Why |
|---|---|
| **Pluggable retrieval** (`RAG_BACKEND=local` or `kb`) | Start with a zero-infra in-memory store and switch to a managed Bedrock Knowledge Base without changing the API |
| **Converse API**, model ID set by env var | Swap Nova ↔ Claude ↔ Llama without code changes |
| **Optional Bedrock Guardrails** (`GUARDRAIL_ID`) | PII and topic filtering enforced at the model boundary |
| **Least-privilege task role** | `bedrock:InvokeModel` only on the two configured model ARNs |
| **IAM roles can be passed in** (`create_iam_roles=false`) | Works in locked-down accounts where the platform team owns IAM |
| **Public GHCR image, Fargate with a public IP, no ALB/NAT** | Smallest footprint for a demo. Production would add an ALB, WAF, private subnets and VPC endpoints for Bedrock |
| **OpenTofu** with local state by default, S3 + KMS + native state encryption in `backend.tf.example` | Ephemeral sandboxes don't need remote state, persistent accounts get encrypted state |
| **Token usage in every response** | Cost per request is visible from day one |

> OpenTofu is a drop-in for Terraform. The code here also runs with `terraform` ≥ 1.8, apart from the optional `encryption` block.

## Run it

### 1. Locally / tests (no AWS needed)
```bash
make install
make test          # Bedrock is stubbed in tests
```

### 2. Against real Bedrock (any shell with AWS credentials: CloudShell, a lab terminal, your laptop)
```bash
make probe         # shows which services and models this account allows
make run &         # starts the API on :8000
make proof         # ingests docs, asks 4 questions, saves JSON evidence to docs/proof/<date>/
```
Override models if a sandbox only allows certain ones:
```bash
CHAT_MODEL_ID=amazon.nova-lite-v1:0 EMBED_MODEL_ID=amazon.titan-embed-text-v2:0 make run
```
Use an existing Knowledge Base instead of local vectors:
```bash
RAG_BACKEND=kb KB_ID=<id from make probe> make run
SKIP_INGEST=1 make proof
```

### 3. Deploy to ECS Fargate
```bash
make up            # tofu apply with infra/envs/sandbox.tfvars
make ip            # prints the task's public IP
bash scripts/proof.sh http://<ip>:8000
make down          # tofu destroy
```

## Security

- Gitleaks on every push. Trivy for filesystem, IaC and dependencies, plus a **blocking** Trivy gate on CRITICAL image CVEs
- SPDX SBOM (Syft) attached to every image build
- The container runs as a non-root user (UID 10001) and has a HEALTHCHECK
- No static AWS keys anywhere. For CD into a real account, add `aws-actions/configure-aws-credentials` with GitHub OIDC

## Proof

Evidence from real runs is in [`docs/proof/`](docs/proof/): health checks, ingestion stats, answers with sources, token usage, and the off-topic question being refused.

## Roadmap

- [ ] RAGAS evaluation job in CI (faithfulness, answer relevancy)
- [ ] Bedrock Guardrails module in OpenTofu
- [ ] ALB + WAF + private subnets + Bedrock VPC endpoint (prod profile)
- [ ] OpenTelemetry traces → CloudWatch / X-Ray
- [ ] EKS variant with Helm + Argo CD

---

Built by **Lohith D T**, Senior Platform Engineer · [lohithdt.github.io](https://lohithdt.github.io) · [LinkedIn](https://linkedin.com/in/lohith-d-t)
