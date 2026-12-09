#!/bin/bash

# Runs one directory of integration tests, like a job of
# .github/workflows/integration-tests.yml.
#
# Usage: integration-tests.sh <directory under integrations/>

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

# The tests commit to Git repositories that they create.
git config --global user.name "Buildkite"
git config --global user.email "buildkite@example.com"

# Vitest runs in `integrations`, so the Test Engine reporter needs the prefix to
# name the test files from the repository root.
export BUILDKITE_ANALYTICS_LOCATION_PREFIX=integrations

echo "+++ :jigsaw: Test $1"
if [[ "$1" == upgrade ]]; then
  # The upgrade tests take longer than any other step when they run one at a
  # time. integrations/utils.ts makes every test concurrent when this variable
  # is set.
  export TAILWIND_INTEGRATION_CONCURRENT=1
  pnpm run test:integrations "./integrations/$1" --maxConcurrency=4
else
  pnpm run test:integrations "./integrations/$1"
fi
