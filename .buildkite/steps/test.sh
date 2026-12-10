#!/bin/bash

# Runs the Rust and Vitest unit tests, like the Test step of
# .github/workflows/ci.yml.
#
# Builds of the default branch run every test. Builds of other branches run all
# Rust tests, and only the Vitest files that import a file the branch changed.
# A branch that changes a Rust file runs every Vitest file.

# shellcheck source=./setup.sh
source "$(dirname "$0")/setup.sh"

# The lint step saves the caches on Linux. macOS has no lint step.
if [[ "$(uname)" == Darwin ]]; then
  "$(dirname "$0")/save-caches.sh"
fi

echo "+++ :test_tube: Test"
if [[ "$BUILDKITE_BRANCH" == "$BUILDKITE_PIPELINE_DEFAULT_BRANCH" ]]; then
  pnpm run test
else
  # Vitest passes without running a test when the commit it is given does not
  # resolve, so resolve the base here, where a failure stops the script.
  base=$(git merge-base "origin/$BUILDKITE_PIPELINE_DEFAULT_BRANCH" HEAD)
  if git diff --quiet "$base" HEAD -- "${rust_inputs[@]}"; then
    echo "Running the Vitest files affected by changes since $base"
    # pnpm appends the flag to the `test` script, whose last command is Vitest.
    pnpm run test --changed "$base"
  else
    # Vitest follows JavaScript imports, so it cannot tell which tests use the
    # native binding that is compiled from these files.
    echo "Rust files changed since $base, running every Vitest file"
    pnpm run test
  fi
fi
