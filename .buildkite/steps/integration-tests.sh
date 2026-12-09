#!/bin/bash

# Runs one directory of integration tests, like a job of
# .github/workflows/integration-tests.yml.
#
# Usage: integration-tests.sh <directory or test file under integrations/>

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

# The tests commit to Git repositories that they create.
git config --global user.name "Buildkite"
git config --global user.email "buildkite@example.com"

# Vitest runs in `integrations`, so the Test Engine reporter needs the prefix to
# name the test files from the repository root.
export BUILDKITE_ANALYTICS_LOCATION_PREFIX=integrations

echo "+++ :jigsaw: Test $1"
pnpm run test:integrations "./integrations/$1"
