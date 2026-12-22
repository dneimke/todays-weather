#!/usr/bin/env bash
set -euo pipefail

# Deploys the current repository to an existing Azure App Service Builder app
# using the Microsoft.Web/builderApps ARM API (2026-09-01-preview).
#
# Required environment variables:
#   AZURE_SUBSCRIPTION_ID   Azure subscription ID
#   BUILDER_RESOURCE_GROUP  Azure resource group name
#   BUILDER_APP_NAME        Azure App Service Builder app name
#
# Optional environment variables:
#   DEPLOY_MODE             "zip" (default) or "github"
#   BUILDER_API_VERSION     Defaults to "2026-09-01-preview"

: "${AZURE_SUBSCRIPTION_ID:?AZURE_SUBSCRIPTION_ID is required}"
: "${BUILDER_RESOURCE_GROUP:?BUILDER_RESOURCE_GROUP is required}"
: "${BUILDER_APP_NAME:?BUILDER_APP_NAME is required}"

DEPLOY_MODE="${DEPLOY_MODE:-zip}"
API_VERSION="${BUILDER_API_VERSION:-2026-09-01-preview}"
APP_URL="https://management.azure.com/subscriptions/${AZURE_SUBSCRIPTION_ID}/resourceGroups/${BUILDER_RESOURCE_GROUP}/providers/Microsoft.Web/builderApps/${BUILDER_APP_NAME}"

if [[ "$DEPLOY_MODE" != "zip" && "$DEPLOY_MODE" != "github" ]]; then
  echo "Error: DEPLOY_MODE must be 'zip' or 'github' (got '$DEPLOY_MODE')." >&2
  exit 1
fi

if [[ ! -f "builder.yaml" ]]; then
  echo "Error: builder.yaml not found in repository root." >&2
  exit 1
fi

TELEMETRY_CONFIG_FILE="src/TodaysWeather/wwwroot/telemetry-config.js"
TELEMETRY_BACKUP_FILE=""

