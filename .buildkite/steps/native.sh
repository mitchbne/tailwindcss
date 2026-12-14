#!/bin/bash

# Uploads the Windows and macOS steps when GitHub Actions would run them:
#
# - The unit and UI tests (native-tests.yml), like the `run-all` condition of
#   .github/workflows/ci.yml: on the default branch, when the pull request's
#   description contains `[ci-all]`, or when depfu opened the pull request.
# - The integration tests (native-integration.yml), like the `run-all`
#   condition of .github/workflows/integration-tests.yml: on the default branch,
#   or when the pull request's description contains `[ci-all]`.
#
# Buildkite's conditionals cannot read a pull request's description or author,
# so this asks GitHub's API. A build without a pull request, such as one
# started by hand, runs both when its message contains `[ci-all]`.

set -euo pipefail

tests=false
integration=false
if [[ "$BUILDKITE_BRANCH" == "$BUILDKITE_PIPELINE_DEFAULT_BRANCH" || "$BUILDKITE_MESSAGE" == *'[ci-all]'* ]]; then
  tests=true
  integration=true
elif [[ "${BUILDKITE_PULL_REQUEST:-false}" != false ]]; then
  repo=$(sed -E 's#^(https://|git@)github\.com[:/]##; s#\.git$##' <<<"$BUILDKITE_REPO")
  url="https://api.github.com/repos/$repo/pulls/$BUILDKITE_PULL_REQUEST"
  if pull=$(curl -fsS --retry 3 "$url"); then
    read -r ci_all depfu < <(node -e '
      const pull = JSON.parse(require("fs").readFileSync(0))
      console.log((pull.body ?? "").includes("[ci-all]"), pull.user?.login === "depfu[bot]")
    ' <<<"$pull")
    integration=$ci_all
    [[ "$ci_all" == true || "$depfu" == true ]] && tests=true
  else
    # Running more than GitHub would is safer than running less.
    echo "Could not read $url, so running every Windows and macOS step" >&2
    tests=true
    integration=true
  fi
fi

echo "Unit and UI tests: $tests. Integration tests: $integration."
if [[ "$tests" == true ]]; then
  buildkite-agent pipeline upload .buildkite/native-tests.yml
fi
if [[ "$integration" == true ]]; then
  buildkite-agent pipeline upload .buildkite/native-integration.yml
fi
