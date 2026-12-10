#!/bin/bash

# Runs half of the upgrade integration tests.
#
# Usage: upgrade-tests.sh <0 or 1>
#
# Vitest runs the tests of one file one at a time, and `index.test.ts` takes
# about three minutes, longer than any other job. Each half runs every other
# test of that file, which Vitest picks by the line the test starts on. Half 1
# also runs the other two test files, which take about as long.

set -euo pipefail

file=upgrade/index.test.ts
# A test that does not start at the beginning of a line would run in neither
# half.
if grep -qE '^\s+test(\.\w+)*\(' "integrations/$file"; then
  echo "integrations/$file has a test that does not start at the beginning of a line" >&2
  exit 1
fi
mapfile -t lines < <(grep -nE '^test(\.\w+)*\(' "integrations/$file" | cut -d: -f1)

filters=()
for i in "${!lines[@]}"; do
  if ((i % 2 == $1)); then
    filters+=("$file:${lines[i]}")
  fi
done
if (($1 == 1)); then
  filters+=(upgrade/js-config.test.ts upgrade/upgrade-errors.test.ts)
fi

exec "$(dirname "$0")/integration-tests.sh" "${filters[@]}"
