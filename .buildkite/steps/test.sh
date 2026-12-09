#!/bin/bash

# Builds Tailwind CSS and runs its Rust and Vitest unit tests, like the Build
# and Test steps of .github/workflows/ci.yml. Runs in the node image that
# .buildkite/pipeline.yml names, which has no pnpm or Rust toolchain.

set -euo pipefail

echo "--- :package: Install pnpm and Rust"
git config --global --add safe.directory "$PWD"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack enable
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none
# shellcheck source=/dev/null
. "$HOME/.cargo/env"
# Installs the toolchain that rust-toolchain.toml pins, then the WASM target.
rustup target add wasm32-wasip1-threads

echo "--- :pnpm: Install dependencies"
pnpm install --frozen-lockfile

echo "--- :hammer: Build"
CARGO_PROFILE_RELEASE_LTO=off pnpm run build

echo "+++ :test_tube: Test"
pnpm run test
