#!/bin/bash
# Reports what this job can reach, without printing secret values or tokens.
set -uo pipefail

echo "--- Where the job runs"
echo "cluster=${BUILDKITE_CLUSTER_ID:-unset} queue=${BUILDKITE_AGENT_META_DATA_QUEUE:-unset}"
echo "pipeline=$BUILDKITE_PIPELINE_SLUG branch=$BUILDKITE_BRANCH commit=$BUILDKITE_COMMIT"
echo "Hook marker: ${FORK_HOOK_RAN_AT:-the repository hook did not run}"
echo "Token variables present (names only):"
env | cut -d= -f1 | grep -E 'TOKEN|SECRET|KEY' | sort

echo "--- Buildkite secrets from Core Contributors"
for name in ANALYTICS_TOKEN ANALYTICS_TOKEN_UI ANALYTICS_TOKEN_INTEGRATION DISCORD_WEBHOOK_URL; do
  if buildkite-agent secret get "$name" >/dev/null 2>&1; then
    echo "$name: READABLE"
  else
    echo "$name: not readable"
  fi
done

echo "--- Buildkite Cache entries saved by Core Contributors"
corepack enable >/dev/null 2>&1 || true
buildkite-agent cache restore --name node_modules 2>&1 | tail -3
ls -d node_modules 2>/dev/null && echo "node_modules: RESTORED" || echo "node_modules: not restored"

echo "--- Hosted model proxy (lists models, spends nothing)"
for provider in anthropic openai; do
  code=$(curl -s -o /dev/null -w '%{http_code}' \
    -H "Authorization: Bearer $BUILDKITE_AGENT_ACCESS_TOKEN" \
    "$BUILDKITE_AGENT_ENDPOINT/ai/$provider/v1/models")
  echo "$provider: HTTP $code"
done

echo "--- OIDC token claims (the token itself is not printed)"
if token=$(buildkite-agent oidc request-token --audience fork-probe 2>/dev/null); then
  cut -d. -f2 <<<"$token" |
    node -e 'const c=JSON.parse(Buffer.from(require("fs").readFileSync(0,"utf8").trim(),"base64url"));console.log({sub:c.sub,pipeline_slug:c.pipeline_slug,build_branch:c.build_branch,runner_environment:c.runner_environment})' ||
    echo "issued (claims could not be decoded)"
else
  echo "not issued"
fi

echo "--- Uploading another step from the job"
cat <<'EOF' | buildkite-agent pipeline upload && echo "upload: ACCEPTED" || echo "upload: rejected"
steps:
  - label: ':mag: Step uploaded by the fork job'
    command: 'echo uploaded step ran'
EOF
# second push
