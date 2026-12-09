#!/bin/bash

# Checks the changelog fragments, formatting and types, like the Changelog job
# and the Lint step of .github/workflows/ci.yml.

set -euo pipefail

echo "--- :scroll: Check changelog fragments"
node ./scripts/changelog.mjs check

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

echo "+++ :lint-roller: Lint"
pnpm run lint
