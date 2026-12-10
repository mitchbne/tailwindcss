#!/bin/bash

# Prints a line for each task of the `build` script in package.json: its ID,
# its hash, and HIT or MISS for whether Turborepo's cache has its result.
# Leaves out the packages without a `build` script, such as the platform
# packages of the native binding, which never have a result.

set -euo pipefail

pnpm exec turbo build --filter='!./playgrounds/*' --dry=json |
  node -p 'JSON.parse(require("fs").readFileSync(0)).tasks.filter((task) => task.command !== "<NONEXISTENT>").map((task) => [task.taskId, task.hash, task.cache.status].join(" ")).join("\n")'
