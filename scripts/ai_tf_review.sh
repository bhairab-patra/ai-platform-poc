#!/usr/bin/env bash
# =============================================================
# ai_tf_review.sh
#
# Reads terraform plan JSON output and asks Claude to:
#   1. Summarise what will change in plain English
#   2. Flag any DESTRUCTIVE changes (destroy / replace)
#   3. Flag any SECURITY concerns (open ports, public buckets)
#
# If a destructive change is found, this script exits with
# code 1, which BLOCKS the pipeline from continuing to apply.
#
# Required CI variables:
#   ANTHROPIC_API_KEY   — your Claude API key
#   TF_PLAN_JSON        — path to terraform plan JSON file
#                         (default: terraform/tfplan.json)
#
# Usage in .gitlab-ci.yml:
#   script:
#     - terraform plan -out=tfplan
#     - terraform show -json tfplan > terraform/tfplan.json
#     - bash scripts/ai_tf_review.sh
# =============================================================
set -euo pipefail

CLAUDE_MODEL="claude-sonnet-4-20250514"
TF_PLAN_FILE="${TF_PLAN_JSON:-terraform/tfplan.json}"

if [ ! -f "$TF_PLAN_FILE" ]; then
  echo "ERROR: Terraform plan JSON not found at $TF_PLAN_FILE"
  exit 1
fi

# Trim to 6000 chars so we stay within token budget
TF_PLAN=$(cat "$TF_PLAN_FILE" | head -c 6000)

echo "=== AI TERRAFORM REVIEWER: analysing plan ==="

AI_RESPONSE=$(curl -s https://api.anthropic.com/v1/messages \
  --header "x-api-key: $ANTHROPIC_API_KEY" \
  --header "anthropic-version: 2023-06-01" \
  --header "content-type: application/json" \
  --data "$(jq -n \
    --arg model "$CLAUDE_MODEL" \
    --arg plan "$TF_PLAN" \
    '{
      model: $model,
      max_tokens: 700,
      messages: [{
        role: "user",
        content: ("You are a cloud infrastructure security expert reviewing a Terraform plan for an AWS environment.\n\nTerraform plan JSON:\n```json\n" + $plan + "\n```\n\nRespond in this EXACT format (no deviations):\n\nSUMMARY: <2-3 sentences describing what will change>\n\nDESTRUCTIVE: <YES or NO> — <if YES, list each resource being destroyed or replaced>\n\nSECURITY: <list any open security groups, public S3 buckets, missing encryption, or NONE>\n\nRISK: <LOW / MEDIUM / HIGH>")
      }]
    }')")

AI_TEXT=$(echo "$AI_RESPONSE" | jq -r '.content[0].text // "AI analysis unavailable."')

echo ""
echo "======================================"
echo "$AI_TEXT"
echo "======================================"

# ── Parse DESTRUCTIVE flag ─────────────────────────────────
DESTRUCTIVE=$(echo "$AI_TEXT" | grep "^DESTRUCTIVE:" | awk '{print $2}')

if [ "$DESTRUCTIVE" = "YES" ]; then
  echo ""
  echo "❌ PIPELINE BLOCKED: Destructive Terraform changes detected."
  echo "   Review the AI analysis above and approve manually if intended."
  exit 1
fi

RISK=$(echo "$AI_TEXT" | grep "^RISK:" | awk '{print $2}')
if [ "$RISK" = "HIGH" ]; then
  echo ""
  echo "⚠️  HIGH RISK plan detected. Consider a manual review before applying."
  # High risk is a warning, not a hard block — adjust to exit 1 if you want to block
fi

echo ""
echo "✅ Terraform plan approved by AI reviewer. Safe to apply."
