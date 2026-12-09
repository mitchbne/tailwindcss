#!/bin/bash
set -euo pipefail

echo '--- Agent tools'
node --version
rustup --version
echo '--- Install tools'
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack enable
rustup target add wasm32-wasip1-threads
echo '--- Install dependencies'
pnpm install --frozen-lockfile
echo '--- Build'
export CARGO_PROFILE_RELEASE_LTO=off
pnpm run build
echo '--- Test'
pnpm run test
