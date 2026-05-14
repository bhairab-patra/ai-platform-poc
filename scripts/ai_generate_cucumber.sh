#!/usr/bin/env bash
# =============================================================
# ai_generate_cucumber.sh
#
# Scans your Spring Boot controllers (*.java files that contain
# @RestController) and asks Claude to generate:
#   1. A .feature file with Gherkin scenarios
#   2. A step definition skeleton in Java
#
# Output is written to:
#   cucumber/src/test/resources/features/<ControllerName>.feature
#   cucumber/src/test/java/com/ids/adminhub/steps/<ControllerName>Steps.java
#
# Required:
#   ANTHROPIC_API_KEY   — your Claude API key
# =============================================================
set -euo pipefail

CLAUDE_MODEL="claude-sonnet-4-20250514"
CONTROLLER_DIR="src/main/java/com/ids/adminhub/controller"
FEATURE_OUT="cucumber/src/test/resources/features"
STEPS_OUT="cucumber/src/test/java/com/ids/adminhub/steps"

mkdir -p "$FEATURE_OUT" "$STEPS_OUT"

for controller_file in "$CONTROLLER_DIR"/*.java; do
  # Skip test files
  [[ "$controller_file" == *Test* ]] && continue

  controller_name=$(basename "$controller_file" .java)
  controller_src=$(cat "$controller_file")

  echo "=== Generating Cucumber scenarios for $controller_name ==="

  AI_RESPONSE=$(curl -s https://api.anthropic.com/v1/messages \
    --header "x-api-key: $ANTHROPIC_API_KEY" \
    --header "anthropic-version: 2023-06-01" \
    --header "content-type: application/json" \
    --data "$(jq -n \
      --arg model "$CLAUDE_MODEL" \
      --arg src "$controller_src" \
      --arg name "$controller_name" \
      '{
        model: $model,
        max_tokens: 1500,
        messages: [{
          role: "user",
          content: ("You are a QA automation engineer. Given this Spring Boot REST controller, generate:\n\n1. A Gherkin .feature file with realistic Cucumber scenarios covering happy path and error cases for EVERY endpoint.\n2. A Java step definition class skeleton (import statements + empty step methods with the correct annotations).\n\nController source:\n```java\n" + $src + "\n```\n\nFormat your response EXACTLY as:\n===FEATURE===\n<gherkin content here>\n===STEPS===\n<java class content here>")
        }]
      }')")

  AI_TEXT=$(echo "$AI_RESPONSE" | jq -r '.content[0].text // ""')

  # Split on markers
  FEATURE_CONTENT=$(echo "$AI_TEXT" | awk '/===FEATURE===/{flag=1;next}/===STEPS===/{flag=0}flag')
  STEPS_CONTENT=$(echo "$AI_TEXT" | awk '/===STEPS===/{flag=1;next}flag')

  if [ -z "$FEATURE_CONTENT" ]; then
    echo "  WARNING: No feature content generated for $controller_name"
    continue
  fi

  # Write files
  echo "$FEATURE_CONTENT" > "$FEATURE_OUT/${controller_name}.feature"
  echo "$STEPS_CONTENT"   > "$STEPS_OUT/${controller_name}Steps.java"

  echo "  ✅ Written: $FEATURE_OUT/${controller_name}.feature"
  echo "  ✅ Written: $STEPS_OUT/${controller_name}Steps.java"
done

echo ""
echo "=== Cucumber generation complete ==="
echo "Review generated files, fill in any business logic in the step definitions,"
echo "then set CUCUMBER_ENABLED=true in your .gitlab-ci.yml"
