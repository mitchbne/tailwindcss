#!/bin/bash

# Runs the Playwright tests, like the last two steps of
# .github/workflows/ci.yml.

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

echo "--- :playwright: Install Playwright browsers"
pnpm exec playwright install --with-deps

echo "+++ :playwright: Run Playwright tests"
pnpm run test:ui
