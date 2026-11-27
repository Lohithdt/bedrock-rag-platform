# Proof of runs

Each dated folder holds evidence from one real run against Amazon Bedrock, captured with `make proof`:

- `healthz.json`: service up, plus the model and backend in use
- `ingest.json`: files and chunks embedded
- `ask-*.json`: answers with sources, token usage and latency
- `metrics.json`: totals for the run

Screenshots (ECS service, CloudWatch logs) go in the same folder as `.png`.
