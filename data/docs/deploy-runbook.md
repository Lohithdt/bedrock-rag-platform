# Orbit Platform — Deployment Runbook

## Standard deployment
1. Merge to `main`. The pipeline builds the image, scans it with Trivy and generates an SBOM.
2. Images with CRITICAL vulnerabilities are blocked from deployment.
3. Argo CD syncs the new image tag to the staging namespace automatically.
4. Production promotion requires a manual approval in the pipeline.

## Deployment windows
Production deployments are allowed Monday to Thursday, 09:00–17:00 IST. Friday deployments need an approved exception.

## Rollback
Use `argocd app rollback <app> <revision>`. Rollbacks do not need approval and should be done first, investigated second.

## Slow deployments
If a deployment takes longer than 15 minutes, check in order: runner queue time, Docker layer cache hits, image size, and pods stuck in Pending due to node capacity.