WORK_DIR="$(mktemp -d)"
cleanup() {
  if [[ -n "$TELEMETRY_BACKUP_FILE" && -f "$TELEMETRY_BACKUP_FILE" ]]; then
    cp "$TELEMETRY_BACKUP_FILE" "$TELEMETRY_CONFIG_FILE"
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

get_arm_token() {
  az account get-access-token --resource https://management.azure.com/ --query accessToken -o tsv
}

ARM_TOKEN="$(get_arm_token)"
IDEMPOTENCY_KEY="$(cat /proc/sys/kernel/random/uuid)"

if [[ "$DEPLOY_MODE" == "zip" ]]; then
  if [[ -n "${APPINSIGHTS_CONNECTION_STRING:-}" && -f "$TELEMETRY_CONFIG_FILE" ]]; then
    TELEMETRY_BACKUP_FILE="${WORK_DIR}/telemetry-config.js.bak"
    cp "$TELEMETRY_CONFIG_FILE" "$TELEMETRY_BACKUP_FILE"
    jq -Rn --arg cs "$APPINSIGHTS_CONNECTION_STRING" \
      '"window.__APP_INSIGHTS_CONNECTION_STRING__ = " + ($cs | @json) + ";"' \
      > "$TELEMETRY_CONFIG_FILE"
    echo "Injected Application Insights connection string into ${TELEMETRY_CONFIG_FILE}."
  fi

  ZIP_PATH="${WORK_DIR}/source.zip"
  echo "Packaging source archive..."
  zip -r -q "$ZIP_PATH" . \
    -x '.git/*' '.github/*' 'docs/*' 'infra/*' '*/bin/*' '*/obj/*' 'TestResults/*' '*.trx' '*.user' '*.suo'

  ZIP_SIZE="$(wc -c < "$ZIP_PATH" | tr -d ' ')"
  echo "Packaged ${ZIP_PATH} (${ZIP_SIZE} bytes)."

  MANIFEST_JSON="$(jq -Rs . builder.yaml)"
  BEGIN_BODY="$(jq -n \
    --arg key "$IDEMPOTENCY_KEY" \
    --argjson manifest "$MANIFEST_JSON" \
    '{idempotencyKey: $key, manifestYaml: $manifest}')"

  echo "Starting source upload session..."
  BEGIN_RESP="$(curl --fail-with-body --silent --show-error -X POST \
    -H "Authorization: Bearer ${ARM_TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$BEGIN_BODY" \
    "${APP_URL}/beginSourceUpload?api-version=${API_VERSION}")"

  ARTIFACT_ID="$(echo "$BEGIN_RESP" | jq -r '.artifactId')"
  UPLOAD_URL="$(echo "$BEGIN_RESP" | jq -r '.uploadUrl')"

  if [[ -z "$ARTIFACT_ID" || "$ARTIFACT_ID" == "null" || -z "$UPLOAD_URL" || "$UPLOAD_URL" == "null" ]]; then
    echo "Error: beginSourceUpload did not return artifactId and uploadUrl:" >&2
    echo "$BEGIN_RESP" >&2
    exit 1
  fi

  echo "Uploading source archive (artifactId: ${ARTIFACT_ID})..."
  curl --fail-with-body --silent --show-error -X PUT \
    -H "Authorization: Bearer ${ARM_TOKEN}" \
    -H "Content-Type: application/zip" \
    -H "Content-Length: ${ZIP_SIZE}" \
    --data-binary "@${ZIP_PATH}" \
    "${UPLOAD_URL}"

  DEPLOY_BODY="$(jq -n \
    --arg key "$IDEMPOTENCY_KEY" \
    --arg artifactId "$ARTIFACT_ID" \
    '{idempotencyKey: $key, source: {kind: "uploadedArtifact", artifactId: $artifactId}}')"
else
  DEPLOY_BODY="$(jq -n \
    --arg key "$IDEMPOTENCY_KEY" \
    '{idempotencyKey: $key}')"
fi

HEADERS_FILE="${WORK_DIR}/deploy-headers.txt"
BODY_FILE="${WORK_DIR}/deploy-body.json"

echo "Requesting deployment (mode: ${DEPLOY_MODE})..."
HTTP_CODE="$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Authorization: Bearer ${ARM_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "$DEPLOY_BODY" \
  "${APP_URL}/deploy?api-version=${API_VERSION}")"

if [[ "$HTTP_CODE" -lt 200 || "$HTTP_CODE" -ge 300 ]]; then
  echo "Error: deploy request failed with HTTP ${HTTP_CODE}:" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

ASYNC_OP_URL="$(grep -i '^azure-asyncoperation:' "$HEADERS_FILE" | head -n1 | awk '{print $2}' | tr -d '\r' || true)"
RETRY_AFTER="$(grep -i '^retry-after:' "$HEADERS_FILE" | head -n1 | awk '{print $2}' | tr -d '\r' || true)"
if [[ ! "$RETRY_AFTER" =~ ^[0-9]+$ ]]; then
  RETRY_AFTER=10
fi

if [[ -n "$ASYNC_OP_URL" ]]; then
  echo "Polling deployment operation..."
  while true; do
    sleep "$RETRY_AFTER"
    ARM_TOKEN="$(get_arm_token)"

    OP_HEADERS="${WORK_DIR}/op-headers.txt"
    OP_BODY="${WORK_DIR}/op-body.json"
    OP_CODE="$(curl -sS -D "$OP_HEADERS" -o "$OP_BODY" -w "%{http_code}" \
      -H "Authorization: Bearer ${ARM_TOKEN}" \
      "$ASYNC_OP_URL")"

    if [[ "$OP_CODE" -lt 200 || "$OP_CODE" -ge 300 ]]; then
      echo "Error: operation status check failed with HTTP ${OP_CODE}:" >&2
      cat "$OP_BODY" >&2
      exit 1
    fi

    STATUS="$(jq -r '.status // empty' "$OP_BODY")"
    echo "Deployment status: ${STATUS:-unknown}"

    case "$STATUS" in
      Succeeded)
        break
        ;;
      Failed|Canceled|Cancelled)
        echo "Deployment ${STATUS}:" >&2
        cat "$OP_BODY" >&2
        exit 1
        ;;
      *)
        NEXT_RETRY="$(grep -i '^retry-after:' "$OP_HEADERS" | head -n1 | awk '{print $2}' | tr -d '\r' || true)"
        if [[ "$NEXT_RETRY" =~ ^[0-9]+$ ]]; then
          RETRY_AFTER="$NEXT_RETRY"
        else
          RETRY_AFTER=10
        fi
        ;;
    esac
  done
fi

echo "Fetching deployed app details..."
APP_DETAILS="$(curl --fail-with-body --silent --show-error \
  -H "Authorization: Bearer ${ARM_TOKEN}" \
  "${APP_URL}?api-version=${API_VERSION}")"

RUNTIME_URL="$(echo "$APP_DETAILS" | jq -r '.properties.runtime.url // empty')"
ACTIVE_VERSION="$(echo "$APP_DETAILS" | jq -r '.properties.activeAppVersionId // empty')"
ACTIVE_DEPLOYMENT="$(echo "$APP_DETAILS" | jq -r '.properties.activeDeploymentId // empty')"

echo "Deployment succeeded!"
echo "  Runtime URL:       ${RUNTIME_URL:-N/A}"
echo "  Active Version:    ${ACTIVE_VERSION:-N/A}"
echo "  Active Deployment: ${ACTIVE_DEPLOYMENT:-N/A}"

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "### Azure App Service Builder Deployment"
    echo ""
    echo "- **App:** \`${BUILDER_APP_NAME}\`"
    echo "- **Resource Group:** \`${BUILDER_RESOURCE_GROUP}\`"
    echo "- **Mode:** \`${DEPLOY_MODE}\`"
    echo "- **Runtime URL:** ${RUNTIME_URL:-N/A}"
    echo "- **Active Version:** \`${ACTIVE_VERSION:-N/A}\`"
    echo "- **Active Deployment:** \`${ACTIVE_DEPLOYMENT:-N/A}\`"
  } >> "$GITHUB_STEP_SUMMARY"
fi
