#!/bin/bash

# Saves the Rust toolchain and this commit's Turborepo cache entries to
# Buildkite Cache, for the jobs that get an empty cache volume (see setup.sh).
# Runs after setup.sh, which builds every package and exports the variables
# that the cache keys use. An entry that exists already is not uploaded again.

set -euo pipefail

echo "--- :floppy_disk: Save caches"
# The volume keeps the cache entries of every commit that was built on it. Copy
# the entries of this commit's build tasks, so that the saved entry stays small.
rm -rf .turbo/export
mkdir -p .turbo/export
"$(dirname "$0")/turbo-build-tasks.sh" |
  while read -r _ hash _; do
    find "$TURBO_CACHE_DIR" -name "$hash*" -exec cp {} .turbo/export \;
  done
du -sh .turbo/export

# On macOS, the Rust toolchain is in the cache volume only (see setup.sh).
if [[ "$(uname)" == Darwin ]]; then
  buildkite-agent cache save --name turbo
else
  buildkite-agent cache save --name rust --name turbo
fi
