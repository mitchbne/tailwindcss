#!/bin/bash

# Runs the Playwright tests, like the last two steps of
# .github/workflows/ci.yml.

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

echo "--- :playwright: Install Playwright browsers"
pnpm exec playwright install --with-deps

echo "+++ :playwright: Run Playwright tests"
# The same two commands as the `test:ui` script. playwright.config.ts allows
# one worker in CI. Playwright runs in each package's directory, so the Test
# Engine reporter needs the prefix to name the test files from the repository
# root.
BUILDKITE_ANALYTICS_LOCATION_PREFIX=packages/tailwindcss pnpm run --filter=tailwindcss test:ui --workers=4
BUILDKITE_ANALYTICS_LOCATION_PREFIX=packages/@tailwindcss-browser pnpm run --filter=@tailwindcss/browser test:ui --workers=4
