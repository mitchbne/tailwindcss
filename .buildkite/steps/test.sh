#!/bin/bash

# Runs the Rust and Vitest unit tests, like the Test step of
# .github/workflows/ci.yml.

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

# The lint step saves the caches on Linux. macOS has no lint step.
if [[ "$(uname)" == Darwin ]]; then
  "$(dirname "$0")/save-caches.sh"
fi

echo "+++ :test_tube: Test"
pnpm run test
