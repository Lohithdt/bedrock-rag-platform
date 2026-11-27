# Orbit Platform — Team Onboarding Guide

Orbit is a fictional internal developer platform used as sample data for this project.

## Who can onboard
Any product team with an approved cost centre can onboard. Requests are raised through the self-service portal; no ticket is needed.

## What a team gets
- A dedicated Kubernetes namespace on the shared EKS cluster, with resource quotas of 8 vCPU and 16 GiB memory by default.
- A GitHub Actions starter workflow with OIDC federation to AWS — no long-lived access keys.
- A Grafana folder with default dashboards for latency, error rate and saturation.
- A secrets path in AWS Secrets Manager scoped to the team.

## How long it takes
Onboarding is fully automated and normally completes in under 10 minutes. If a step fails, the request is moved to a dead-letter queue and the platform team is paged during business hours.

## Quota increases
Teams can request up to 32 vCPU through the portal. Anything above 32 vCPU needs approval from the platform lead and a FinOps review.
