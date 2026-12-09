#!/bin/bash

# Prints a line for each task of the `build` script in package.json: its ID,
# its hash, and HIT or MISS for whether Turborepo's cache has its result.

set -euo pipefail

pnpm exec turbo build --filter='!./playgrounds/*' --dry=json |
  node -p 'JSON.parse(require("fs").readFileSync(0)).tasks.map((task) => [task.taskId, task.hash, task.cache.status].join(" ")).join("\n")'
