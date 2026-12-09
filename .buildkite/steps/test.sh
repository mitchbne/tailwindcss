#!/bin/bash

# Builds Tailwind CSS and runs its Rust and Vitest unit tests, like the Build
# and Test steps of .github/workflows/ci.yml. Runs in the node image that
# .buildkite/pipeline.yml names, which has no pnpm or Rust toolchain.
#
# The cache volume in .buildkite/pipeline.yml keeps the Rust toolchain, Cargo's
# target directory and Turborepo's cache between builds. Buildkite Cache keeps
# node_modules, keyed on the lockfile (see .buildkite/cache.yml).
#
# Builds of the default branch run every test. Builds of other branches run all
# Rust tests, and only the Vitest files that import a file the branch changed.
# A branch that changes a Rust file runs every Vitest file.

set -euo pipefail

echo "--- :package: Install pnpm and Rust"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack enable
if [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none
fi
# shellcheck source=/dev/null
. "$HOME/.cargo/env"
# Installs the toolchain that rust-toolchain.toml pins, then the WASM target.
rustup target add wasm32-wasip1-threads

echo "--- :pnpm: Install dependencies"
buildkite-agent cache exec --name node_modules -- pnpm install --frozen-lockfile

# `pnpm run` reinstalls when the checkout path differs from the one recorded in
# node_modules, and each hosted agent has a different checkout path. The cache
# key in .buildkite/cache.yml already covers every input of `pnpm install`.
export pnpm_config_verify_deps_before_run=false

echo "--- :hammer: Build"
# Turborepo's hash of the native binding's build task leaves out some of the
# files that the binding is compiled from, so a change to one of them would
# restore a stale binary. Keep a separate Turborepo cache for each state of
# those files.
rust_inputs=(crates Cargo.toml Cargo.lock rust-toolchain.toml)
rust_key=$(git ls-files -s "${rust_inputs[@]}" | git hash-object --stdin)
export TURBO_CACHE_DIR=".turbo/cache/rust-$rust_key"
CARGO_PROFILE_RELEASE_LTO=off pnpm run build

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
