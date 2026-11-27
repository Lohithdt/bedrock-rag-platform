# Orbit Platform — Security Baseline

## Identity
- Humans access AWS only through SSO with MFA. IAM users with console passwords are not allowed.
- Workloads use IAM roles (IRSA on EKS, task roles on ECS). Static access keys are forbidden in CI.

## Secrets
All secrets live in AWS Secrets Manager and rotate every 90 days. Secrets must never be committed; Gitleaks runs on every pull request.

## Data
All S3 buckets enforce encryption with KMS customer-managed keys and block public access. State files for OpenTofu are encrypted at rest.

## Incident severity
- SEV1: customer-facing outage — page on-call immediately, update status page within 15 minutes.
- SEV2: degraded service — page during business hours.
- SEV3: internal tooling issue — ticket only.
