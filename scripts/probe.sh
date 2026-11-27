#!/usr/bin/env bash
# Probe what the current AWS sandbox allows. Read-only except one throwaway IAM role.
set -u
REGION="${AWS_REGION:-$(aws configure get region 2>/dev/null || echo us-east-1)}"
EMBED="${EMBED_MODEL_ID:-amazon.titan-embed-text-v2:0}"
CHAT="${CHAT_MODEL_ID:-amazon.nova-lite-v1:0}"
echo "== identity / region"; aws sts get-caller-identity --output text; echo "region: $REGION"

check() { printf "%-34s" "$1"; shift; if "$@" >/dev/null 2>&1; then echo "OK"; else echo "DENIED"; fi; }

echo "== service access"
check "bedrock:ListFoundationModels"  aws bedrock list-foundation-models --region "$REGION"
check "bedrock-agent:ListKnowledgeBases" aws bedrock-agent list-knowledge-bases --region "$REGION"
check "ecs:ListClusters"              aws ecs list-clusters --region "$REGION"
check "ec2:DescribeVpcs"              aws ec2 describe-vpcs --region "$REGION"
check "logs:DescribeLogGroups"        aws logs describe-log-groups --limit 1 --region "$REGION"
check "iam:ListRoles"                 aws iam list-roles --max-items 1

echo "== model invoke"
check "invoke $EMBED" aws bedrock-runtime invoke-model --region "$REGION" --model-id "$EMBED" \
  --cli-binary-format raw-in-base64-out --body '{"inputText":"hello"}' /tmp/probe-embed.json
check "converse $CHAT" aws bedrock-runtime converse --region "$REGION" --model-id "$CHAT" \
  --messages '[{"role":"user","content":[{"text":"say ok"}]}]'

echo "== knowledge bases (if any)"
aws bedrock-agent list-knowledge-bases --region "$REGION" \
  --query 'knowledgeBaseSummaries[].[knowledgeBaseId,name,status]' --output text 2>/dev/null || true

echo "== iam create-role"
if aws iam create-role --role-name rag-probe-$$ --assume-role-policy-document \
  '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ecs-tasks.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null 2>&1; then
  echo "OK"; aws iam delete-role --role-name rag-probe-$$ >/dev/null 2>&1
else echo "DENIED (pass existing role ARNs to OpenTofu instead)"; fi
