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
# The same tasks as the `build` script in package.json.
pnpm exec turbo build --filter='!./playgrounds/*' --dry=json |
  node -p 'JSON.parse(require("fs").readFileSync(0)).tasks.map((task) => task.hash).join("\n")' |
  while read -r hash; do
    find "$TURBO_CACHE_DIR" -name "$hash*" -exec cp -t .turbo/export {} +
  done
du -sh .turbo/export

buildkite-agent cache save --name rust --name turbo
